# Joint cost and schedule confidence for schedule risk analysis results.


# Internal: number of iterations out of `n` needed to reach confidence `p`. The
# small offset stops products such as 0.07 * 100 from rounding up by one.
jcl_count <- function(p, n) {
  min(n, max(1, ceiling(p * n - 1e-9)))
}


# Internal: for each confidence level in `p`, the finish and cost at the lowest
# common percentile whose joint probability reaches it. An iteration meets the
# finish and cost ranked `r` exactly when both of its own ranks are at most `r`,
# so the rank needed is an order statistic of the larger of the two ranks.
jcl_pairs <- function(finish, cost, p) {
  n <- length(finish)
  u <- sort(pmax(rank(finish, ties.method = "min"), rank(cost, ties.method = "min")))
  r <- u[vapply(p, jcl_count, numeric(1), n = n)]
  f <- sort(finish)[r]
  k <- sort(cost)[r]
  data.frame(
    confidence = p, finish = f, cost = k, percentile = r / n,
    achieved = vapply(seq_along(p), function(i) mean(finish <= f[i] & cost <= k[i]),
                      numeric(1))
  )
}


# Internal: the lowest cost that reaches joint confidence `p` at each of up to
# `n_points` finish dates, tracing every finish and cost pair on the contour.
jcl_frontier <- function(finish, cost, p, n_points = 100) {
  n <- length(finish)
  k <- jcl_count(p, n)
  f <- unique(sort(finish)[unique(round(seq(k, n, length.out = n_points)))])
  data.frame(
    finish = f,
    cost = vapply(f, function(t) sort(cost[finish <= t])[k], numeric(1))
  )
}


# Internal: a Date finish target as elapsed time units from the project start,
# matching how the plots place dates on the time axis.
jcl_date_to_time <- function(date, project) {
  if (length(date) != 1 || is.na(date)) {
    stop("finish must be one non-missing Date when given as a Date")
  }
  days <- sched_unit_days(project)
  if (is.null(project$start_date) || is.null(days)) {
    stop(paste(
      "finish can only be a Date when the schedule has a start_date and a",
      "time_unit of days or weeks; give it as a number of time units instead"
    ))
  }
  as.numeric(date - project$start_date) / days
}


# Internal: ", by <date>" for an elapsed time, or "" for an undated schedule. The
# date is rounded up, so passing it back as a target never misses the time.
jcl_date_label <- function(t, project) {
  days <- sched_unit_days(project)
  if (is.null(project$start_date) || is.null(days)) return(rep("", length(t)))
  d <- ceiling(t * days - sched_tol(max(t * days)))
  format(project$start_date + d, "%d %b %Y")
}


# Internal: a finish or cost target, defaulting to the deterministic plan.
jcl_target <- function(v, default, label) {
  if (is.null(v)) return(default)
  if (!is.numeric(v) || length(v) != 1) {
    stop(paste0(label, " must be a single number"))
  }
  if (is.nan(v)) stop(paste0(label, " must not be NaN"))
  if (is.na(v)) stop(paste0(label, " must not be NA"))
  if (is.infinite(v)) stop(paste0(label, " must not be infinite"))
  as.numeric(v)
}


