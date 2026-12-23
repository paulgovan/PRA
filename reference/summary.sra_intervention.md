# Summarize a comparison of risk responses.

Summarize a comparison of risk responses.

## Usage

``` r
# S3 method for class 'sra_intervention'
summary(object, ...)
```

## Arguments

- object:

  An object of class `"sra_intervention"`.

- ...:

  Additional arguments (not used).

## Value

An object of class `"summary.sra_intervention"`: a list with the
`scenarios` and `effects` tables, the probability that each response
finishes earlier (`prob_earlier`) and costs less (`prob_cheaper`) than
the baseline in the same iteration, and the settings.

## Examples

``` r
proj <- project_schedule(data.frame(id = "A", duration = 5),
  risks = list(list(id = "Rework", prob = 0.3, activities = "A",
                    impact = list(type = "uniform", min = 1, max = 3)))
)
summary(sra_intervene(proj, do = list(Rework = 0), num_sims = 500))
#> Risk Response Comparison Summary 
#> ------------------------------
#> Iterations: 500 
#> Deterministic finish: 5 periods 
#> 
#> Scenarios
#>        scenario mean_finish p50_finish p80_finish prob_deterministic mean_cost
#>        baseline      5.5288          5     6.5068              0.732         0
#>  do(Rework = 0)           5          5          5                  1         0
#>  p50_cost p80_cost
#>         0        0
#>         0        0
#> 
#> Change from baseline (negative is better)
#>        response mean_finish_change mean_finish_se p80_finish_change
#>  do(Rework = 0)             -0.529         0.0415             -1.51
#>  mean_cost_change mean_cost_se p80_cost_change response_cost
#>                 0            0               0             0
#> 
#> Chance of beating the baseline in the same iteration
#>        response prob_earlier prob_cheaper
#>  do(Rework = 0)        0.268            0
```
