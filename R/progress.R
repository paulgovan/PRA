# Progress: rescheduling the remaining work of a project under way.


# Internal: what the scheduling engine needs to know about constraints and
# progress, derived from the schedule once.
#
# An activity that has started keeps its actual start whatever its links say,
# and continues from the status time (progress override). `pred` and `succ` are
# the links that still constrain something: none into a started activity, and,
# looking backward, no start-to-start or start-to-finish link out of one, since
# its start is history.
sched_engine <- function(x) {
  n <- nrow(x$activities)
  pg <- x$progress
  started <- if (is.null(pg)) rep(FALSE, n) else !is.na(pg$actual_start)
  complete <- if (is.null(pg)) rep(FALSE, n) else !is.na(pg$actual_finish)
  floor <- pmax(x$activities$start_no_earlier, 0)
  floor[is.na(floor)] <- 0
  if (!is.null(pg)) floor <- pmax(floor, pg$status)
  lk <- x$links
  from_start <- lk$type %in% c("SS", "SF")
  list(
    started = started, complete = complete, floor = floor,
    actual_start = if (is.null(pg)) rep(NA_real_, n) else pg$actual_start,
    pred = lapply(seq_len(n), function(j) if (started[j]) integer(0) else x$pred[[j]]),
    succ = lapply(seq_len(n), function(i) {
      l <- x$succ[[i]]
      l[!started[lk$to_idx[l]] & !(started[i] & from_start[l])]
    })
  )
}


# Internal: effective durations given progress. `D` is an iterations x
# activities matrix of full durations and `added` the risk delays on top. A
# completed activity lasts as long as it did; one in progress lasts from its
# actual start to the status time plus its remaining share of the full duration.
# Also returns `past`, the part of each duration already spent.
sched_progress_durations <- function(D, x, added = 0) {
  pg <- x$progress
  D <- pmax(D, 0)
  if (is.null(pg)) {
    out <- D + added
    out[out < 0] <- 0
    return(list(D = out, past = NULL))
  }
  e <- x$engine
  m <- nrow(D)
  past <- numeric(ncol(D))
  past[e$complete] <- (pg$actual_finish - pg$actual_start)[e$complete]
  going <- e$started & !e$complete
  past[going] <- pg$status - pg$actual_start[going]
  base <- x$activities$duration
  for (j in which(going)) {
    D[, j] <- if (base[j] > 0) D[, j] * pg$remaining[j] / base[j] else pg$remaining[j]
  }
  D <- D + added
  D[D < 0] <- 0
  D[, e$complete] <- 0
  past <- matrix(past, m, ncol(D), byrow = TRUE)
  list(D = D + past, past = past)
}


# Internal: the plan without its progress, which is the baseline performance is
# measured against.
sched_baseline <- function(x) {
  if (is.null(x$progress)) return(x)
  x$progress <- NULL
  x$engine <- sched_engine(x)
  x
}