#' Joint Cost and Schedule Confidence.
#'
#' The probability that a project meets a finish date *and* a budget together,
#' from the results of a schedule risk analysis. Also finds the finish and cost
#' needed to reach a chosen joint confidence level (JCL).
#'
#' @details
#' Separate finish and cost percentiles say nothing about meeting both. The
#' joint probability can be no higher than the smaller of the two, and is lower
#' unless the iterations that meet one target also meet the other. A P70 finish
#' paired with a P70 cost therefore gives at most 70% joint confidence, and
#' usually less. [sra()] simulates finish and cost together in every iteration,
#' so their dependence (longer activities cost more, and a risk can hit both) is
#' already in its results.
#'
#' Many finish and cost pairs reach the same joint confidence: a later date
#' allows a tighter budget, and the reverse. `pair` reports the balanced one,
#' with finish and cost at the same percentile. `frontier` traces the others,
#' giving the lowest cost that reaches the confidence level at each finish.
#' Prefer pairs near its middle: at the ends, one target is so loose that it
#' protects nothing.
#'
#' The default `confidence` of 0.70 follows NASA, whose policy is to budget
#' projects above $250 million at a 70% joint confidence level unless another
#' level is approved (NASA, 2015).
#'
#' @param x An `"sra"` object from [sra()], for a schedule that carries cost
#'   (resource rates, fixed costs or risk cost impacts).
#' @param finish Target finish, in the schedule's time unit from its start, or a
#'   `Date` when the schedule has a `start_date` and a `time_unit` of days or
#'   weeks. Defaults to the deterministic finish.
#' @param cost Target cost. Defaults to the deterministic cost.
#' @param confidence Joint confidence level for `pair` and `frontier`, between 0
#'   and 1. Default 0.70.
#' @return An S3 object of class `"joint_confidence"`, a list with:
#' \describe{
#'   \item{finish_target, cost_target}{The targets assessed.}
#'   \item{prob_finish, prob_cost}{Probability of meeting each target on its
#'     own.}
#'   \item{prob_joint}{Probability of meeting both.}
#'   \item{outcomes}{Named probabilities of the four outcomes, which sum to 1:
#'     `both`, `finish_only`, `cost_only` and `neither`.}
#'   \item{confidence}{The joint confidence level requested.}
#'   \item{pair}{One-row data frame with the balanced `finish` and `cost` for
#'     that level, their common `percentile`, and the joint probability
#'     `achieved`.}
#'   \item{frontier}{Data frame of `finish` and `cost` pairs that reach the
#'     level.}
#'   \item{correlation}{Spearman rank correlation of finish and cost (`NA` when
#'     either is constant).}
#'   \item{simulations}{Data frame of the simulated `finish` and `cost`.}
#'   \item{num_sims, leveled, time_unit, project}{Settings and the schedule.}
#' }
#' Objects of this class have [print.joint_confidence()],
#' [summary.joint_confidence()] and [plot.joint_confidence()] methods.
#' @references
#' National Aeronautics and Space Administration. NASA Cost Estimating Handbook,
#' Version 4.0, Appendix J: Joint Cost and Schedule Confidence Level (JCL)
#' Analysis. Washington, DC: NASA, 2015.
#'
#' AACE International. Recommended Practice 57R-09: Integrated Cost and Schedule
#' Risk Analysis Using Risk Drivers and Monte Carlo Simulation of a CPM Model.
#' Morgantown, WV: AACE International, 2019.
#' @seealso [sra()] for the simulation and [contingency()] for a reserve on the
#'   finish alone.
#' @srrstats {G1.0} *Software lists primary references.*
#' @srrstats {G1.4} *Software uses roxygen2 to document all functions.*
#' @srrstats {G2.0} *Asserts that finish, cost and confidence are single values.*
#' @srrstats {G2.1} *Asserts the types of all inputs.*
#' @srrstats {G2.2} *Prohibits multivariate input to univariate parameters.*
#' @srrstats {G2.13} *Implements checks for NA values in all targets.*
#' @srrstats {G2.15} *Implements checks for NaN values in all targets.*
#' @srrstats {G2.16} *Implements checks for Inf values in all targets.*
#' @srrstats {G5.2a} *Each error message produced by stop() is unique.*
#' @examples
#' proj <- project_schedule(
#'   data.frame(id = c("A", "B", "C"), duration = c(3, 5, 4),
#'              fixed_cost = c(1000, 0, 500)),
#'   data.frame(source = c("A", "A"), target = c("B", "C")),
#'   duration_dists = list(
#'     B = list(type = "triangular", a = 4, b = 5, c = 9),
#'     C = list(type = "triangular", a = 3, b = 4, c = 8)
#'   ),
#'   resources = data.frame(id = "crew", rate = 200),
#'   assignments = data.frame(activity = c("B", "C"), resource = "crew", units = 1)
#' )
#' set.seed(42)
#' res <- sra(proj, num_sims = 2000)
#'
#' # How likely is the plan to hold on both cost and finish?
#' joint_confidence(res)
#'
#' # A specific finish and budget, and what 80% joint confidence would take.
#' jcl <- joint_confidence(res, finish = 10, cost = 4000, confidence = 0.80)
#' jcl$prob_joint
#' jcl$pair
#' plot(jcl)
#' @export
joint_confidence <- function(x, finish = NULL, cost = NULL, confidence = 0.70) {
  if (!inherits(x, "sra")) {
    stop("x must be an sra object returned by sra()")
  }
  if (all(x$cost_distribution == 0)) {
    stop(paste(
      "x carries no cost, so joint confidence is undefined. Give the schedule",
      "resource rates, fixed costs or risk cost impacts"
    ))
  }
  if (inherits(finish, "Date")) finish <- jcl_date_to_time(finish, x$project)
  finish <- jcl_target(finish, x$deterministic$finish, "finish")
  cost <- jcl_target(cost, x$deterministic$cost, "cost")
  confidence <- jcl_target(confidence, 0.70, "confidence")
  if (confidence <= 0 || confidence >= 1) {
    stop("confidence must be between 0 and 1, for example 0.70")
  }

  sim_finish <- x$total_distribution
  sim_cost <- x$cost_distribution
  on_time <- sim_finish <= finish + sched_tol(finish)
  on_budget <- sim_cost <= cost + sched_tol(cost)

  result <- list(
    finish_target = finish,
    cost_target = cost,
    prob_finish = mean(on_time),
    prob_cost = mean(on_budget),
    prob_joint = mean(on_time & on_budget),
    outcomes = c(
      both = mean(on_time & on_budget),
      finish_only = mean(on_time & !on_budget),
      cost_only = mean(!on_time & on_budget),
      neither = mean(!on_time & !on_budget)
    ),
    confidence = confidence,
    pair = jcl_pairs(sim_finish, sim_cost, confidence),
    frontier = jcl_frontier(sim_finish, sim_cost, confidence),
    correlation = safe_spearman(sim_finish, sim_cost),
    simulations = data.frame(finish = sim_finish, cost = sim_cost),
    num_sims = x$num_sims,
    leveled = x$leveled,
    time_unit = x$project$time_unit,
    project = x$project
  )
  class(result) <- "joint_confidence"
  result
}


