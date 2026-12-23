# Print a comparison of risk responses.

Print a comparison of risk responses.

## Usage

``` r
# S3 method for class 'sra_intervention'
print(x, ...)
```

## Arguments

- x:

  An object of class `"sra_intervention"`.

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
print(sra_intervene(proj, do = list(Rework = 0), num_sims = 500))
#> Risk Response Comparison 
#> Iterations: 500 
#> Baseline P80 finish: 6.765 periods 
#> 
#> Change from baseline (negative is better)
#>        response mean_finish p80_finish
#>  do(Rework = 0)       -0.62      -1.77
```
