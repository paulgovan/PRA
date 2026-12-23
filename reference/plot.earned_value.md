# Plot earned value results.

Draws the planned value curve with earned value and actual cost at the
status time, and the schedule variance as the horizontal distance back
to the plan.

## Usage

``` r
# S3 method for class 'earned_value'
plot(x, main = "Earned Value", xlab = NULL, ylab = "Cumulative cost", ...)
```

## Arguments

- x:

  An object of class `"earned_value"`.

- main, xlab, ylab:

  Optional plot labels.

- ...:

  Additional arguments passed to
  [`graphics::plot()`](https://rdrr.io/r/graphics/plot.default.html).

## Value

Invisibly returns `x`.

## See also

[`earned_value()`](https://paulgovan.github.io/PRA/reference/earned_value.md).

## Examples

``` r
proj <- project_schedule(data.frame(id = "A", duration = 10, fixed_cost = 500))
plot(earned_value(proj, at = 5, percent_complete = c(A = 0.4), actual_cost = 250))
```
