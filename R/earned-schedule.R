# Earned schedule, and earned value management against a cpm() baseline.


# Internal: time at which a cumulative planned value curve reached `ev`. The
# curve is given by its vertices (`time`, `value`), both non-decreasing; two
# vertices at one time are a jump. Returns the latest time by which no more than
# `ev` was planned, capped at the time the plan completes, and 0 when nothing
# has been earned.
es_invert <- function(time, value, ev) {
  tol <- max(value) * 1e-12
  if (ev <= tol) return(0)
  done <- time[which(value >= max(value) - tol)[1]]
  k <- max(which(value <= ev + tol), 1)
  if (k == length(value) || time[k] >= done) return(done)
  if (time[k + 1] == time[k]) return(time[k])
  time[k] + (time[k + 1] - time[k]) * max(0, ev - value[k]) / (value[k + 1] - value[k])
}


# Internal: earned schedule measures from planned duration `pd`, earned schedule
# `es` and actual time `at`.
es_measures <- function(es, at, pd) {
  spi_t <- es / at
  list(
    es = es, at = at, planned_duration = pd,
    sv_t = es - at,
    spi_t = spi_t,
    eac_t = if (es >= pd) at else if (spi_t > 0) at + (pd - es) / spi_t else NA_real_,
    tspi = if (es >= pd) 0 else if (at < pd) (pd - es) / (pd - at) else NA_real_
  )
}


#' Earned Schedule.
#'
#' Measures schedule performance in time instead of money. Earned schedule is
#' the time at which the value earned so far was planned to be earned; comparing
#' it with the time actually elapsed says how early or late the project is.
#'
#' @details
#' [sv()] and [spi()] compare earned with planned value in cost units, and
#' always drift back to 0 and 1 as a project ends, however late, because all the
#' planned value is eventually earned. The earned schedule versions keep working
#' to the end (Lipke, 2003). With actual time \eqn{AT} and planned duration
#' \eqn{PD}:
#' * earned schedule \eqn{ES = C + (EV - PV_C) / (PV_{C+1} - PV_C)}, where
#'   \eqn{C} is the last period whose planned value has been earned;
#' * schedule variance \eqn{SV(t) = ES - AT}, negative when late;
#' * schedule performance index \eqn{SPI(t) = ES / AT};
#' * forecast duration \eqn{EAC(t) = PD / SPI(t)}, which assumes the pace so far
#'   continues;
#' * to-complete index \eqn{TSPI = (PD - ES) / (PD - AT)}, the pace needed to
#'   still finish on time.
#'
#' `eac_t` is `NA` when nothing has been earned, and `tspi` is `NA` once the
#' planned duration has passed with work left. A finished project has `eac_t`
#' equal to the actual time.
#'
#' @param schedule Cumulative planned completion at the end of each period, as
#'   proportions of the total, as in [pv()]. Must be non-decreasing and end at 1.
#' @param actual_per_complete Actual proportion of the work complete, as in
#'   [ev()].
#' @param time_period Number of periods elapsed. May be fractional, and may
#'   exceed the planned duration.
#' @return An S3 object of class `"earned_schedule"`, a list with `es`, `at`,
#'   `planned_duration`, `sv_t`, `spi_t`, `eac_t`, `tspi`, and the inputs
#'   `schedule` and `percent_complete`. Objects of this class have
#'   [print.earned_schedule()], [summary.earned_schedule()] and
#'   [plot.earned_schedule()] methods.
#' @references
#' Lipke, Walter. Schedule is different. The Measurable News (Summer 2003):
#' 31-34.
#'
#' Vanhoucke, Mario. Measuring time: Improving project performance using
#' earned value management. Springer, 2009.
#' @seealso [earned_value()] for the same measures against a [cpm()] baseline.
#' @srrstats {G1.0} *Software lists primary references from published academic literature.*
#' @srrstats {G1.4} *Software uses roxygen2 to document all functions.*
#' @srrstats {G2.0} *Asserts the lengths of all inputs.*
#' @srrstats {G2.1} *Asserts the types of all inputs.*
#' @srrstats {G2.13} *Implements checks for NA values.*
#' @srrstats {G2.15} *Implements checks for NaN values.*
#' @srrstats {G2.16} *Implements checks for Inf values.*
#' @srrstats {G5.2a} *Each error message produced by stop() is unique.*
#' @examples
#' # Ten periods planned; after 6, only 45% is complete.
#' schedule <- c(0.05, 0.12, 0.22, 0.35, 0.50, 0.65, 0.78, 0.88, 0.95, 1)
#' res <- earned_schedule(schedule, actual_per_complete = 0.45, time_period = 6)
#' res
#' res$eac_t
#' @export
earned_schedule <- function(schedule, actual_per_complete, time_period) {
  check_num_input(schedule, "schedule")
  if (length(schedule) == 0) {
    stop("schedule must have at least one period")
  }
  if (any(schedule < 0 | schedule > 1)) {
    stop("schedule must hold proportions between 0 and 1")
  }
  if (is.unsorted(schedule)) {
    stop("schedule must be cumulative, so it cannot decrease")
  }
  if (abs(schedule[length(schedule)] - 1) > 1e-6) {
    stop("schedule must end at 1, the completed plan")
  }
  if (length(actual_per_complete) != 1) {
    stop("actual_per_complete must be one proportion")
  }
  check_num_input(actual_per_complete, "actual_per_complete")
  if (actual_per_complete < 0 || actual_per_complete > 1) {
    stop("actual_per_complete must lie between 0 and 1")
  }
  if (length(time_period) != 1) {
    stop("time_period must be one number of periods")
  }
  check_num_input(time_period, "time_period", bound = "pos")

  time <- c(0, seq_along(schedule))
  value <- c(0, schedule)
  pd <- es_invert(time, value, max(value))
  result <- c(
    es_measures(es_invert(time, value, actual_per_complete), time_period, pd),
    list(schedule = schedule, percent_complete = actual_per_complete)
  )
  class(result) <- "earned_schedule"
  result
}


