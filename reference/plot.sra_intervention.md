# Plot a comparison of risk responses.

Draws the cumulative probability of the project finish (or cost) for the
baseline and each response. A response's curve further left is an
improvement, and the horizontal gap at 80% is the P80 it saves.

## Usage

``` r
# S3 method for class 'sra_intervention'
plot(x, type = c("finish", "cost"), main = NULL, ...)
```

## Arguments

- x:

  An object of class `"sra_intervention"`.

- type:

  `"finish"` (default) or `"cost"`.

- main:

  Optional plot title.

- ...:

  Additional arguments passed to
  [`graphics::plot()`](https://rdrr.io/r/graphics/plot.default.html).

## Value

Invisibly returns `x`.

## See also

[`sra_intervene()`](https://paulgovan.github.io/PRA/reference/sra_intervene.md).

## Examples

``` r
proj <- project_schedule(data.frame(id = "A", duration = 5),
  risks = list(list(id = "Rework", prob = 0.3, activities = "A",
                    impact = list(type = "uniform", min = 1, max = 3)))
)
plot(sra_intervene(proj, do = list(Rework = 0), num_sims = 500))
```
