# Summarize joint cost and schedule confidence.

Summarize joint cost and schedule confidence.

## Usage

``` r
# S3 method for class 'joint_confidence'
summary(object, levels = c(0.5, 0.6, 0.7, 0.8, 0.9), ...)
```

## Arguments

- object:

  An object of class `"joint_confidence"`.

- levels:

  Joint confidence levels to tabulate, each between 0 and 1. The
  object's own `confidence` is always included.

- ...:

  Additional arguments (not used).

## Value

An object of class `"summary.joint_confidence"`, a list with the
targets, the probability of meeting each and both, the four `outcomes`,
the rank `correlation` of finish and cost, and `pairs`, a data frame of
the balanced finish and cost for each confidence level.

## Examples

``` r
proj <- project_schedule(
  data.frame(id = "A"),
  duration_dists = list(A = list(type = "triangular", a = 2, b = 3, c = 6)),
  resources = data.frame(id = "crew", rate = 100),
  assignments = data.frame(activity = "A", resource = "crew", units = 1)
)
summary(joint_confidence(sra(proj, num_sims = 500)))
#> Joint Cost and Schedule Confidence Summary 
#> ------------------------------
#> Iterations: 500 
#> 
#> Finish within 3 periods: 22.4%
#> Cost within 300: 22.4%
#> Both together: 22.4%
#> Finish only: 0.0%   Cost only: 0.0%   Neither: 77.6%
#> Rank correlation of finish and cost: 1 
#> 
#> Finish (periods) and cost by joint confidence
#>  confidence finish    cost percentile
#>         50%  3.613 361.301        P50
#>         60%  3.846 384.553        P60
#>         70%  4.157 415.727        P70
#>         80%  4.451 445.115        P80
#>         90%  4.877 487.656        P90
```