# Internal: earned schedule lines shared by the print methods. `unit` labels the
# time unit and `project` adds dates when the schedule has a start date.
es_cat <- function(x, unit, project = NULL) {
  num <- function(v) format(round(v, 2), scientific = FALSE)
  cat("Earned schedule:", num(x$es), unit, "of work, after", num(x$at),
      "elapsed", paste0("(", num(x$planned_duration), " planned in all)"), "\n")
  cat("SV(t):", num(x$sv_t), unit,
      if (x$sv_t < 0) "(late)" else if (x$sv_t > 0) "(early)" else "(on plan)",
      "  SPI(t):", num(x$spi_t), "\n")
  day <- if (is.null(project) || is.na(x$eac_t)) "" else sched_date_label(x$eac_t, project)
  cat("Forecast duration at this pace:", if (is.na(x$eac_t)) "undefined" else num(x$eac_t),
      if (nzchar(day)) paste0("(", day, ")"), "\n")
  cat("Pace needed to finish on time (TSPI):",
      if (is.na(x$tspi)) "planned finish has passed" else num(x$tspi), "\n")
}


#' Print earned schedule results.
#'
#' @param x An object of class `"earned_schedule"`.
#' @param ... Additional arguments (not used).
#' @return Invisibly returns `x`.
#' @examples
#' print(earned_schedule(c(0.2, 0.5, 0.8, 1), 0.4, 2))
#' @export
#' @method print earned_schedule
print.earned_schedule <- function(x, ...) {
  cat("Earned Schedule\n")
  es_cat(x, "periods")
  invisible(x)
}


