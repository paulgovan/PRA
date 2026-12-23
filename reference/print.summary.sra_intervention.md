# Print a summary of a risk response comparison.

Print a summary of a risk response comparison.

## Usage

``` r
# S3 method for class 'summary.sra_intervention'
print(x, ...)
```

## Arguments

- x:

  An object of class `"summary.sra_intervention"`.

- ...:

  Additional arguments (not used).

## Value

Invisibly returns `x`.

## Examples

``` r
proj <- project_schedule(data.frame(id = "A", duration = 5),
  risks = list(list(id = "Rework", prob = 0.3, activities = "A",
                    impact = list(type = "uniform", min = 1, max = 3)))
)
print(summary(sra_intervene(proj, do = list(Rework = 0), num_sims = 500)))
#> Risk Response Comparison Summary 
#> ------------------------------
#> Iterations: 500 
#> Deterministic finish: 5 periods 
#> 
#> Scenarios
#>        scenario mean_finish p50_finish p80_finish prob_deterministic mean_cost
#>        baseline       5.655          5     6.7038               0.67         0
#>  do(Rework = 0)           5          5          5                  1         0
#>  p50_cost p80_cost
#>         0        0
#>         0        0
#> 
#> Change from baseline (negative is better)
#>        response mean_finish_change mean_finish_se p80_finish_change
#>  do(Rework = 0)             -0.655         0.0444              -1.7
#>  mean_cost_change mean_cost_se p80_cost_change response_cost
#>                 0            0               0             0
#> 
#> Chance of beating the baseline in the same iteration
#>        response prob_earlier prob_cheaper
#>  do(Rework = 0)         0.33            0
```
