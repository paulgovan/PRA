#' @srrstats {G5.2} *Error behaviour is tested for all inputs.*
#' @srrstats {G5.4} *Results are checked against values worked out by hand.*
# Calendars, date constraints and progress.

chain <- function(..., d = c(5, 3), unit = "days", start = "2027-01-04", extra = NULL) {
  a <- data.frame(id = c("A", "B"), duration = d)
  if (!is.null(extra)) a <- cbind(a, extra)
  project_schedule(a, data.frame(source = "A", target = "B"),
                   start_date = start, time_unit = unit, ...)
}
week <- c("Mon", "Tue", "Wed", "Thu", "Fri")
day <- function(x) as.Date(x)

# ---- Calendars ----

test_that("a working calendar moves dates but not durations", {
  # 4 January 2027 is a Monday.
  r <- cpm(chain(workdays = week))
  expect_equal(r$finish, 8)
  expect_equal(r$activities$start_date, day(c("2027-01-04", "2027-01-11")))
  expect_equal(r$activities$finish_date, day(c("2027-01-08", "2027-01-13")))
  h <- cpm(chain(workdays = 1:5, holidays = "2027-01-11"))
  expect_equal(h$finish, 8)
  expect_equal(h$activities$start_date[2], day("2027-01-12"))
  expect_equal(h$activities$finish_date[2], day("2027-01-14"))
  # A project starting on a Saturday begins work on Monday.
  sat <- cpm(chain(workdays = week, start = "2027-01-02"))
  expect_equal(sat$activities$start_date[1], day("2027-01-04"))
  # Holidays alone leave weekends working.
  only <- cpm(chain(holidays = "2027-01-05"))
  expect_equal(only$activities$finish_date[1], day("2027-01-09"))
})

test_that("weeks span the calendar's own working days", {
  r <- cpm(chain(d = c(2, 1), unit = "weeks", workdays = week))
  expect_equal(r$activities$finish_date, day(c("2027-01-15", "2027-01-22")))
  four <- cpm(chain(d = c(2, 1), unit = "weeks", workdays = 1:4))
  expect_equal(four$activities$finish_date, day(c("2027-01-14", "2027-01-21")))
  # Without a calendar a week is seven days, as before.
  expect_equal(cpm(chain(d = c(2, 1), unit = "weeks"))$activities$finish_date,
               day(c("2027-01-18", "2027-01-25")))
})

test_that("dates and times convert back and forth", {
  for (p in list(chain(workdays = week, holidays = c("2027-01-13", "2027-02-01")),
                 chain(workdays = c(1, 3, 6)), chain(), chain(unit = "weeks", workdays = week))) {
    per <- PRA:::sched_unit_days(p)
    t <- (1:60) / per
    for (edge in c("start", "finish")) {
      d <- PRA:::sched_time_to_date(t, p, edge)
      expect_equal(PRA:::sched_date_to_time(d, p, "x", edge, single = FALSE), t)
      expect_true(all(PRA:::sched_is_workday(d, p)))
    }
    # A fractional finish rounds up, so the date never misses the time.
    frac <- c(0.3, 7.2, 21.9) / per
    back <- PRA:::sched_date_to_time(PRA:::sched_time_to_date(frac, p), p, "x", single = FALSE)
    expect_true(all(back >= frac))
  }
})

test_that("calendar dates work as targets", {
  p <- project_schedule(
    data.frame(id = "A", duration = 10, fixed_cost = 5), start_date = "2027-01-04",
    time_unit = "days", workdays = week,
    duration_dists = list(A = list(type = "uniform", min = 8, max = 12))
  )
  set.seed(1)
  r <- sra(p, num_sims = 500)
  # Friday 15 January is the tenth working day; the weekend adds nothing.
  j <- joint_confidence(r, finish = day("2027-01-15"))
  expect_equal(j$finish_target, 10)
  expect_equal(joint_confidence(r, finish = day("2027-01-17"))$finish_target, 10)
  expect_output(print(j), "10 days (15 Jan 2027)", fixed = TRUE)
  expect_output(print(r), "Finish by date: P50")
  expect_equal(earned_value(p, day("2027-01-08"), c(A = 0.5), 1)$schedule$at, 5)
})

