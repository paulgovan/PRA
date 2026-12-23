# Plot earned schedule results.

Draws the planned S-curve, the percent complete at the status time, and
the horizontal distance back to the plan, which is the schedule variance
in time.

## Usage

``` r
# S3 method for class 'earned_schedule'
plot(
  x,
  main = "Earned Schedule",
  xlab = "Period",
  ylab = "Proportion complete",
  ...
)
```

## Arguments

- x:

  An object of class `"earned_schedule"`.

- main, xlab, ylab:

  Optional plot labels.

- ...:

  Additional arguments passed to
  [`graphics::plot()`](https://rdrr.io/r/graphics/plot.default.html).

## Value

Invisibly returns `x`.

## See also

[`earned_schedule()`](https://paulgovan.github.io/PRA/reference/earned_schedule.md).

## Examples

``` r
plot(earned_schedule(c(0.2, 0.5, 0.8, 1), 0.4, 2))
```