#' Summarize earned schedule results.
#'
#' @param object An object of class `"earned_schedule"`.
#' @param ... Additional arguments (not used).
#' @return An object of class `"summary.earned_schedule"`, a list with the
#'   earned schedule measures, the planned and actual percent complete, and the
#'   forecast overrun as a proportion of the planned duration.
#' @examples
#' summary(earned_schedule(c(0.2, 0.5, 0.8, 1), 0.4, 2))
#' @export
#' @method summary earned_schedule
summary.earned_schedule <- function(object, ...) {
  result <- c(
    object[c("es", "at", "planned_duration", "sv_t", "spi_t", "eac_t", "tspi",
             "percent_complete")],
    list(
      planned_complete = stats::approx(c(0, seq_along(object$schedule)),
                                       c(0, object$schedule), object$at, rule = 2)$y,
      overrun = object$eac_t / object$planned_duration - 1
    )
  )
  class(result) <- "summary.earned_schedule"
  result
}


#' Print an earned schedule summary.
#'
#' @param x An object of class `"summary.earned_schedule"`.
#' @param ... Additional arguments (not used).
#' @return Invisibly returns `x`.
#' @examples
#' print(summary(earned_schedule(c(0.2, 0.5, 0.8, 1), 0.4, 2)))
#' @export
#' @method print summary.earned_schedule
print.summary.earned_schedule <- function(x, ...) {
  cat("Earned Schedule Summary\n")
  cat("-----------------------\n")
  cat(sprintf("Complete: %.1f%% (planned %.1f%%)\n",
              100 * x$percent_complete, 100 * x$planned_complete))
  es_cat(x, "periods")
  if (!is.na(x$overrun)) {
    cat(sprintf("Forecast overrun: %+.1f%% of the planned duration\n", 100 * x$overrun))
  }
  invisible(x)
}


# Internal: planned S-curve with the status point and the earned schedule gap.
es_plot <- function(time, value, es, at, ev, main, xlab, ylab, axis_fn = NULL,
                    ac = NULL, ...) {
  pal <- pra_cols()
  graphics::plot(time, value,
    type = "l", lwd = 2, col = unname(pal["p50"]), main = main, xlab = xlab,
    ylab = ylab, xlim = range(0, time, at), ylim = range(0, value, ac),
    xaxt = "n", yaxt = "n", ...
  )
  if (is.null(axis_fn)) graphics::axis(1) else axis_fn()
  tick <- pretty(graphics::par("usr")[3:4])
  graphics::axis(2, at = tick, labels = format(tick, big.mark = ",",
                                                        scientific = FALSE, trim = TRUE))
  graphics::abline(v = at, lty = 3, col = "grey50")
  graphics::segments(es, ev, at, ev, col = unname(pal["ink"]), lty = 2, lwd = 1.5)
  graphics::points(c(es, at), c(ev, ev), pch = c(1, 19), cex = 1.3, col = unname(pal["fill"]),
                   lwd = 2)
  if (!is.null(ac)) {
    graphics::points(at, ac, pch = 17, cex = 1.3, col = unname(pal["p95"]))
  }
  k <- if (is.null(ac)) 1:4 else 1:5
  graphics::legend("topleft",
    legend = c("Planned", "Earned to date", "When it was planned (ES)",
               "Schedule variance SV(t)", "Actual cost")[k],
    col = unname(pal[c("p50", "fill", "fill", "ink", "p95")])[k],
    pch = c(NA, 19, 1, NA, 17)[k], lty = c(1, NA, NA, 2, NA)[k],
    lwd = c(2, 2, 2, 1.5, NA)[k], cex = 0.8, bg = "white"
  )
}


