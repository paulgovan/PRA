# Print earned value results.

Print earned value results.

## Usage

``` r
# S3 method for class 'earned_value'
print(x, ...)
```

## Arguments

- x:

  An object of class `"earned_value"`.

- ...:

  Additional arguments (not used).

## Value

Invisibly returns `x`.

## Examples

``` r
proj <- project_schedule(data.frame(id = "A", duration = 10, fixed_cost = 500))
print(earned_value(proj, at = 5, percent_complete = c(A = 0.4), actual_cost = 250))
#> Earned Value Management
#> Budget at completion: 500 
#> Planned value: 250   Earned value: 200   Actual cost: 250 
#> 
#> Cost
#> CV: -50 (over budget)   CPI: 0.8 
#> Estimate at completion: 625   TCPI: 1.2 
#> 
#> Schedule
#> Earned schedule: 4 periods of work, after 5 elapsed (10 planned in all) 
#> SV(t): -1 periods (late)   SPI(t): 0.8 
#> Forecast duration at this pace: 12.5 
#> Pace needed to finish on time (TSPI): 1.2 
```
