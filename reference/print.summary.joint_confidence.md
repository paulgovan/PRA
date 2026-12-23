# Print a joint cost and schedule confidence summary.

Print a joint cost and schedule confidence summary.

## Usage

``` r
# S3 method for class 'summary.joint_confidence'
print(x, ...)
```

## Arguments

- x:

  An object of class `"summary.joint_confidence"`.

- ...:

  Additional arguments (not used).

## Value

Invisibly returns `x`.

## Examples

``` r
proj <- project_schedule(
  data.frame(id = "A"),
  duration_dists = list(A = list(type = "triangular", a = 2, b = 3, c = 6)),
  resources = data.frame(id = "crew", rate = 100),
  assignments = data.frame(activity = "A", resource = "crew", units = 1)
)
print(summary(joint_confidence(sra(proj, num_sims = 500))))
#> Joint Cost and Schedule Confidence Summary 
#> ------------------------------
#> Iterations: 500 
#> 
#> Finish within 3 periods: 25.6%
#> Cost within 300: 25.6%
#> Both together: 25.6%
#> Finish only: 0.0%   Cost only: 0.0%   Neither: 74.4%
#> Rank correlation of finish and cost: 1 
#> 
#> Finish (periods) and cost by joint confidence
#>  confidence finish    cost percentile
#>         50%  3.507 350.711        P50
#>         60%  3.745 374.508        P60
#>         70%  4.108 410.843        P70
#>         80%  4.527 452.659        P80
#>         90%  4.983 498.302        P90
```
