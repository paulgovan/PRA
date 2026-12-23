# Update a Schedule with Progress.

Records what has actually happened by a status date, so that
[`cpm()`](https://paulgovan.github.io/PRA/reference/cpm.md) and
[`sra()`](https://paulgovan.github.io/PRA/reference/sra.md) reschedule
only the work that is left. Completed activities keep their actual
dates, activities in progress continue from the status date, and nothing
that has not started can start before it.

## Usage

``` r
schedule_update(x, status, progress = NULL)
```

## Arguments

- x:

  A `"pra_schedule"` object from
  [`project_schedule()`](https://paulgovan.github.io/PRA/reference/project_schedule.md).

- status:

  The status time: a number of time units from the project start, or a
  `Date` when the schedule has a `start_date` and a `time_unit` of days
  or weeks. With a working calendar, that day's work is included.

- progress:

  A data frame with one row per activity that has started and columns
  `activity` and `actual_start`; `actual_finish` for completed
  activities, and `remaining` for those in progress (`NA` otherwise).
  Actual times are numbers or dates, like `status`. `NULL` when nothing
  has started.

## Value

The schedule, still of class `"pra_schedule"`, with its progress.

## Details

**Activities in progress.** `remaining` is the expected duration still
to go. In [`sra()`](https://paulgovan.github.io/PRA/reference/sra.md)
its uncertainty is the activity's own, scaled down: an activity planned
at 10 with 4 remaining gets 40% of each sampled duration. Risk events
can still delay it by their full impact.

**Completed activities.** They are certain, never critical, and have no
float. A risk event no longer affects them; once every activity it names
is complete, it adds neither time nor cost.

**Out-of-sequence work.** An activity that has started continues from
the status date even if a predecessor is unfinished (progress override).

**Cost.** [`cpm()`](https://paulgovan.github.io/PRA/reference/cpm.md)
and [`sra()`](https://paulgovan.github.io/PRA/reference/sra.md) price
work done at planned rates for its actual duration, not at its recorded
cost. Use
[`earned_value()`](https://paulgovan.github.io/PRA/reference/earned_value.md)
to compare actual cost with plan; it always measures against the
schedule as it was before any update.

Each call replaces any earlier progress, so give the full status every
time.

## See also

[`project_schedule()`](https://paulgovan.github.io/PRA/reference/project_schedule.md)
to build the schedule;
[`earned_value()`](https://paulgovan.github.io/PRA/reference/earned_value.md)
to measure performance against the plan; the guide [How to update a
schedule with
progress](https://paulgovan.github.io/PRA/articles/howto-progress.html).

## Examples

``` r
proj <- project_schedule(
  data.frame(id = c("Design", "Build", "Test"), duration = c(4, 8, 3)),
  data.frame(source = c("Design", "Build"), target = c("Build", "Test")),
  duration_dists = list(Build = list(type = "pert", a = 6, b = 8, c = 14))
)
# At time 7, Design took 5 instead of 4 and Build has 7 to go.
now <- schedule_update(proj, status = 7, progress = data.frame(
  activity = c("Design", "Build"),
  actual_start = c(0, 5),
  actual_finish = c(5, NA),
  remaining = c(NA, 7)
))
cpm(now)
#> Critical Path Method 
#> Project finish: 17 periods 
#> Critical path: Build -> Test 
#> 
#>      id duration ES EF LS LF total_float free_float critical
#>  Design        5  0  5 NA NA          NA         NA    FALSE
#>   Build        9  5 14  5 14           0          0     TRUE
#>    Test        3 14 17 14 17           0          0     TRUE
set.seed(1)
sra(now, num_sims = 1000)
#> Schedule Risk Analysis 
#> Iterations: 1,000 
#> Deterministic finish: 17 periods (P36) 
#> Mean finish: 17.59 periods   SD: 1.258 
#> Finish percentiles:
#>   10%   50%   80%   90% 
#> 16.06 17.39 18.66 19.42 
#> Most critical activities:
#>     id criticality cruciality
#>  Build           1          1
#>   Test           1         NA
```