#' Update a Schedule with Progress.
#'
#' Records what has actually happened by a status date, so that [cpm()] and
#' [sra()] reschedule only the work that is left. Completed activities keep their
#' actual dates, activities in progress continue from the status date, and
#' nothing that has not started can start before it.
#'
#' @details
#' **Activities in progress.** `remaining` is the expected duration still to go.
#' In [sra()] its uncertainty is the activity's own, scaled down: an activity
#' planned at 10 with 4 remaining gets 40% of each sampled duration. Risk events
#' can still delay it by their full impact.
#'
#' **Completed activities.** They are certain, never critical, and have no float.
#' A risk event no longer affects them; once every activity it names is complete,
#' it adds neither time nor cost.
#'
#' **Out-of-sequence work.** An activity that has started continues from the
#' status date even if a predecessor is unfinished (progress override).
#'
#' **Cost.** [cpm()] and [sra()] price work done at planned rates for its actual
#' duration, not at its recorded cost. Use [earned_value()] to compare actual
#' cost with plan; it always measures against the schedule as it was before any
#' update.
#'
#' Each call replaces any earlier progress, so give the full status every time.
#'
#' @param x A `"pra_schedule"` object from [project_schedule()].
#' @param status The status time: a number of time units from the project start,
#'   or a `Date` when the schedule has a `start_date` and a `time_unit` of days
#'   or weeks. With a working calendar, that day's work is included.
#' @param progress A data frame with one row per activity that has started and
#'   columns `activity` and `actual_start`; `actual_finish` for completed
#'   activities, and `remaining` for those in progress (`NA` otherwise). Actual
#'   times are numbers or dates, like `status`. `NULL` when nothing has started.
#' @return The schedule, still of class `"pra_schedule"`, with its progress.
#' @srrstats {G1.4} *Software uses roxygen2 to document all functions.*
#' @srrstats {G2.1} *Asserts the types of all inputs.*
#' @srrstats {G2.13} *Implements checks for missing values.*
#' @srrstats {G5.2a} *Each error message produced by stop() is unique.*
#' @seealso [project_schedule()] to build the schedule; [earned_value()] to measure
#'   performance against the plan; the guide
#'   [How to update a schedule with progress](https://paulgovan.github.io/PRA/articles/howto-progress.html).
#' @examples
#' proj <- project_schedule(
#'   data.frame(id = c("Design", "Build", "Test"), duration = c(4, 8, 3)),
#'   data.frame(source = c("Design", "Build"), target = c("Build", "Test")),
#'   duration_dists = list(Build = list(type = "pert", a = 6, b = 8, c = 14))
#' )
#' # At time 7, Design took 5 instead of 4 and Build has 7 to go.
#' now <- schedule_update(proj, status = 7, progress = data.frame(
#'   activity = c("Design", "Build"),
#'   actual_start = c(0, 5),
#'   actual_finish = c(5, NA),
#'   remaining = c(NA, 7)
#' ))
#' cpm(now)
#' set.seed(1)
#' sra(now, num_sims = 1000)
#' @export
schedule_update <- function(x, status, progress = NULL) {
  check_schedule(x)
  if (inherits(status, "Date")) status <- sched_date_to_time(status, x, "status")
  if (length(status) != 1) {
    stop("status must be a single time")
  }
  check_num_input(status, "status", bound = "nonneg")
  if (is.null(progress)) {
    progress <- data.frame(activity = character(0), actual_start = numeric(0))
  }
  if (!is.data.frame(progress) || !all(c("activity", "actual_start") %in% names(progress))) {
    stop("progress must be a data frame with 'activity' and 'actual_start' columns")
  }
  ids <- x$activities$id
  act <- as.character(progress$activity)
  unknown <- setdiff(act, ids)
  if (length(unknown) > 0) {
    stop(paste("progress activities must be activity ids. Unknown:",
               paste(unknown, collapse = ", ")))
  }
  if (anyDuplicated(act)) {
    stop("progress must have one row per activity")
  }
  col <- function(name) {
    if (name %in% names(progress)) progress[[name]] else rep(NA_real_, length(act))
  }
  start <- sched_time_column(col("actual_start"), x, "actual_start", "start")
  finish <- sched_time_column(col("actual_finish"), x, "actual_finish", "finish")
  left <- col("remaining")
  if (all(is.na(left))) left <- as.numeric(left)
  check_num_input(left, "remaining", allow_na = TRUE, bound = "nonneg")

  complain <- function(bad, msg) {
    if (any(bad)) stop(paste0(msg, ": ", paste(act[bad], collapse = ", ")))
  }
  tol <- sched_tol(status)
  complain(is.na(start), "Every activity in progress needs an actual_start. Missing for")
  complain(start < 0, "actual_start must not be before the project start")
  complain(start > status + tol, "actual_start must not be after the status time")
  done <- !is.na(finish)
  complain(done & finish > status + tol, "actual_finish must not be after the status time")
  complain(done & finish < start - tol, "actual_finish must not be before actual_start")
  complain(done & !is.na(left) & left > 0, "A completed activity cannot have work remaining")
  complain(!done & is.na(left), "An activity without an actual_finish needs its remaining duration")

  k <- match(act, ids)
  fill <- function(v) {
    out <- rep(NA_real_, length(ids))
    out[k] <- v
    out
  }
  x$progress <- list(
    status = as.numeric(status), actual_start = fill(start),
    actual_finish = fill(pmax(finish, start)), remaining = fill(ifelse(done, NA, left))
  )
  x$engine <- sched_engine(x)
  x
}
