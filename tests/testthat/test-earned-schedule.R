#' @srrstats {G5.2} *Error behaviour is tested for all inputs.*
#' @srrstats {G5.4} *Results are checked against values worked out by hand.*

test_that("earned schedule interpolates between periods", {
  s <- c(0.1, 0.3, 0.6, 1)
  r <- earned_schedule(s, 0.45, 3)
  expect_equal(r$es, 2.5)
  expect_equal(r$sv_t, -0.5)
  expect_equal(r$spi_t, 2.5 / 3)
  expect_equal(r$eac_t, 4 / (2.5 / 3))
  expect_equal(r$tspi, 1.5 / 1)
  # Exactly on plan at a period end, and inside the first period.
  on <- earned_schedule(s, 0.3, 2)
  expect_equal(c(on$es, on$sv_t, on$eac_t, on$tspi), c(2, 0, 4, 1))
  expect_equal(earned_schedule(s, 0.05, 1)$es, 0.5)
})

test_that("earned schedule keeps showing lateness after the planned finish", {
  s <- c(0.1, 0.3, 0.6, 1)
  late <- earned_schedule(s, 0.8, 6)
  expect_equal(late$es, 3.5)
  expect_true(is.na(late$tspi))
  done <- earned_schedule(s, 1, 6)
  expect_equal(c(done$es, done$sv_t, done$eac_t, done$tspi), c(4, -2, 6, 0))
  # The cost-based index forgets the delay once everything is earned.
  expect_equal(spi(ev(100, 1), pv(100, s, 4)), 1)
})

test_that("earned schedule handles no progress and flat stretches", {
  zero <- earned_schedule(c(0, 0.5, 1), 0, 2)
  expect_equal(zero$es, 0)
  expect_true(is.na(zero$eac_t))
  # Nothing is planned in period 2, so 20% earned is good through its end.
  expect_equal(earned_schedule(c(0.2, 0.2, 1), 0.2, 2)$es, 2)
  # Trailing completed periods do not extend the plan.
  tail <- earned_schedule(c(0.5, 1, 1), 1, 2)
  expect_equal(c(tail$planned_duration, tail$es), c(2, 2))
})

test_that("earned_schedule validates its inputs", {
  ok <- c(0.5, 1)
  expect_error(earned_schedule("a", 0.5, 1), "schedule must be numeric")
  expect_error(earned_schedule(numeric(0), 0.5, 1), "at least one period")
  expect_error(earned_schedule(c(0.5, NA, 1), 0.5, 1), "schedule must not be NA")
  expect_error(earned_schedule(c(0.5, 1.2), 0.5, 1), "between 0 and 1")
  expect_error(earned_schedule(c(0.6, 0.5, 1), 0.5, 1), "cannot decrease")
  expect_error(earned_schedule(c(0.2, 0.5), 0.5, 1), "must end at 1")
  expect_error(earned_schedule(ok, c(0.1, 0.2), 1), "one proportion")
  expect_error(earned_schedule(ok, 1.5, 1), "lie between 0 and 1")
  expect_error(earned_schedule(ok, NaN, 1), "must not be NaN")
  expect_error(earned_schedule(ok, 0.5, 0), "time_period must be positive")
  expect_error(earned_schedule(ok, 0.5, 1:2), "one number of periods")
})

two_step <- function(...) {
  project_schedule(
    data.frame(id = c("A", "B"), duration = c(4, 6), fixed_cost = c(1000, 3000)),
    data.frame(source = "A", target = "B"), ...
  )
}

test_that("the cost baseline agrees with cpm() and feeds pv()", {
  b <- cost_baseline(two_step())
  expect_equal(nrow(b), 10)
  expect_equal(b$pv[c(2, 4, 7, 10)], c(500, 1000, 2500, 4000))
  expect_equal(sum(b$period), 4000)
  expect_equal(pv(4000, b$fraction, 7), 2500)
  expect_equal(cost_baseline(two_step(), by = 4)$time, c(4, 8, 12))

  # Resource costs count, and a leveled plan moves the curve.
  p <- project_schedule(
    data.frame(id = c("A", "B"), duration = c(2, 2)),
    resources = data.frame(id = "crew", capacity = 1, rate = 10),
    assignments = data.frame(activity = c("A", "B"), resource = "crew", units = 1)
  )
  expect_equal(cost_baseline(p)$pv, c(20, 40))
  expect_equal(cost_baseline(cpm(p, level = TRUE))$pv, c(10, 20, 30, 40))
  expect_equal(max(cost_baseline(p)$pv), cpm(p)$cost)
})

