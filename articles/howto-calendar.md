# How to add a working calendar and deadlines

This guide shows you how to get real dates from a schedule: skipping
weekends and holidays, holding an activity until a fixed date, and
finding the chance of meeting a deadline. You need PRA 0.8.0 or later
(`packageVersion("PRA")`).

## 1. Describe the schedule in working days

``` r

library(PRA)

activities <- data.frame(
  id = c("Design", "Permits", "Foundations", "Building", "Landscaping"),
  duration = c(15, 20, 20, 40, 15),
  fixed_cost = c(30000, 5000, 60000, 180000, 25000)
)
links <- data.frame(
  source = c("Design", "Permits", "Foundations", "Foundations"),
  target = c("Permits", "Foundations", "Building", "Landscaping")
)
durations <- list(
  Design      = list(type = "pert", a = 10, b = 15, c = 25),
  Permits     = list(type = "pert", a = 10, b = 20, c = 60),
  Foundations = list(type = "pert", a = 15, b = 20, c = 30),
  Building    = list(type = "pert", a = 30, b = 40, c = 60),
  Landscaping = list(type = "pert", a = 10, b = 15, c = 25)
)
```

Durations must be in **working** time. If your estimates are in calendar
days, convert them first: 14 calendar days are 10 working days in a
five-day week.

## 2. Add the dates that constrain it

Add either of these columns to `activities`, with `NA` where there is no
constraint:

- `start_no_earlier`, if an activity must wait for a date, such as a
  delivery
- `deadline`, if an activity should be finished by a date

``` r

activities$start_no_earlier <- c(NA, NA, "2027-06-01", NA, NA)
activities$deadline <- c(NA, NA, NA, "2027-08-31", NA)
```

## 3. Add the calendar

Give a start date, the days you work, and any holidays:

``` r

schedule <- project_schedule(
  activities, links,
  duration_dists = durations,
  start_date = "2027-03-01",
  time_unit = "days",
  workdays = c("Mon", "Tue", "Wed", "Thu", "Fri"),
  holidays = c("2027-03-26", "2027-05-31", "2027-07-05", "2027-09-06")
)
```

If your durations are in weeks, use `time_unit = "weeks"`. One week is
then as many working days as you list in `workdays`.

## 4. Read the planned dates

``` r

plan <- cpm(schedule)
plan$activities[, c("id", "start_date", "finish_date", "deadline_margin")]
#>            id start_date finish_date deadline_margin
#> 1      Design 2027-03-01  2027-03-19              NA
#> 2     Permits 2027-03-22  2027-04-19              NA
#> 3 Foundations 2027-06-01  2027-06-28              NA
#> 4    Building 2027-06-29  2027-08-24               5
#> 5 Landscaping 2027-06-29  2027-07-20              NA
```

`deadline_margin` is in working days. A negative margin means the plan
already misses the deadline, so fix the plan before going further.

## 5. Find the chance of meeting each deadline

``` r

set.seed(42)
result <- sra(schedule)
result$activity_stats[, c("id", "prob_deadline")]
#>            id prob_deadline
#> 1      Design            NA
#> 2     Permits            NA
#> 3 Foundations            NA
#> 4    Building        0.6552
#> 5 Landscaping            NA
```

`print(result)` also gives the P50, P80 and P90 finishes as dates.

To test another finish date for the whole project, count the simulated
finishes that meet it:

``` r

joint_confidence(result, finish = as.Date("2027-09-10"))$prob_finish
#> [1] 0.9236
```

## If crews keep different calendars

One calendar applies to the whole project. If one crew works fewer days
than the rest, lengthen its activities to match. A crew that works four
days in a five-day week needs 5/4 of the duration.

## See also

- [How to update a schedule with
  progress](https://paulgovan.github.io/PRA/articles/howto-progress.md),
  once work has started
- [`project_schedule()`](https://paulgovan.github.io/PRA/reference/project_schedule.md)
  for the exact rules on dates
