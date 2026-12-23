# Summarize earned value results.

Summarize earned value results.

## Usage

``` r
# S3 method for class 'earned_value'
summary(object, ...)
```

## Arguments

- object:

  An object of class `"earned_value"`.

- ...:

  Additional arguments (not used).

## Value

An object of class `"summary.earned_value"`: the input object plus
`behind`, the activities whose earned value is below plan, most behind
first.

## Examples

``` r
proj <- project_schedule(data.frame(id = "A", duration = 10, fixed_cost = 500))
summary(earned_value(proj, at = 5, percent_complete = c(A = 0.4), actual_cost = 250))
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
#> 
#> Activities behind plan
#>  id budget planned_complete percent_complete  pv  ev  sv
#>   A    500              50%              40% 250 200 -50
```
