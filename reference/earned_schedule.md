# Earned Schedule.

Measures schedule performance in time instead of money. Earned schedule
is the time at which the value earned so far was planned to be earned;
comparing it with the time actually elapsed says how early or late the
project is.

## Usage

``` r
earned_schedule(schedule, actual_per_complete, time_period)
```

## Arguments

- schedule:

  Cumulative planned completion at the end of each period, as
  proportions of the total, as in
  [`pv()`](https://paulgovan.github.io/PRA/reference/pv.md). Must be
  non-decreasing and end at 1.

- actual_per_complete:

  Actual proportion of the work complete, as in
  [`ev()`](https://paulgovan.github.io/PRA/reference/ev.md).

- time_period:

  Number of periods elapsed. May be fractional, and may exceed the
  planned duration.

## Value

An S3 object of class `"earned_schedule"`, a list with `es`, `at`,
`planned_duration`, `sv_t`, `spi_t`, `eac_t`, `tspi`, and the inputs
`schedule` and `percent_complete`. Objects of this class have
[`print.earned_schedule()`](https://paulgovan.github.io/PRA/reference/print.earned_schedule.md),
[`summary.earned_schedule()`](https://paulgovan.github.io/PRA/reference/summary.earned_schedule.md)
and
[`plot.earned_schedule()`](https://paulgovan.github.io/PRA/reference/plot.earned_schedule.md)
methods.

## Details

[`sv()`](https://paulgovan.github.io/PRA/reference/sv.md) and
[`spi()`](https://paulgovan.github.io/PRA/reference/spi.md) compare
earned with planned value in cost units, and always drift back to 0 and
1 as a project ends, however late, because all the planned value is
eventually earned. The earned schedule versions keep working to the end
(Lipke, 2003). With actual time \\AT\\ and planned duration \\PD\\:

- earned schedule \\ES = C + (EV - PV_C) / (PV\_{C+1} - PV_C)\\, where
  \\C\\ is the last period whose planned value has been earned;

- schedule variance \\SV(t) = ES - AT\\, negative when late;

- schedule performance index \\SPI(t) = ES / AT\\;

- forecast duration \\EAC(t) = PD / SPI(t)\\, which assumes the pace so
  far continues;

- to-complete index \\TSPI = (PD - ES) / (PD - AT)\\, the pace needed to
  still finish on time.

`eac_t` is `NA` when nothing has been earned, and `tspi` is `NA` once
the planned duration has passed with work left. A finished project has
`eac_t` equal to the actual time.

## References

Lipke, Walter. Schedule is different. The Measurable News (Summer 2003):
31-34.

Vanhoucke, Mario. Measuring time: Improving project performance using
earned value management. Springer, 2009.

## See also

[`earned_value()`](https://paulgovan.github.io/PRA/reference/earned_value.md)
for the same measures against a
[`cpm()`](https://paulgovan.github.io/PRA/reference/cpm.md) baseline.

## Examples

``` r
# Ten periods planned; after 6, only 45% is complete.
schedule <- c(0.05, 0.12, 0.22, 0.35, 0.50, 0.65, 0.78, 0.88, 0.95, 1)
res <- earned_schedule(schedule, actual_per_complete = 0.45, time_period = 6)
res
#> Earned Schedule
#> Earned schedule: 4.67 periods of work, after 6 elapsed (10 planned in all) 
#> SV(t): -1.33 periods (late)   SPI(t): 0.78 
#> Forecast duration at this pace: 12.86 
#> Pace needed to finish on time (TSPI): 1.33 
res$eac_t
#> [1] 12.85714
```
