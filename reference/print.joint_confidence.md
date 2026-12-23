# Print joint cost and schedule confidence.

Print joint cost and schedule confidence.

## Usage

``` r
# S3 method for class 'joint_confidence'
print(x, ...)
```

## Arguments

- x:

  An object of class `"joint_confidence"`.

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
print(joint_confidence(sra(proj, num_sims = 500)))
#> Joint Cost and Schedule Confidence 
#> Iterations: 500 
#> Finish within 3 periods: 23.8%
#> Cost within 300: 23.8%
#> Both together: 23.8%
#> For 70% joint confidence: finish within 4.071 periods and cost within 407.111 (each at P70)
```
