# Print a Monte Carlo Simulation summary.

Print a Monte Carlo Simulation summary.

## Usage

``` r
# S3 method for class 'summary.mcs'
print(x, ...)
```

## Arguments

- x:

  An object of class `"summary.mcs"` returned by
  [`summary.mcs()`](https://paulgovan.github.io/PRA/reference/summary.mcs.md).

- ...:

  Additional arguments (not used).

## Value

Invisibly returns `x`.

## Examples

``` r
task_dists <- list(
  list(type = "normal", mean = 10, sd = 2),
  list(type = "uniform", min = 8, max = 12)
)
print(summary(mcs(1000, task_dists)))
#> Monte Carlo Simulation Summary
#> ------------------------------
#> Simulations: 1,000 
#> Total Mean: 19.97824 
#> Total Variance: 5.354732 
#> Total Standard Deviation: 2.314029 
#> Coefficient of Variation: 0.1158 
#> Range: 12.31682 to 26.69838 
#> 
#> Percentiles:
#>       5%      10%      25%      50%      75%      90%      95% 
#> 16.20085 17.00473 18.41133 19.92312 21.57727 22.97781 23.81495 
```
