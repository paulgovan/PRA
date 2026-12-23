# Working calendars: conversion between schedule time and dates.
#
# Schedules are computed in elapsed working time from zero. A calendar only
# decides which dates that time falls on, so it never changes durations, float
# or resource use. One time unit is one working day, or one working week.


# Internal: working days as ISO numbers (Monday = 1), from numbers or English day
# names.
parse_workdays <- function(workdays) {
  if (is.character(workdays)) {
    day <- match(tolower(substr(workdays, 1, 3)),
                 c("mon", "tue", "wed", "thu", "fri", "sat", "sun"))
  } else if (is.numeric(workdays)) {
    day <- workdays
  } else {
    stop("workdays must be day names, such as 'Mon', or numbers from 1 (Monday) to 7")
  }
  if (length(day) == 0 || anyNA(day) || !all(day %in% 1:7)) {
    stop("workdays must each be a day of the week, by name or from 1 (Monday) to 7")
  }
  sort(unique(as.integer(day)))
}


# Internal: working days per time unit, or NULL when the unit is not a day or a
# week and so has no fixed length.
sched_unit_days <- function(project) {
  switch(tolower(project$time_unit),
    day = , days = 1,
    week = , weeks = if (is.null(project$workdays)) 7 else length(project$workdays),
    NULL
  )
}


# Internal: can this schedule's times be written as dates?
sched_is_dated <- function(project) {
  !is.null(project$start_date) && !is.null(sched_unit_days(project))
}


# Internal: does the schedule skip non-working days?
sched_has_calendar <- function(project) {
  !is.null(project$workdays) || !is.null(project$holidays)
}


# Internal: which of `dates` are worked?
sched_is_workday <- function(dates, project) {
  days <- if (is.null(project$workdays)) 1:7 else project$workdays
  wday <- as.POSIXlt(dates)$wday
  wday[wday == 0] <- 7
  wday %in% days & !dates %in% project$holidays
}


# Internal: the first `n` working dates from the project start.
sched_first_workdays <- function(project, n) {
  per_week <- if (is.null(project$workdays)) 7 else length(project$workdays)
  span <- ceiling(n / per_week) * 7 + 7 + length(project$holidays)
  dates <- project$start_date + seq_len(span) - 1
  dates <- dates[sched_is_workday(dates, project)]
  dates[seq_len(n)]
}


# Internal: dates of elapsed times.
#
# Without a calendar, time t is t days after the start. With one, work that
# starts at t starts on the next working day (`edge = "start"`), and work that
# finishes at t finishes on the last day it occupies (`edge = "finish"`): five
# days from a Monday run Monday to Friday. Fractions of a day round towards the
# later date for a finish and the earlier for a start, so a finish date passed
# back as a target never misses the time.
sched_time_to_date <- function(t, project, edge = c("finish", "start")) {
  edge <- match.arg(edge)
  out <- rep(as.Date(NA), length(t))
  ok <- !is.na(t)
  if (!any(ok)) return(out)
  days <- t[ok] * sched_unit_days(project)
  tol <- sched_tol(max(abs(days)))
  if (!sched_has_calendar(project)) {
    k <- if (edge == "finish") ceiling(days - tol) else floor(days + tol)
    out[ok] <- project$start_date + k
    return(out)
  }
  k <- if (edge == "finish") pmax(ceiling(days - tol), 1) else floor(days + tol) + 1
  worked <- sched_first_workdays(project, max(k, 1))
  # Times before the start only arise from axis padding.
  out[ok] <- worked[pmax(k, 1)] + pmin(k - 1, 0)
  out
}


# Internal: dates as elapsed times, the inverse of sched_time_to_date(). A finish
# date includes that day's work; a start date does not. `label` names the
# argument in messages.
sched_date_to_time <- function(date, project, label, edge = c("finish", "start"),
                               single = TRUE) {
  edge <- match.arg(edge)
  if (single && (length(date) != 1 || is.na(date))) {
    stop(paste(label, "must be one non-missing Date when given as a Date"))
  }
  if (!sched_is_dated(project)) {
    stop(paste(
      label, "can only be a Date when the schedule has a start_date and a",
      "time_unit of days or weeks; give it as a number of time units instead"
    ))
  }
  days <- as.numeric(date - project$start_date)
  if (sched_has_calendar(project) && any(!is.na(date))) {
    last <- max(date, project$start_date, na.rm = TRUE)
    dates <- seq(project$start_date, last, by = "day")
    worked <- as.numeric(dates[sched_is_workday(dates, project)])
    d <- as.numeric(date)
    days <- findInterval(d, worked, left.open = edge == "start")
    days[is.na(d)] <- NA
  }
  days / sched_unit_days(project)
}


# Internal: the finish date of an elapsed time as text, or "" for an undated
# schedule.
sched_date_label <- function(t, project) {
  if (!sched_is_dated(project)) return(rep("", length(t)))
  out <- format(sched_time_to_date(t, project), "%d %b %Y")
  out[is.na(t)] <- ""
  out
}


# Internal: the finish date of an elapsed time as "(05 Apr 2028)", or NULL for an
# undated schedule, for use in print methods.
sched_date_note <- function(t, project) {
  if (sched_is_dated(project)) paste0("(", sched_date_label(t, project), ")")
}


# Internal: a column of times given as numbers, Dates, or text holding either.
# Returns numeric times, NA where not given.
sched_time_column <- function(v, project, label, edge) {
  if (all(is.na(v))) return(rep(NA_real_, length(v)))
  if (is.factor(v)) v <- as.character(v)
  if (inherits(v, "Date")) {
    return(sched_date_to_time(v, project, label, edge, single = FALSE))
  }
  if (is.character(v)) {
    out <- suppressWarnings(as.numeric(v))
    is_date <- !is.na(v) & is.na(out)
    if (any(is_date)) {
      d <- as.Date(v[is_date], format = "%Y-%m-%d")
      if (anyNA(d)) {
        stop(paste0(label, " must hold numbers or dates like 2027-03-01, not '",
                    v[is_date][is.na(d)][1], "'"))
      }
      out[is_date] <- sched_date_to_time(d, project, label, edge, single = FALSE)
    }
    v <- out
  }
  check_num_input(v, label, allow_na = TRUE)
  as.numeric(v)
}
