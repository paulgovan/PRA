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
#> Total Mean: 20.02452 
#> Total Variance: 6.07384 
#> Total Standard Deviation: 2.464516 
#> Coefficient of Variation: 0.1231 
#> Range: 11.77949 to 26.97537 
#> 
#> Percentiles:
#>       5%      10%      25%      50%      75%      90%      95% 
#> 15.91569 17.02052 18.31667 19.97348 21.72109 23.23742 24.07869 
```