#' Plot earned schedule results.
#'
#' Draws the planned S-curve, the percent complete at the status time, and the
#' horizontal distance back to the plan, which is the schedule variance in time.
#'
#' @param x An object of class `"earned_schedule"`.
#' @param main,xlab,ylab Optional plot labels.
#' @param ... Additional arguments passed to [graphics::plot()].
#' @return Invisibly returns `x`.
#' @srrstats {G1.4} *Documented with roxygen2.*
#' @seealso [earned_schedule()].
#' @examples
#' plot(earned_schedule(c(0.2, 0.5, 0.8, 1), 0.4, 2))
#' @export
#' @method plot earned_schedule
plot.earned_schedule <- function(x, main = "Earned Schedule", xlab = "Period",
                                 ylab = "Proportion complete", ...) {
  es_plot(c(0, seq_along(x$schedule)), c(0, x$schedule), x$es, x$at,
          x$percent_complete, main, xlab, ylab, ...)
  invisible(x)
}


# Internal: the cost and dates of a baseline plan. Accepts a schedule or its
# cpm() result.
ev_baseline <- function(x) {
  if (inherits(x, "pra_schedule")) x <- cpm(sched_baseline(x))
  if (!inherits(x, "cpm")) {
    stop("x must be a cpm object from cpm(), or a pra_schedule object")
  }
  if (!is.null(x$project$progress)) {
    x <- cpm(sched_baseline(x$project), level = x$leveled)
  }
  a <- x$activities
  p <- x$project
  budget <- p$activities$fixed_cost + a$duration * sched_cost_rate(p)
  if (sum(budget) <= 0) {
    stop(paste(
      "x carries no cost, so it has no planned value. Give the schedule",
      "resource rates or fixed costs"
    ))
  }
  list(id = a$id, ES = a$ES, EF = a$EF, budget = budget, project = p, finish = x$finish)
}


# Internal: vertices of a baseline's cumulative planned value. The curve is
# linear between activity starts and finishes; a zero-duration activity adds a
# jump, recorded as two vertices at one time.
ev_vertices <- function(b) {
  time <- sort(unique(c(0, b$ES, b$EF)))
  after <- ev_planned(b, time)
  lump <- vapply(time, function(t) sum(b$budget[b$EF <= b$ES & b$ES == t]), numeric(1))
  jump <- lump > 0
  out <- data.frame(time = c(time, time[jump]), value = c(after, (after - lump)[jump]))
  out[order(out$time, out$value), ]
}


# Internal: planned value of a baseline at each of `times`.
ev_planned <- function(b, times) {
  drop(sched_cumulative(matrix(b$budget, 1), matrix(b$ES, 1), matrix(b$EF, 1), times))
}


#' Cost Baseline of a Schedule.
#'
#' Time-phases the cost of a planned schedule: each activity's budget (resource
#' cost plus fixed cost) is spread evenly between its planned start and finish.
#' The cumulative total is the planned value curve used in earned value
#' management.
#'
#' @param x A [cpm()] result, resource-leveled or not, or a `"pra_schedule"`
#'   object, for which `cpm(x)` is used.
#' @param by Length of each period, in the schedule's time unit. Default 1.
#' @return A data frame with one row per period end: `time`, cumulative planned
#'   value `pv`, the value planned in that `period`, and `fraction`, the
#'   cumulative proportion of the budget, which can be passed to [pv()] and
#'   [earned_schedule()] as `schedule`.
#' @srrstats {G1.4} *Software uses roxygen2 to document all functions.*
#' @srrstats {G2.1} *Asserts the types of all inputs.*
#' @seealso [earned_value()], which measures progress against this baseline.
#' @examples
#' proj <- project_schedule(
#'   data.frame(id = c("A", "B"), duration = c(4, 6), fixed_cost = c(1000, 3000)),
#'   data.frame(source = "A", target = "B")
#' )
#' base <- cost_baseline(proj)
#' base
#' pv(bac = 4000, schedule = base$fraction, time_period = 7)
#' @export
cost_baseline <- function(x, by = 1) {
  b <- ev_baseline(x)
  if (length(by) != 1) {
    stop("by must be one period length")
  }
  check_num_input(by, "by", bound = "pos")
  periods <- max(1, ceiling(b$finish / by - 1e-9))
  time <- seq_len(periods) * by
  pv <- ev_planned(b, time)
  data.frame(time = time, pv = pv, period = diff(c(0, pv)), fraction = pv / sum(b$budget))
}