test_that("earned value against a schedule matches hand calculation", {
  r <- earned_value(two_step(), at = 6, percent_complete = c(A = 1, B = 0.1),
                    actual_cost = 1600)
  expect_equal(c(r$bac, r$pv, r$ev, r$ac), c(4000, 2000, 1300, 1600))
  expect_equal(c(r$sv, r$cv), c(-700, -300))
  expect_equal(c(r$spi, r$cpi), c(0.65, 1300 / 1600))
  expect_equal(r$eac, 4000 / (1300 / 1600))
  expect_equal(r$etc, r$eac - 1600)
  expect_equal(r$tcpi, 2700 / 2400)
  # 1300 was planned 0.6 periods into B.
  expect_equal(r$schedule$es, 4.6)
  expect_equal(r$schedule$eac_t, 10 / (4.6 / 6))
  expect_equal(r$activities$planned_complete, c(1, 1 / 3))
  # Consistent with the stand-alone functions.
  expect_equal(r$eac, eac(4000, "typical", cpi = cpi(1300, 1600)))
  fine <- cost_baseline(two_step())
  expect_equal(r$schedule$es, earned_schedule(fine$fraction, 1300 / 4000, 6)$es)
})

test_that("milestone budgets are earned in a jump", {
  p <- project_schedule(
    data.frame(id = c("A", "M", "B"), duration = c(2, 0, 2), fixed_cost = c(10, 100, 10)),
    data.frame(source = c("A", "M"), target = c("M", "B"))
  )
  r <- earned_value(p, at = 3, percent_complete = c(A = 1), actual_cost = 10)
  expect_equal(r$pv, 115)
  expect_equal(r$schedule$es, 2)
  # Half the milestone's value still sits at the milestone's own date.
  half <- earned_value(p, at = 3, percent_complete = c(A = 1, M = 0.5), actual_cost = 10)
  expect_equal(half$schedule$es, 2)
  expect_equal(earned_value(p, 3, c(A = 1, M = 1, B = 0.5), 10)$schedule$es, 3)
})

test_that("earned_value takes dates and costs by activity", {
  p <- two_step(start_date = "2027-01-04", time_unit = "weeks")
  r <- earned_value(cpm(p), at = as.Date("2027-02-15"),
                    percent_complete = c(A = 1, B = 0.1),
                    actual_cost = c(A = 1100, B = 500))
  expect_equal(r$schedule$at, 6)
  expect_equal(r$activities$cv, c(-100, -200))
  expect_equal(r$cv, sum(r$activities$cv))
  expect_output(print(r), "over budget")
  expect_output(print(r), "Forecast duration at this pace: 13.04 (", fixed = TRUE)
  s <- summary(r)
  expect_equal(s$behind$id, "B")
  expect_output(print(s), "Activities behind plan")

  none <- earned_value(p, at = 6, percent_complete = c(A = 0), actual_cost = 0)
  expect_true(all(is.na(c(none$cpi, none$eac, none$schedule$eac_t))))
  expect_output(print(none), "undefined")
  early <- earned_value(p, at = 2, percent_complete = c(A = 1), actual_cost = 900)
  expect_output(print(summary(early)), "No activity is behind")
})

test_that("earned_value validates its inputs", {
  p <- two_step()
  ok <- c(A = 0.5)
  expect_error(earned_value(1, 2, ok, 1), "x must be a cpm object")
  expect_error(earned_value(project_schedule(data.frame(id = "A", duration = 1)), 2, ok, 1),
               "no planned value")
  expect_error(earned_value(p, 0, ok, 1), "at must be positive")
  expect_error(earned_value(p, 1:2, ok, 1), "single status time")
  expect_error(earned_value(p, as.Date("2027-01-01"), ok, 1), "at can only be a Date when")
  expect_error(earned_value(p, 2, 0.5, 1), "must be named by activity id")
  expect_error(earned_value(p, 2, c(Z = 0.5), 1), "Unknown: Z")
  expect_error(earned_value(p, 2, c(A = 0.5, A = 0.6), 1), "name an activity twice")
  expect_error(earned_value(p, 2, c(A = 50), 1), "proportions between 0 and 1")
  expect_error(earned_value(p, 2, ok, c(1, 2)), "one total, or a vector")
  expect_error(earned_value(p, 2, ok, -1), "actual_cost must be non-negative")
  expect_error(cost_baseline(p, by = 0), "by must be positive")
  expect_error(cost_baseline(p, by = 1:2), "one period length")
})

test_that("earned schedule methods print and draw", {
  r <- earned_schedule(c(0.2, 0.5, 0.8, 1), 0.4, 2)
  expect_output(expect_invisible(print(r)), "late")
  expect_output(print(earned_schedule(c(0.5, 1), 0.4, 3)), "planned finish has passed")
  s <- summary(r)
  expect_equal(s$planned_complete, 0.5)
  expect_equal(s$overrun, r$eac_t / 4 - 1)
  expect_output(print(s), "Forecast overrun: +20.0%", fixed = TRUE)
  pdf(NULL)
  on.exit(dev.off())
  expect_invisible(plot(r))
  expect_invisible(plot(earned_value(two_step(), 6, c(A = 1), 900)))
})
