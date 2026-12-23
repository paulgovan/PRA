# Plot joint cost and schedule confidence.

Scatter plot of simulated finish against cost, colored by which targets
each iteration meets. Dashed lines mark the targets, the solid line is
the frontier of finish and cost pairs that reach the joint confidence
level, and the diamond is the balanced pair.

## Usage

``` r
# S3 method for class 'joint_confidence'
plot(x, max_points = 3000, main = NULL, xlab = NULL, ylab = NULL, ...)
```

## Arguments

- x:

  An object of class `"joint_confidence"`.

- max_points:

  Maximum number of iterations to draw. Probabilities always use every
  iteration. Default 3000.

- main, xlab, ylab:

  Optional plot labels.

- ...:

  Additional arguments passed to
  [`graphics::plot()`](https://rdrr.io/r/graphics/plot.default.html).

## Value

Invisibly returns `x`.

## See also

[`joint_confidence()`](https://paulgovan.github.io/PRA/reference/joint_confidence.md).

## Examples

``` r
proj <- project_schedule(
  data.frame(id = c("A", "B")),
  data.frame(source = "A", target = "B"),
  duration_dists = list(
    A = list(type = "triangular", a = 2, b = 3, c = 6),
    B = list(type = "triangular", a = 4, b = 5, c = 9)
  ),
  resources = data.frame(id = c("crew", "crane"), rate = c(100, 400)),
  assignments = data.frame(
    activity = c("A", "B"), resource = c("crew", "crane"), units = 1
  )
)
plot(joint_confidence(sra(proj, num_sims = 1000)))
```