#' Earned Value Management Against a Schedule Baseline.
#'
#' Reports cost and schedule performance of a project in progress against its
#' [cpm()] plan. Planned value comes from the plan's own dates and costs, so the
#' only inputs are how complete each activity is and what has been spent.
#'
#' @details
#' Planned value spreads each activity's budget evenly over its planned dates.
#' Earned value is each activity's budget times its percent complete. Schedule
#' performance is reported both in cost units and in time; see
#' [earned_schedule()] for why the time version is the more reliable of the two
#' late in a project. `eac` assumes cost performance to date continues
#' (`bac / cpi`), the `"typical"` method of [eac()].
#'
#' Performance is measured against the original plan. If `x` has progress from
#' [schedule_update()], it is set aside and the plan before it is used.
#'
#' @param x A [cpm()] result, resource-leveled or not, or a `"pra_schedule"`
#'   object, for which `cpm(x)` is used.
#' @param at Status time in the schedule's time unit from its start, or a `Date`
#'   when the schedule has a `start_date` and a `time_unit` of days or weeks.
#' @param percent_complete Named numeric vector of proportions complete (0 to 1),
#'   named by activity id. Activities left out have not started.
#' @param actual_cost Cost to date: one total, or a vector named by activity id,
#'   which adds each activity's cost variance to the `activities` table.
#' @return An S3 object of class `"earned_value"`, a list with:
#' \describe{
#'   \item{bac, pv, ev, ac}{Budget at completion, and planned value, earned value
#'     and actual cost to date.}
#'   \item{sv, cv, spi, cpi}{Variances and indices in cost units; an index is
#'     `NA` when its denominator is 0.}
#'   \item{eac, etc, vac, tcpi}{Estimate at and to complete, variance at
#'     completion, and the cost performance needed to finish on budget. `NA` when
#'     undefined.}
#'   \item{schedule}{The [earned_schedule()] measures: `es`, `at`,
#'     `planned_duration`, `sv_t`, `spi_t`, `eac_t` and `tspi`.}
#'   \item{activities}{Data frame of each activity's budget, planned and actual
#'     percent complete, `pv`, `ev`, `sv`, and with costs by activity `ac` and
#'     `cv`.}
#'   \item{curve}{The planned value curve as a data frame of `time` and `value`.}
#'   \item{project}{The schedule.}
#' }
#' Objects of this class have [print.earned_value()], [summary.earned_value()]
#' and [plot.earned_value()] methods.
#' @references
#' Lipke, Walter. Schedule is different. The Measurable News (Summer 2003):
#' 31-34.
#'
#' Damnjanovic, Ivan, and Kenneth Reinschmidt. Data analytics for engineering
#' and construction project risk management. Cham, Switzerland: Springer, 2020.
#' @srrstats {G1.0} *Software lists primary references from published academic literature.*
#' @srrstats {G1.4} *Software uses roxygen2 to document all functions.*
#' @srrstats {G2.1} *Asserts the types of all inputs.*
#' @srrstats {G2.13} *Implements checks for NA values.*
#' @srrstats {G5.2a} *Each error message produced by stop() is unique.*
#' @seealso [cost_baseline()] for the plan it is measured against;
#'   [earned_schedule()] when only period totals are available; [schedule_update()] to
#'   forecast the remaining work; the guide
#'   [How to report whether a project is late](https://paulgovan.github.io/PRA/articles/howto-late.html).
#' @examples
#' proj <- project_schedule(
#'   data.frame(id = c("Design", "Build", "Test"), duration = c(4, 8, 3),
#'              fixed_cost = c(20000, 80000, 15000)),
#'   data.frame(source = c("Design", "Build"), target = c("Build", "Test")),
#'   time_unit = "weeks", start_date = "2027-01-04"
#' )
#' status <- earned_value(cpm(proj), at = 8,
#'   percent_complete = c(Design = 1, Build = 0.3), actual_cost = 52000
#' )
#' status
#' status$schedule$eac_t
#' plot(status)
#' @export
earned_value <- function(x, at, percent_complete, actual_cost) {
  b <- ev_baseline(x)
  if (inherits(at, "Date")) at <- sched_date_to_time(at, b$project, "at")
  if (length(at) != 1) {
    stop("at must be a single status time")
  }
  check_num_input(at, "at", bound = "pos")

  by_id <- function(v, label) {
    if (is.null(names(v))) {
      stop(paste(label, "must be named by activity id"))
    }
    unknown <- setdiff(names(v), b$id)
    if (length(unknown) > 0) {
      stop(paste0(label, " names must be activity ids. Unknown: ",
                  paste(unknown, collapse = ", ")))
    }
    if (anyDuplicated(names(v))) {
      stop(paste(label, "must not name an activity twice"))
    }
    out <- stats::setNames(numeric(length(b$id)), b$id)
    out[names(v)] <- v
    unname(out)
  }
  check_num_input(percent_complete, "percent_complete")
  if (any(percent_complete < 0 | percent_complete > 1)) {
    stop("percent_complete must hold proportions between 0 and 1")
  }
  pct <- by_id(percent_complete, "percent_complete")
  check_num_input(actual_cost, "actual_cost", bound = "nonneg")
  if (length(actual_cost) == 0 || (length(actual_cost) > 1 && is.null(names(actual_cost)))) {
    stop("actual_cost must be one total, or a vector named by activity id")
  }
  ac_by_act <- if (!is.null(names(actual_cost))) by_id(actual_cost, "actual_cost")

  planned <- pmin(pmax((at - b$ES) / ifelse(b$EF > b$ES, b$EF - b$ES, 1), 0), 1)
  planned[b$EF <= b$ES] <- as.numeric(at >= b$ES[b$EF <= b$ES])
  act <- data.frame(
    id = b$id, budget = b$budget, planned_complete = planned, percent_complete = pct,
    pv = b$budget * planned, ev = b$budget * pct, stringsAsFactors = FALSE
  )
  act$sv <- act$ev - act$pv
  if (!is.null(ac_by_act)) {
    act$ac <- ac_by_act
    act$cv <- act$ev - act$ac
  }

  bac <- sum(b$budget)
  pv <- sum(act$pv)
  ev <- sum(act$ev)
  ac <- sum(actual_cost)
  ratio <- function(a, b) if (b > 0) a / b else NA_real_
  cpi <- ratio(ev, ac)
  eac <- if (is.na(cpi) || cpi == 0) NA_real_ else bac / cpi
  curve <- ev_vertices(b)
  pd <- es_invert(curve$time, curve$value, bac)

  result <- list(
    bac = bac, pv = pv, ev = ev, ac = ac,
    sv = ev - pv, cv = ev - ac, spi = ratio(ev, pv), cpi = cpi,
    eac = eac, etc = eac - ac, vac = bac - eac, tcpi = ratio(bac - ev, bac - ac),
    schedule = es_measures(es_invert(curve$time, curve$value, ev), at, pd),
    activities = act, curve = curve, project = b$project
  )
  class(result) <- "earned_value"
  result
}


