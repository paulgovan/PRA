# Earned Value Management Against a Schedule Baseline.

Reports cost and schedule performance of a project in progress against
its [`cpm()`](https://paulgovan.github.io/PRA/reference/cpm.md) plan.
Planned value comes from the plan's own dates and costs, so the only
inputs are how complete each activity is and what has been spent.

## Usage

``` r
earned_value(x, at, percent_complete, actual_cost)
```

## Arguments

- x:

  A [`cpm()`](https://paulgovan.github.io/PRA/reference/cpm.md) result,
  resource-leveled or not, or a `"pra_schedule"` object, for which
  `cpm(x)` is used.

- at:

  Status time in the schedule's time unit from its start, or a `Date`
  when the schedule has a `start_date` and a `time_unit` of days or
  weeks.

- percent_complete:

  Named numeric vector of proportions complete (0 to 1), named by
  activity id. Activities left out have not started.

- actual_cost:

  Cost to date: one total, or a vector named by activity id, which adds
  each activity's cost variance to the `activities` table.

## Value

An S3 object of class `"earned_value"`, a list with:

- bac, pv, ev, ac:

  Budget at completion, and planned value, earned value and actual cost
  to date.

- sv, cv, spi, cpi:

  Variances and indices in cost units; an index is `NA` when its
  denominator is 0.

- eac, etc, vac, tcpi:

  Estimate at and to complete, variance at completion, and the cost
  performance needed to finish on budget. `NA` when undefined.

- schedule:

  The
  [`earned_schedule()`](https://paulgovan.github.io/PRA/reference/earned_schedule.md)
  measures: `es`, `at`, `planned_duration`, `sv_t`, `spi_t`, `eac_t` and
  `tspi`.

- activities:

  Data frame of each activity's budget, planned and actual percent
  complete, `pv`, `ev`, `sv`, and with costs by activity `ac` and `cv`.

- curve:

  The planned value curve as a data frame of `time` and `value`.

- project:

  The schedule.

Objects of this class have
[`print.earned_value()`](https://paulgovan.github.io/PRA/reference/print.earned_value.md),
[`summary.earned_value()`](https://paulgovan.github.io/PRA/reference/summary.earned_value.md)
and
[`plot.earned_value()`](https://paulgovan.github.io/PRA/reference/plot.earned_value.md)
methods.

## Details

Planned value spreads each activity's budget evenly over its planned
dates. Earned value is each activity's budget times its percent
complete. Schedule performance is reported both in cost units and in
time; see
[`earned_schedule()`](https://paulgovan.github.io/PRA/reference/earned_schedule.md)
for why the time version is the more reliable of the two late in a
project. `eac` assumes cost performance to date continues (`bac / cpi`),
the `"typical"` method of
[`eac()`](https://paulgovan.github.io/PRA/reference/eac.md).

Performance is measured against the original plan. If `x` has progress
from
[`schedule_update()`](https://paulgovan.github.io/PRA/reference/schedule_update.md),
it is set aside and the plan before it is used.

## References

Lipke, Walter. Schedule is different. The Measurable News (Summer 2003):
31-34.

Damnjanovic, Ivan, and Kenneth Reinschmidt. Data analytics for
engineering and construction project risk management. Cham, Switzerland:
Springer, 2020.

## See also

[`cost_baseline()`](https://paulgovan.github.io/PRA/reference/cost_baseline.md)
for the plan it is measured against;
[`earned_schedule()`](https://paulgovan.github.io/PRA/reference/earned_schedule.md)
when only period totals are available;
[`schedule_update()`](https://paulgovan.github.io/PRA/reference/schedule_update.md)
to forecast the remaining work; the guide [How to report whether a
project is
late](https://paulgovan.github.io/PRA/articles/howto-late.html).

## Examples

``` r
proj <- project_schedule(
  data.frame(id = c("Design", "Build", "Test"), duration = c(4, 8, 3),
             fixed_cost = c(20000, 80000, 15000)),
  data.frame(source = c("Design", "Build"), target = c("Build", "Test")),
  time_unit = "weeks", start_date = "2027-01-04"
)
status <- earned_value(cpm(proj), at = 8,
  percent_complete = c(Design = 1, Build = 0.3), actual_cost = 52000
)
status
#> Earned Value Management
#> Budget at completion: 115,000 
#> Planned value: 60,000   Earned value: 44,000   Actual cost: 52,000 
#> 
#> Cost
#> CV: -8,000 (over budget)   CPI: 0.85 
#> Estimate at completion: 135,909   TCPI: 1.13 
#> 
#> Schedule
#> Earned schedule: 6.4 weeks of work, after 8 elapsed (15 planned in all) 
#> SV(t): -1.6 weeks (late)   SPI(t): 0.8 
#> Forecast duration at this pace: 18.75 (16 May 2027) 
#> Pace needed to finish on time (TSPI): 1.23 
status$schedule$eac_t
#> [1] 18.75
plot(status)
```
