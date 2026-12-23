# How to report whether a project is late

This guide shows you how to turn a status report into three answers: how
late the project is, when it will finish at this pace, and which
activities are behind. You need PRA 0.8.0 or later
(`packageVersion("PRA")`).

**If you have a schedule of activities**, follow steps 1 to 3. **If you
only have totals for each period**, go to [Without an activity
schedule](#without-an-activity-schedule).

## 1. Start from the original schedule

Use the plan you were measured against, not an updated one. It needs
costs, because progress is weighted by budget:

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

``` r

plan <- project_schedule(
  activities, links,
  duration_dists = durations,
  start_date = "2027-03-01",
  time_unit = "days",
  workdays = c("Mon", "Tue", "Wed", "Thu", "Fri")
)
```

## 2. Enter the status

Give the status date, the share of each started activity that is
complete, and what has been spent in total:

``` r

status <- earned_value(
  plan,
  at = as.Date("2027-04-09"),
  percent_complete = c(Design = 1, Permits = 0.4),
  actual_cost = 39000
)
summary(status)
#> Earned Value Management
#> Budget at completion: 300,000 
#> Planned value: 33,750   Earned value: 32,000   Actual cost: 39,000 
#> 
#> Cost
#> CV: -7,000 (over budget)   CPI: 0.82 
#> Estimate at completion: 365,625   TCPI: 1.03 
#> 
#> Schedule
#> Earned schedule: 23 days of work, after 30 elapsed (95 planned in all) 
#> SV(t): -7 days (late)   SPI(t): 0.77 
#> Forecast duration at this pace: 123.91 (19 Aug 2027) 
#> Pace needed to finish on time (TSPI): 1.11 
#> 
#> Activities behind plan
#>       id budget planned_complete percent_complete    pv    ev     sv
#>  Permits  5,000              75%              40% 3,750 2,000 -1,750
```

## 3. Report the answers

- **How late?** Use `SV(t)`. It is in working days here, and negative
  means late.
- **When will it finish?** Use the forecast duration and date. They
  assume the rest of the project goes at the same pace.
- **What is behind?** Use the last table, which lists the activities
  that have done less than planned.

To take the values into a report:

``` r

status$schedule$sv_t
#> [1] -7
status$schedule$eac_t
#> [1] 123.913
```

``` r

plot(status)
```

![Planned value over time, with earned value and actual cost marked at
the status date.](howto-late_files/figure-html/unnamed-chunk-6-1.png)

Report `SV(t)` rather than SPI late in a project. SPI returns to 1 when
the work is finished, however late that is.

**If early progress is a poor guide to what is left**, for example
because the delay came from a single activity, forecast the remaining
work instead. See [How to update a schedule with
progress](https://paulgovan.github.io/PRA/articles/howto-progress.md).

## Without an activity schedule

Give the planned share of the work complete at the end of each period,
the share actually complete, and the current period:

``` r

earned_schedule(
  schedule = c(0.10, 0.25, 0.50, 0.75, 1.00),
  actual_per_complete = 0.40,
  time_period = 3
)
#> Earned Schedule
#> Earned schedule: 2.6 periods of work, after 3 elapsed (5 planned in all) 
#> SV(t): -0.4 periods (late)   SPI(t): 0.87 
#> Forecast duration at this pace: 5.77 
#> Pace needed to finish on time (TSPI): 1.2
```

The answers are in periods instead of days.

## See also

- [`earned_value()`](https://paulgovan.github.io/PRA/reference/earned_value.md)
  and
  [`earned_schedule()`](https://paulgovan.github.io/PRA/reference/earned_schedule.md)
  for definitions of every measure
- [Earned value
  management](https://paulgovan.github.io/PRA/book/ch-evm.html), for how
  the measures work
