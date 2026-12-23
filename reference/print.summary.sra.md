# Print a schedule risk analysis summary.

Print a schedule risk analysis summary.

## Usage

``` r
# S3 method for class 'summary.sra'
print(x, ...)
```

## Arguments

- x:

  An object of class `"summary.sra"`.

- ...:

  Additional arguments (not used).

## Value

Invisibly returns `x`.

## Examples

``` r
proj <- project_schedule(
  data.frame(id = c("A", "B"), duration = c(2, 3)),
  data.frame(source = "A", target = "B"),
  duration_dists = list(B = list(type = "triangular", a = 2, b = 3, c = 6))
)
print(summary(sra(proj, num_sims = 500)))
#> Schedule Risk Analysis Summary 
#> ------------------------------
#> Iterations: 500 
#> 
#> Finish (periods)
#>   Deterministic: 5  (probability of meeting it: 23.4%) 
#>   Mean: 5.686   SD: 0.8271   CV: 0.1455 
#>    5%   10%   25%   50%   75%   80%   90%   95% 
#> 4.501 4.701 5.025 5.601 6.325 6.460 6.819 7.121 
#> 
#> Activities (by cruciality)
#>  id mean_duration mean_finish finish_p90 criticality sensitivity cruciality ssi
#>   B         3.686       5.686      6.819           1           1          1   1
#>   A         2.000       2.000      2.000           1          NA         NA  NA
```
