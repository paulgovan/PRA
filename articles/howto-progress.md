# How to update a schedule with progress

This guide shows you how to record what has happened so far and get a
new forecast for the work that is left. You need PRA 0.8.0 or later
(`packageVersion("PRA")`).

## 1. Start from the original schedule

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

original <- project_schedule(
  activities, links,
  duration_dists = durations,
  start_date = "2027-03-01",
  time_unit = "days",
  workdays = c("Mon", "Tue", "Wed", "Thu", "Fri")
)
```

Keep this object. You will apply every update to it.

## 2. List the activities that have started

Make one row per started activity:

- **If it is finished**, give `actual_start` and `actual_finish`.
- **If it is in progress**, give `actual_start` and `remaining`, your
  best estimate of the time still needed. Ask for this directly rather
  than working it out from the percent complete.

Leave out anything that has not started.

``` r

progress <- data.frame(
  activity = c("Design", "Permits"),
  actual_start = c("2027-03-01", "2027-03-24"),
  actual_finish = c("2027-03-23", NA),
  remaining = c(NA, 18)
)
```

## 3. Apply the update

`status` is the last day the information covers:

``` r

current <- schedule_update(original, status = as.Date("2027-04-09"), progress = progress)
```

## 4. Get the new forecast

``` r

cpm(current)$activities[, c("id", "start_date", "finish_date", "total_float")]
#>            id start_date finish_date total_float
#> 1      Design 2027-03-01  2027-03-23          NA
#> 2     Permits 2027-03-24  2027-05-05           0
#> 3 Foundations 2027-05-06  2027-06-02           0
#> 4    Building 2027-06-03  2027-07-28           0
#> 5 Landscaping 2027-06-03  2027-06-23          25
```

``` r

set.seed(42)
forecast <- sra(current)
forecast
#> Schedule Risk Analysis 
#> Iterations: 10,000 
#> Deterministic finish: 108 days (28 Jul 2027) (P26) 
#> Mean finish: 115 days   SD: 10.01 
#> Finish percentiles:
#>   10%   50%   80%   90% 
#> 102.5 114.2 123.5 128.5 
#> Finish by date: P50 06 Aug 2027, P80 19 Aug 2027, P90 26 Aug 2027
#> Cost percentiles:
#>     10%     50%     80%     90% 
#> 300,000 300,000 300,000 300,000 
#> Most critical activities:
#>           id criticality cruciality
#>      Permits           1      0.760
#>  Foundations           1      0.273
#>     Building           1      0.546
```

## 5. Compare it with the original

``` r

set.seed(42)
baseline <- sra(original)
rbind(
  original = baseline$percentiles,
  current  = forecast$percentiles
)
#>                10%      50%      80%      90%
#> original  89.52693 102.5525 112.5269 118.2432
#> current  102.49013 114.2304 123.4810 128.5482
```

These are working days from the project start. In this example the P80
finish has slipped by about 11 days.

## At the next update

Build a complete new `progress` table and apply it to `original` again.
Each update replaces the last one, so include activities that finished
in earlier periods.

## If something looks wrong

- **An activity started before its predecessor finished.** Enter it as
  it happened. It continues from the status date, and its links no
  longer hold it back.
- **The remaining work has become more or less uncertain.** The update
  scales the original distribution to the remaining time. If that no
  longer fits, change the activity’s entry in `duration_dists`, rebuild
  the schedule and apply the update again.
- **A risk can no longer happen.** Risks stop affecting activities once
  they are complete. To retire one sooner, remove it from `risks` and
  rebuild the schedule.

## See also

- [How to report whether a project is
  late](https://paulgovan.github.io/PRA/articles/howto-late.md)
- [`schedule_update()`](https://paulgovan.github.io/PRA/reference/schedule_update.md)
  for the full rules
