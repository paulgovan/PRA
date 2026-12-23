# Cost Baseline of a Schedule.

Time-phases the cost of a planned schedule: each activity's budget
(resource cost plus fixed cost) is spread evenly between its planned
start and finish. The cumulative total is the planned value curve used
in earned value management.

## Usage

``` r
cost_baseline(x, by = 1)
```

## Arguments

- x:

  A [`cpm()`](https://paulgovan.github.io/PRA/reference/cpm.md) result,
  resource-leveled or not, or a `"pra_schedule"` object, for which
  `cpm(x)` is used.

- by:

  Length of each period, in the schedule's time unit. Default 1.

## Value

A data frame with one row per period end: `time`, cumulative planned
value `pv`, the value planned in that `period`, and `fraction`, the
cumulative proportion of the budget, which can be passed to
[`pv()`](https://paulgovan.github.io/PRA/reference/pv.md) and
[`earned_schedule()`](https://paulgovan.github.io/PRA/reference/earned_schedule.md)
as `schedule`.

## See also

[`earned_value()`](https://paulgovan.github.io/PRA/reference/earned_value.md),
which measures progress against this baseline.

## Examples

``` r
proj <- project_schedule(
  data.frame(id = c("A", "B"), duration = c(4, 6), fixed_cost = c(1000, 3000)),
  data.frame(source = "A", target = "B")
)
base <- cost_baseline(proj)
base
#>    time   pv period fraction
#> 1     1  250    250   0.0625
#> 2     2  500    250   0.1250
#> 3     3  750    250   0.1875
#> 4     4 1000    250   0.2500
#> 5     5 1500    500   0.3750
#> 6     6 2000    500   0.5000
#> 7     7 2500    500   0.6250
#> 8     8 3000    500   0.7500
#> 9     9 3500    500   0.8750
#> 10   10 4000    500   1.0000
pv(bac = 4000, schedule = base$fraction, time_period = 7)
#> [1] 2500
```