test_that("calendars are validated", {
  expect_error(chain(workdays = "Funday"), "each be a day of the week")
  expect_error(chain(workdays = 0:3), "each be a day of the week")
  expect_error(chain(workdays = TRUE), "workdays must be day names")
  expect_error(chain(holidays = "whenever"), "holidays must be dates")
  expect_error(chain(workdays = week, unit = "months"), "need a start_date and a time_unit")
  expect_error(chain(workdays = week, start = NULL), "need a start_date and a time_unit")
  expect_output(print(chain(workdays = week, holidays = "2027-01-05")),
                "Working days: Mon Tue Wed Thu Fri (1 holidays)", fixed = TRUE)
})

# ---- Constraints ----

test_that("start_no_earlier holds an activity back", {
  p <- chain(extra = data.frame(start_no_earlier = c(NA, 9)))
  r <- cpm(p)
  expect_equal(r$activities$ES, c(0, 9))
  expect_equal(r$finish, 12)
  # A waits on nothing now: it has float, and only B drives the finish.
  expect_equal(r$activities$total_float, c(4, 0))
  expect_equal(r$critical_path, "B")
  # Earlier than the links allow, it changes nothing.
  expect_equal(cpm(chain(extra = data.frame(start_no_earlier = c(NA, 2))))$finish, 8)
  # Dates and text dates mean the same as numbers.
  d <- chain(workdays = week, extra = data.frame(start_no_earlier = c(NA, "2027-01-15")))
  expect_equal(d$activities$start_no_earlier, c(NA, 9))
  expect_equal(cpm(d)$activities$start_date[2], day("2027-01-15"))
  expect_equal(cpm(p, level = TRUE)$activities$ES, c(0, 9))
  expect_equal(sra(p, 20)$total_distribution, rep(12, 20))
})

test_that("deadlines are reported without moving anything", {
  p <- chain(extra = data.frame(deadline = c(4, 10)))
  r <- cpm(p)
  expect_equal(r$finish, 8)
  expect_equal(r$activities$deadline_margin, c(-1, 2))
  expect_equal(r$critical_path, c("A", "B"))
  q <- chain(extra = data.frame(deadline = c(NA, 9)),
             duration_dists = list(B = list(type = "uniform", min = 2, max = 6)))
  set.seed(2)
  s <- sra(q, 5000)
  expect_true(is.na(s$activity_stats$prob_deadline[1]))
  expect_equal(s$activity_stats$prob_deadline[2], 0.5, tolerance = 0.05)
  expect_true("prob_deadline" %in% names(summary(s)$activities))
  expect_output(print(p), "deadline")
  expect_error(chain(extra = data.frame(deadline = c("soon", NA))), "numbers or dates like")
  expect_error(
    project_schedule(data.frame(id = "A", duration = 1, deadline = day("2027-01-05"))),
    "activity deadline can only be a Date when"
  )
})

# ---- Progress ----

trio <- function(...) {
  project_schedule(
    data.frame(id = c("Design", "Build", "Test"), duration = c(4, 8, 3),
               fixed_cost = c(10, 20, 30)),
    data.frame(source = c("Design", "Build"), target = c("Build", "Test")), ...
  )
}
status7 <- data.frame(activity = c("Design", "Build"), actual_start = c(0, 5),
                      actual_finish = c(5, NA), remaining = c(NA, 7))

test_that("remaining work is rescheduled from the status time", {
  r <- cpm(schedule_update(trio(), 7, status7))
  expect_equal(r$activities$ES, c(0, 5, 14))
  expect_equal(r$activities$EF, c(5, 14, 17))
  expect_equal(r$critical_path, c("Build", "Test"))
  expect_equal(r$activities$total_float, c(NA, 0, 0))
  # Nothing started: all remaining work moves past the status time.
  expect_equal(cpm(schedule_update(trio(), 2))$finish, 17)
  # All done.
  end <- cpm(schedule_update(trio(), 20, data.frame(
    activity = c("Design", "Build", "Test"), actual_start = c(0, 5, 15),
    actual_finish = c(5, 15, 19))))
  expect_equal(end$finish, 19)
  expect_length(end$critical_path, 0)
  expect_output(print(summary(end)), "Critical activities: 0 of 3")
})