# Internal: a finish as "63.72 weeks (05 Apr 2028)", without the date when the
# schedule is undated.
jcl_time <- function(t, x) {
  d <- jcl_date_label(t, x$project)
  paste0(format(signif(t, 4), scientific = FALSE), " ", x$time_unit, if (nzchar(d)) paste0(" (", d, ")"))
}


# Internal: the target and probability lines shared by the print methods.
jcl_cat_targets <- function(x) {
  cat("Finish within ", jcl_time(x$finish_target, x), ": ",
      sprintf("%.1f%%", 100 * x$prob_finish), "\n", sep = "")
  cat("Cost within ", format(signif(x$cost_target, 6), big.mark = ",", scientific = FALSE), ": ",
      sprintf("%.1f%%", 100 * x$prob_cost), "\n", sep = "")
  cat("Both together: ", sprintf("%.1f%%", 100 * x$prob_joint), "\n", sep = "")
}


#' Print joint cost and schedule confidence.
#'
#' @param x An object of class `"joint_confidence"`.
#' @param ... Additional arguments (not used).
#' @return Invisibly returns `x`.
#' @examples
#' proj <- project_schedule(
#'   data.frame(id = "A"),
#'   duration_dists = list(A = list(type = "triangular", a = 2, b = 3, c = 6)),
#'   resources = data.frame(id = "crew", rate = 100),
#'   assignments = data.frame(activity = "A", resource = "crew", units = 1)
#' )
#' print(joint_confidence(sra(proj, num_sims = 500)))
#' @export
#' @method print joint_confidence
print.joint_confidence <- function(x, ...) {
  cat("Joint Cost and Schedule Confidence", if (x$leveled) "(resource-leveled)", "\n")
  cat("Iterations:", format(x$num_sims, big.mark = ",", scientific = FALSE), "\n")
  jcl_cat_targets(x)
  cat("For ", format(100 * x$confidence), "% joint confidence: finish within ",
      jcl_time(x$pair$finish, x), " and cost within ",
      format(signif(x$pair$cost, 6), big.mark = ",", scientific = FALSE),
      sprintf(" (each at P%.0f)", 100 * x$pair$percentile), "\n", sep = "")
  invisible(x)
}


