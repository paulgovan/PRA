# Print an earned schedule summary.

Print an earned schedule summary.

## Usage

``` r
# S3 method for class 'summary.earned_schedule'
print(x, ...)
```

## Arguments

- x:

  An object of class `"summary.earned_schedule"`.

- ...:

  Additional arguments (not used).

## Value

Invisibly returns `x`.

## Examples

``` r
print(summary(earned_schedule(c(0.2, 0.5, 0.8, 1), 0.4, 2)))
#> Earned Schedule Summary
#> -----------------------
#> Complete: 40.0% (planned 50.0%)
#> Earned schedule: 1.67 periods of work, after 2 elapsed (4 planned in all) 
#> SV(t): -0.33 periods (late)   SPI(t): 0.83 
#> Forecast duration at this pace: 4.8 
#> Pace needed to finish on time (TSPI): 1.17 
#> Forecast overrun: +20.0% of the planned duration
```
