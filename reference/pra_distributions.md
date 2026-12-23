# Distribution Formats.

How to describe an uncertain duration, cost, impact or multiplier.
Wherever the package asks for a distribution, give a list with a `type`
and that type's parameters.

## Details

**Types**

|  |  |  |
|----|----|----|
| `type` | Parameters | Meaning |
| `"triangular"` | `a`, `b`, `c` | Minimum, most likely, maximum |
| `"pert"` | `a`, `b`, `c` | As triangular, with less weight on the extremes (Beta-PERT) |
| `"uniform"` | `min`, `max` | Any value in the range is equally likely |
| `"normal"` | `mean`, `sd` | Mean and standard deviation; can be negative |
| `"lognormal"` | `meanlog`, `sdlog` | Mean and standard deviation of the logarithm, as in [`stats::rlnorm()`](https://rdrr.io/r/stats/Lognormal.html) |

Parameters are single finite numbers, with `a <= b <= c`, `min <= max`,
and `sd` and `sdlog` not negative.

**Where each type is accepted**

|  |  |
|----|----|
| Used in | Types |
| `task_dists` in [`mcs()`](https://paulgovan.github.io/PRA/reference/mcs.md) and [`sensitivity()`](https://paulgovan.github.io/PRA/reference/sensitivity.md) | All five |
| `duration_dists`, and the `impact` and `cost_impact` of `risks`, in [`project_schedule()`](https://paulgovan.github.io/PRA/reference/project_schedule.md) | All five |
| `productivity_dists` in [`project_schedule()`](https://paulgovan.github.io/PRA/reference/project_schedule.md) | Triangular, PERT or uniform, with a minimum above zero |
| `magnitude` in [risk_effects](https://paulgovan.github.io/PRA/reference/risk_effects.md) | Triangular, PERT or uniform, with a minimum above zero for productivity or of at least zero for rates |
| Nodes of [`prob_net()`](https://paulgovan.github.io/PRA/reference/prob_net.md) | All five, and the three below |

[`mcs()`](https://paulgovan.github.io/PRA/reference/mcs.md) uses the
values exactly as drawn, so a normal task can be negative.
[`sra()`](https://paulgovan.github.io/PRA/reference/sra.md) raises
sampled durations below zero to zero.

**Types for network nodes only**

|  |  |  |
|----|----|----|
| `type` | Parameters | Meaning |
| `"discrete"` | `values`, `probs` | One of `values`, with probabilities that sum to 1 |
| `"conditional"` | `condition`, `true_dist`, `false_dist` | `true_dist` when the node named by `condition` is 1, otherwise `false_dist` |
| `"aggregate"` | `nodes` | The sum of the named nodes |

`condition` must name a discrete or conditional node. `true_dist` and
`false_dist` are distributions themselves: discrete, or any of the five
above.

**Other inputs.**
[`cor_matrix()`](https://paulgovan.github.io/PRA/reference/cor_matrix.md)
takes functions that generate values instead of these lists, and
[`smm()`](https://paulgovan.github.io/PRA/reference/smm.md) takes means
and variances.

## See also

[`mcs()`](https://paulgovan.github.io/PRA/reference/mcs.md),
[`sensitivity()`](https://paulgovan.github.io/PRA/reference/sensitivity.md),
[`project_schedule()`](https://paulgovan.github.io/PRA/reference/project_schedule.md)
and
[`prob_net()`](https://paulgovan.github.io/PRA/reference/prob_net.md),
which use these formats.

## Examples

``` r
# One task of each type, simulated together
task_dists <- list(
  list(type = "triangular", a = 5, b = 10, c = 15),
  list(type = "pert", a = 5, b = 10, c = 15),
  list(type = "uniform", min = 8, max = 12),
  list(type = "normal", mean = 10, sd = 2),
  list(type = "lognormal", meanlog = 2, sdlog = 0.3)
)
set.seed(42)
mcs(1000, task_dists)
#> Monte Carlo Simulation Results:
#> Simulations: 1,000 
#> Total Mean: 47.59662 
#> Total Variance: 18.2498 
#> Total Standard Deviation: 4.271979 
#> Percentiles:
#>       5%      50%      95% 
#> 40.65593 47.55831 54.62809 

# A risk that happens 30% of the time, and a cost that depends on it
net <- prob_net(
  data.frame(id = c("Delay", "Cost")),
  data.frame(source = "Delay", target = "Cost"),
  list(
    Delay = list(type = "discrete", values = c(1, 0), probs = c(0.3, 0.7)),
    Cost = list(
      type = "conditional", condition = "Delay",
      true_dist = list(type = "pert", a = 60, b = 80, c = 120),
      false_dist = list(type = "pert", a = 40, b = 50, c = 70)
    )
  )
)
head(prob_net_sim(net, 1000))
#>   Delay     Cost
#> 1     0 59.34236
#> 2     0 67.38249
#> 3     1 71.66150
#> 4     0 46.52026
#> 5     1 93.77109
#> 6     0 48.17445
```