#' Summarize joint cost and schedule confidence.
#'
#' @param object An object of class `"joint_confidence"`.
#' @param levels Joint confidence levels to tabulate, each between 0 and 1. The
#'   object's own `confidence` is always included.
#' @param ... Additional arguments (not used).
#' @return An object of class `"summary.joint_confidence"`, a list with the
#'   targets, the probability of meeting each and both, the four `outcomes`, the
#'   rank `correlation` of finish and cost, and `pairs`, a data frame of the
#'   balanced finish and cost for each confidence level.
#' @examples
#' proj <- project_schedule(
#'   data.frame(id = "A"),
#'   duration_dists = list(A = list(type = "triangular", a = 2, b = 3, c = 6)),
#'   resources = data.frame(id = "crew", rate = 100),
#'   assignments = data.frame(activity = "A", resource = "crew", units = 1)
#' )
#' summary(joint_confidence(sra(proj, num_sims = 500)))
#' @export
#' @method summary joint_confidence
summary.joint_confidence <- function(object, levels = c(0.5, 0.6, 0.7, 0.8, 0.9), ...) {
  if (!is.numeric(levels) || length(levels) == 0 || anyNA(levels) ||
      any(levels <= 0 | levels >= 1)) {
    stop("levels must be numbers between 0 and 1")
  }
  result <- object[c("finish_target", "cost_target", "prob_finish", "prob_cost",
                     "prob_joint", "outcomes", "correlation", "num_sims",
                     "leveled", "time_unit", "project")]
  result$pairs <- jcl_pairs(
    object$simulations$finish, object$simulations$cost,
    sort(unique(c(levels, object$confidence)))
  )
  class(result) <- "summary.joint_confidence"
  result
}


#' Print a joint cost and schedule confidence summary.
#'
#' @param x An object of class `"summary.joint_confidence"`.
#' @param ... Additional arguments (not used).
#' @return Invisibly returns `x`.
#' @examples
#' proj <- project_schedule(
#'   data.frame(id = "A"),
#'   duration_dists = list(A = list(type = "triangular", a = 2, b = 3, c = 6)),
#'   resources = data.frame(id = "crew", rate = 100),
#'   assignments = data.frame(activity = "A", resource = "crew", units = 1)
#' )
#' print(summary(joint_confidence(sra(proj, num_sims = 500))))
#' @export
#' @method print summary.joint_confidence
print.summary.joint_confidence <- function(x, ...) {
  cat("Joint Cost and Schedule Confidence Summary",
      if (x$leveled) "(resource-leveled)", "\n")
  cat("------------------------------\n")
  cat("Iterations:", format(x$num_sims, big.mark = ",", scientific = FALSE), "\n\n")
  jcl_cat_targets(x)
  cat(sprintf("Finish only: %.1f%%   Cost only: %.1f%%   Neither: %.1f%%\n",
              100 * x$outcomes[["finish_only"]], 100 * x$outcomes[["cost_only"]],
              100 * x$outcomes[["neither"]]))
  if (!is.na(x$correlation)) {
    cat("Rank correlation of finish and cost:", format(round(x$correlation, 3)), "\n")
  }
  cat("\nFinish (", x$time_unit, ") and cost by joint confidence\n", sep = "")
  tab <- data.frame(
    confidence = sprintf("%g%%", 100 * x$pairs$confidence),
    finish = signif(x$pairs$finish, 4),
    cost = format(signif(x$pairs$cost, 6), big.mark = ",", trim = TRUE, scientific = FALSE),
    percentile = sprintf("P%.0f", 100 * x$pairs$percentile)
  )
  dates <- jcl_date_label(x$pairs$finish, x$project)
  if (all(nzchar(dates))) {
    tab <- cbind(tab[1:2], date = dates, tab[3:4])
  }
  print(tab, row.names = FALSE)
  invisible(x)
}


