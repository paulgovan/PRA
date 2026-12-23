# Risk Effect Format.

How the nodes of a risk network change the productivity and cost rates
of resources. This is the format of the `risk_effects` argument of
[`project_schedule()`](https://paulgovan.github.io/PRA/reference/project_schedule.md).

## Details

`risk_effects` is a list of effects. Each effect is a list with:

- `node`: a node id in `risk_net`;

- `resources`: the resource ids it affects;

- `effect`: `"productivity"` (multiplies the resources' productivity, so
  a value of 0.8 makes their work take 1 / 0.8 = 1.25 times longer) or
  `"rate"` (multiplies their cost rate);

- `magnitude`: either a distribution for the multiplier (see
  [pra_distributions](https://paulgovan.github.io/PRA/reference/pra_distributions.md)),
  drawn once per iteration and applied whenever the node's sampled value
  is non-zero (for a 0/1 risk node, when the risk occurs), or the string
  `"node"`, which uses the node's own sampled value as the multiplier in
  every iteration (for severity nodes).

**Reach.** One effect can name several resources, and every activity
assigned to an affected resource feels it, so a single risk can reach
many activities. Work-driven activities use the multiplier inside
`work / (units * productivity)`; any other activity has its duration
divided by the smallest multiplier among its assigned resources.

**Combining.** Multipliers from several effects on one resource multiply
together. Productivity multipliers must be positive and rate multipliers
non-negative.

**Baseline.** Effects act for the whole project and are not applied to
the deterministic baseline in
[`cpm()`](https://paulgovan.github.io/PRA/reference/cpm.md). They differ
from `productivity_dists`, which apply only to work-driven activities,
because a duration distribution already includes ordinary productivity
variation.

## See also

[`project_schedule()`](https://paulgovan.github.io/PRA/reference/project_schedule.md),
which takes these effects,
[`prob_net()`](https://paulgovan.github.io/PRA/reference/prob_net.md)
for the network, and
[`sra()`](https://paulgovan.github.io/PRA/reference/sra.md) for the
results.

## Examples

``` r
net <- prob_net(
  data.frame(id = "Shortage"),
  data.frame(source = character(), target = character()),
  list(Shortage = list(type = "discrete", values = c(1, 0), probs = c(0.4, 0.6)))
)
# A labor shortage slows the crew and raises what it costs
effects <- list(
  list(
    node = "Shortage", resources = "crew", effect = "productivity",
    magnitude = list(type = "pert", a = 0.6, b = 0.8, c = 0.95)
  ),
  list(
    node = "Shortage", resources = "crew", effect = "rate",
    magnitude = list(type = "uniform", min = 1.1, max = 1.3)
  )
)
proj <- project_schedule(
  data.frame(id = c("A", "B"), duration = c(5, 8)),
  data.frame(source = "A", target = "B"),
  resources = data.frame(id = "crew", rate = 1000),
  assignments = data.frame(activity = c("A", "B"), resource = "crew", units = 1),
  risk_net = net, risk_effects = effects
)
set.seed(42)
sra(proj, num_sims = 500)$risk_net_stats
#>              id  kind occurrence  mean finish_effect cost_effect
#> finish Shortage event      0.374 0.374      3.456517    6679.857
#>        conditional_finish_impact conditional_cost_impact finish_sensitivity
#> finish                  3.691247                7069.756          0.9647193
#>        cost_sensitivity rank
#> finish        0.9647193    1
```