#' Print earned value results.
#'
#' @param x An object of class `"earned_value"`.
#' @param ... Additional arguments (not used).
#' @return Invisibly returns `x`.
#' @examples
#' proj <- project_schedule(data.frame(id = "A", duration = 10, fixed_cost = 500))
#' print(earned_value(proj, at = 5, percent_complete = c(A = 0.4), actual_cost = 250))
#' @export
#' @method print earned_value
print.earned_value <- function(x, ...) {
  money <- function(v) {
    if (is.na(v)) "undefined" else format(signif(v, 6), big.mark = ",", scientific = FALSE)
  }
  idx <- function(v) if (is.na(v)) "undefined" else format(round(v, 2))
  cat("Earned Value Management\n")
  cat("Budget at completion:", money(x$bac), "\n")
  cat("Planned value:", money(x$pv), "  Earned value:", money(x$ev),
      "  Actual cost:", money(x$ac), "\n\n")
  cat("Cost\n")
  cat("CV:", money(x$cv), if (x$cv < 0) "(over budget)" else if (x$cv > 0) "(under budget)",
      "  CPI:", idx(x$cpi), "\n")
  cat("Estimate at completion:", money(x$eac), "  TCPI:", idx(x$tcpi), "\n\n")
  cat("Schedule\n")
  es_cat(x$schedule, x$project$time_unit, x$project)
  invisible(x)
}