test_that("a project exactly on plan keeps its dates", {
  on_plan <- function(seed, frac) {
    set.seed(seed)
    n <- 14
    a <- data.frame(id = paste0("T", 1:n), duration = sample(0:8, n, TRUE))
    e <- expand.grid(i = 1:n, j = 1:n)
    e <- e[e$i < e$j, ]
    e <- e[sample(nrow(e), 22), ]
    p <- project_schedule(a, data.frame(
      source = a$id[e$i], target = a$id[e$j],
      type = sample(c("FS", "SS", "FF", "SF"), 22, TRUE, c(0.7, 0.1, 0.1, 0.1)),
      lag = sample(c(0, 0, 2, -1), 22, TRUE)
    ))
    base <- cpm(p)
    t <- frac * base$finish
    b <- base$activities
    begun <- b$ES < t
    done <- begun & b$EF <= t
    now <- cpm(schedule_update(p, t, data.frame(
      activity = b$id[begun], actual_start = b$ES[begun],
      actual_finish = ifelse(done, b$EF, NA)[begun],
      remaining = ifelse(done, NA, b$EF - t)[begun]
    )))
    expect_equal(now$activities$ES, b$ES)
    expect_equal(now$activities$EF, b$EF)
    expect_equal(now$finish, base$finish)
    # Work still to come keeps its float, so criticality does not flicker.
    expect_equal(now$activities$total_float[!begun], b$total_float[!begun])
    expect_true(all(now$activities$total_float >= 0, na.rm = TRUE))
  }
  for (seed in 1:12) on_plan(seed, frac = c(0.2, 0.5, 0.8)[seed %% 3 + 1])
})

test_that("uncertainty applies only to remaining work", {
  p <- trio(duration_dists = list(
    Design = list(type = "uniform", min = 3, max = 6),
    Build = list(type = "uniform", min = 6, max = 12)
  ))
  set.seed(4)
  s <- sra(schedule_update(p, 7, status7), 4000, keep_samples = TRUE)
  expect_equal(unique(s$samples$duration[, 1]), 5)
  # 7 of a planned 8 remain: the full 6-12 range scaled by 7/8, after time 7.
  left <- s$samples$finish[, 2] - 7
  expect_equal(range(left), c(6, 12) * 7 / 8, tolerance = 0.01)
  expect_equal(s$activity_stats$criticality, c(0, 1, 1))
  expect_true(is.na(s$activity_stats$sensitivity[1]))
  expect_output(print(s), "Most critical")
})

test_that("risks stop affecting completed work", {
  fixed <- function(v) list(type = "uniform", min = v, max = v)
  p <- trio(risks = list(
    list(id = "Old", prob = 1, activities = "Design", impact = fixed(2), cost_impact = fixed(100)),
    list(id = "Split", prob = 1, activities = c("Design", "Test"), impact = fixed(1),
         cost_impact = fixed(50)),
    list(id = "Live", prob = 1, activities = "Build", impact = fixed(3))
  ))
  s <- sra(schedule_update(p, 7, status7), 10, keep_samples = TRUE)
  expect_equal(s$total_distribution, rep(7 + 7 + 3 + 3 + 1, 10))
  expect_equal(s$cost_distribution, rep(60 + 50, 10))
  expect_equal(s$risk_stats$finish_effect, c(0, 1, 3))
  expect_equal(s$risk_stats$cost_effect, c(0, 50, 0))
})

test_that("work done is priced at planned rates", {
  net <- prob_net(data.frame(id = "Up"), data.frame(source = character(0), target = character(0)),
                  list(Up = list(type = "discrete", values = c(1, 0), probs = c(1, 0))))
  p <- project_schedule(data.frame(id = "A", duration = 10),
    resources = data.frame(id = "crew", rate = 10),
    assignments = data.frame(activity = "A", resource = "crew", units = 1),
    risk_net = net, risk_effects = list(list(
      node = "Up", resources = "crew", effect = "rate",
      magnitude = list(type = "uniform", min = 2, max = 2))))
  now <- schedule_update(p, 4, data.frame(activity = "A", actual_start = 1, remaining = 5))
  expect_equal(cpm(now)$cost, 80)
  expect_equal(sra(now, 5)$cost_distribution, rep(3 * 10 + 5 * 20, 5))
})

test_that("leveling books work under way first", {
  p <- project_schedule(data.frame(id = c("A", "B", "C"), duration = c(4, 6, 2)),
    resources = data.frame(id = "crane", capacity = 1),
    assignments = data.frame(activity = c("A", "B", "C"), resource = "crane", units = 1))
  # B, the longest, started first; the others must wait for the crane.
  now <- schedule_update(p, 3, data.frame(activity = "B", actual_start = 0, remaining = 5))
  r <- cpm(now, level = TRUE)$activities
  expect_equal(r$ES[2], 0)
  expect_equal(r$EF[2], 8)
  expect_equal(sort(r$ES[c(1, 3)])[1], 8)
  expect_equal(cpm(now, level = TRUE)$finish, 14)
  # A chain of hand-offs back to the activity under way is critical.
  expect_true(all(r$critical))
  expect_equal(range(sra(now, 20, level = TRUE)$total_distribution), c(14, 14))
})