#' Plot joint cost and schedule confidence.
#'
#' Scatter plot of simulated finish against cost, colored by which targets each
#' iteration meets. Dashed lines mark the targets, the solid line is the
#' frontier of finish and cost pairs that reach the joint confidence level, and
#' the diamond is the balanced pair.
#'
#' @param x An object of class `"joint_confidence"`.
#' @param max_points Maximum number of iterations to draw. Probabilities always
#'   use every iteration. Default 3000.
#' @param main,xlab,ylab Optional plot labels.
#' @param ... Additional arguments passed to [graphics::plot()].
#' @return Invisibly returns `x`.
#' @srrstats {G1.4} *Documented with roxygen2.*
#' @examples
#' proj <- project_schedule(
#'   data.frame(id = c("A", "B")),
#'   data.frame(source = "A", target = "B"),
#'   duration_dists = list(
#'     A = list(type = "triangular", a = 2, b = 3, c = 6),
#'     B = list(type = "triangular", a = 4, b = 5, c = 9)
#'   ),
#'   resources = data.frame(id = c("crew", "crane"), rate = c(100, 400)),
#'   assignments = data.frame(
#'     activity = c("A", "B"), resource = c("crew", "crane"), units = 1
#'   )
#' )
#' plot(joint_confidence(sra(proj, num_sims = 1000)))
#' @export
#' @method plot joint_confidence
plot.joint_confidence <- function(x, max_points = 3000, main = NULL, xlab = NULL,
                                  ylab = NULL, ...) {
  if (!is.numeric(max_points) || length(max_points) != 1 || is.na(max_points) ||
      max_points < 1) {
    stop("max_points must be a single number of at least 1")
  }
  pal <- pra_cols()
  axis_fn <- sched_axis_fn(x$project)
  if (is.null(main)) main <- "Joint Cost and Schedule Confidence"
  if (is.null(xlab)) {
    xlab <- paste0("Project finish (", if (is.null(axis_fn)) x$time_unit else "date", ")")
  }
  if (is.null(ylab)) ylab <- "Project cost"

  f <- x$simulations$finish
  k <- x$simulations$cost
  on_time <- f <= x$finish_target + sched_tol(x$finish_target)
  on_budget <- k <= x$cost_target + sched_tol(x$cost_target)
  cols <- c(both = unname(pal["fill"]), finish_only = unname(pal["p50"]),
            cost_only = "#d68910", neither = "#95a5a6")
  outcome <- ifelse(on_time, ifelse(on_budget, 1, 2), ifelse(on_budget, 3, 4))

  # Iterations are exchangeable, so an evenly spaced subset is a fair sample and
  # leaves the random number stream alone.
  idx <- unique(round(seq(1, length(f), length.out = min(length(f), max_points))))
  graphics::plot(f[idx], k[idx],
    pch = 16, cex = 0.5, col = paste0(cols[outcome[idx]], "80"),
    xlim = range(f, x$finish_target), ylim = range(k, x$cost_target),
    main = main, xlab = xlab, ylab = ylab, xaxt = "n", yaxt = "n", ...
  )
  if (is.null(axis_fn)) graphics::axis(1) else axis_fn()
  at <- pretty(graphics::par("usr")[3:4])
  graphics::axis(2, at = at, labels = format(at, big.mark = ",", scientific = FALSE, trim = TRUE))
  graphics::abline(v = x$finish_target, h = x$cost_target,
                   col = unname(pal["ink"]), lty = 2)
  graphics::lines(x$frontier$finish, x$frontier$cost,
                  col = unname(pal["p95"]), lwd = 2)
  graphics::points(x$pair$finish, x$pair$cost, pch = 23, cex = 1.6,
                   bg = unname(pal["p95"]), col = "white")
  graphics::legend("topleft",
    legend = c(
      sprintf("%s (%.1f%%)",
              c("Meets both targets", "Finish only", "Cost only", "Neither"),
              100 * x$outcomes),
      "Targets",
      sprintf("%g%% joint confidence", 100 * x$confidence)
    ),
    col = c(unname(cols), unname(pal[c("ink", "p95")])),
    pch = c(16, 16, 16, 16, NA, NA), lty = c(NA, NA, NA, NA, 2, 1),
    lwd = c(NA, NA, NA, NA, 1, 2), cex = 0.75, bg = "white"
  )
  invisible(x)
}