#' Summarize earned value results.
#'
#' @param object An object of class `"earned_value"`.
#' @param ... Additional arguments (not used).
#' @return An object of class `"summary.earned_value"`: the input object plus
#'   `behind`, the activities whose earned value is below plan, most behind
#'   first.
#' @examples
#' proj <- project_schedule(data.frame(id = "A", duration = 10, fixed_cost = 500))
#' summary(earned_value(proj, at = 5, percent_complete = c(A = 0.4), actual_cost = 250))
#' @export
#' @method summary earned_value
summary.earned_value <- function(object, ...) {
  act <- object$activities
  late <- act[act$sv < -1e-9 * object$bac, , drop = FALSE]
  result <- unclass(object)
  result$behind <- late[order(late$sv), , drop = FALSE]
  class(result) <- "summary.earned_value"
  result
}


#' Print an earned value summary.
#'
#' @param x An object of class `"summary.earned_value"`.
#' @param ... Additional arguments (not used).
#' @return Invisibly returns `x`.
#' @examples
#' proj <- project_schedule(data.frame(id = "A", duration = 10, fixed_cost = 500))
#' print(summary(earned_value(proj, at = 5, percent_complete = c(A = 0.4),
#'                            actual_cost = 250)))
#' @export
#' @method print summary.earned_value
print.summary.earned_value <- function(x, ...) {
  print.earned_value(x)
  if (nrow(x$behind) == 0) {
    cat("\nNo activity is behind its planned value.\n")
    return(invisible(x))
  }
  cat("\nActivities behind plan\n")
  tab <- x$behind
  pct <- c("planned_complete", "percent_complete")
  tab[pct] <- lapply(tab[pct], function(v) sprintf("%.0f%%", 100 * v))
  num <- vapply(tab, is.numeric, logical(1))
  tab[num] <- lapply(tab[num], function(v) {
    format(signif(v, 6), big.mark = ",", scientific = FALSE, trim = TRUE)
  })
  print(tab, row.names = FALSE)
  invisible(x)
}


#' Plot earned value results.
#'
#' Draws the planned value curve with earned value and actual cost at the status
#' time, and the schedule variance as the horizontal distance back to the plan.
#'
#' @param x An object of class `"earned_value"`.
#' @param main,xlab,ylab Optional plot labels.
#' @param ... Additional arguments passed to [graphics::plot()].
#' @return Invisibly returns `x`.
#' @srrstats {G1.4} *Documented with roxygen2.*
#' @seealso [earned_value()].
#' @examples
#' proj <- project_schedule(data.frame(id = "A", duration = 10, fixed_cost = 500))
#' plot(earned_value(proj, at = 5, percent_complete = c(A = 0.4), actual_cost = 250))
#' @export
#' @method plot earned_value
plot.earned_value <- function(x, main = "Earned Value", xlab = NULL,
                              ylab = "Cumulative cost", ...) {
  if (is.null(xlab)) xlab <- sched_xlab(x$project)
  es_plot(x$curve$time, x$curve$value, x$schedule$es, x$schedule$at, x$ev,
          main, xlab, ylab, axis_fn = sched_axis_fn(x$project), ac = x$ac, ...)
  invisible(x)
}