test_that("out-of-sequence work continues from the status time", {
  now <- schedule_update(trio(), 3, data.frame(
    activity = c("Design", "Build"), actual_start = c(0, 2), remaining = c(4, 6)))
  r <- cpm(now)
  expect_equal(r$activities$EF, c(7, 9, 12))
  # Build no longer waits for Design, so Design has float to the finish.
  expect_equal(r$activities$total_float, c(5, 0, 0))
})

test_that("a start-to-start link from started work is history", {
  p <- project_schedule(data.frame(id = c("A", "B"), duration = c(4, 10)),
    data.frame(source = "A", target = "B", type = "SS", lag = 2))
  now <- cpm(schedule_update(p, 1, data.frame(activity = "A", actual_start = 0, remaining = 3)))
  expect_equal(now$activities$ES, c(0, 2))
  expect_equal(now$critical_path, "B")
  expect_equal(now$activities$total_float, c(8, 0))
  lev <- cpm(schedule_update(p, 1, data.frame(activity = "A", actual_start = 0, remaining = 3)),
             level = TRUE)
  expect_equal(lev$critical_path, "B")
})

test_that("progress takes calendar dates and keeps the baseline for earned value", {
  p <- trio(start_date = "2027-01-04", time_unit = "days", workdays = week)
  now <- schedule_update(p, day("2027-01-12"), data.frame(
    activity = c("Design", "Build"), actual_start = c("2027-01-04", "2027-01-11"),
    actual_finish = c("2027-01-08", NA), remaining = c(NA, 7)))
  # The same status as the hand case above: seven working days in.
  expect_equal(now$progress$status, 7)
  expect_equal(cpm(now)$activities$ES, c(0, 5, 14))
  expect_equal(cpm(now)$finish, 17)
  expect_output(print(now), "Status: 7 days (12 Jan 2027)  Complete: 1   In progress: 1", fixed = TRUE)
  pct <- c(Design = 1, Build = 0.1)
  expect_equal(earned_value(now, 7, pct, 20)$schedule, earned_value(p, 7, pct, 20)$schedule)
  expect_equal(earned_value(cpm(now), 7, pct, 20)$pv, earned_value(p, 7, pct, 20)$pv)
  expect_equal(cost_baseline(now), cost_baseline(p))
  # A second update replaces the first.
  expect_equal(cpm(schedule_update(now, 0))$finish, 15)
})

test_that("schedule_update validates its inputs", {
  p <- trio()
  bad <- function(msg, status = 7, ...) {
    expect_error(schedule_update(p, status, data.frame(...)), msg, fixed = TRUE)
  }
  expect_error(schedule_update(1, 1), "must be a pra_schedule object")
  expect_error(schedule_update(p, -1), "status must be non-negative")
  expect_error(schedule_update(p, 1:2), "status must be a single time")
  expect_error(schedule_update(p, day("2027-01-01")), "status can only be a Date when")
  expect_error(schedule_update(p, 1, 5), "progress must be a data frame")
  bad("Unknown: Zzz", activity = "Zzz", actual_start = 0)
  bad("one row per activity", activity = c("Design", "Design"), actual_start = 0, remaining = 1)
  bad("needs an actual_start. Missing for: Design", activity = "Design", actual_start = NA)
  bad("before the project start", activity = "Design", actual_start = -1, remaining = 1)
  bad("actual_start must not be after", activity = "Design", actual_start = 9, remaining = 1)
  bad("actual_finish must not be after", activity = "Design", actual_start = 1, actual_finish = 9)
  bad("not be before actual_start", activity = "Design", actual_start = 3, actual_finish = 2)
  bad("cannot have work remaining", activity = "Design", actual_start = 0, actual_finish = 2, remaining = 1)
  bad("needs its remaining duration", activity = "Design", actual_start = 0)
  bad("remaining must be non-negative", activity = "Design", actual_start = 0, remaining = -1)
})

test_that("plots show deadlines and status", {
  pdf(NULL)
  on.exit(dev.off())
  p <- trio()
  p$activities$deadline <- c(NA, 12, 14)
  now <- schedule_update(p, 7, status7)
  expect_invisible(plot(cpm(now)))
  expect_invisible(plot(cpm(now), type = "network"))
  s <- sra(now, 50)
  for (type in c("cdf", "gantt", "cost", "network")) expect_invisible(plot(s, type = type))
})
