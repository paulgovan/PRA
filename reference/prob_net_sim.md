# Perform Inference on a Probabilistic Network of Project Risks.

This function is part of the probabilistic network module, whose API may
still evolve in future versions.

## Usage

``` r
prob_net_sim(network, num_samples = 1000)
```

## Arguments

- network:

  A prob_net object created by
  [`prob_net()`](https://paulgovan.github.io/PRA/reference/prob_net.md).

- num_samples:

  Number of samples to simulate for each node (default is 1000).

## Value

A data frame with `num_samples` rows and one column per node containing
the simulated samples.

## Details

This function performs inference on a probabilistic network of project
risks by simulating random samples from the distribution of each node.

Aggregate nodes are computed as the sum of values from the specified
continuous nodes. Conditional nodes depend on a discrete conditional
node; if the condition is true (value = 1), the node follows the
`true_dist`, otherwise it follows the `false_dist` (value = 0). For
discrete distributions, sampling is performed using
[`sample()`](https://rdrr.io/r/base/sample.html).

## See also

[`prob_net()`](https://paulgovan.github.io/PRA/reference/prob_net.md) to
build the network;
[`prob_net_learn()`](https://paulgovan.github.io/PRA/reference/prob_net_learn.md)
to condition on observations;
[`prob_net_update()`](https://paulgovan.github.io/PRA/reference/prob_net_update.md)
to change it.

## Examples

``` r
# Define nodes
nodes <- data.frame(
  id = c("A", "B", "C", "D"),
  label = c("Node A", "Node B", "Node C", "Node D"),
  stringsAsFactors = FALSE
)

# Define links
links <- data.frame(
  source = c("A", "B", "C"),
  target = c("C", "D", "D"),
  weight = c(1, 2, 3),
  stringsAsFactors = FALSE
)

# Define distributions for nodes
distributions <- list(
  A = list(type = "discrete", values = c(0, 1), probs = c(0.5, 0.5)),
  B = list(type = "normal", mean = 2, sd = 0.5),
  C = list(
    type = "conditional", condition = "A",
    true_dist = list(type = "normal", mean = 1, sd = 0.5),
    false_dist = list(type = "lognormal", meanlog = 0, sdlog = 0.2)
  ),
  D = list(type = "aggregate", nodes = c("B", "C"))
)

# Create the network graph
graph <- prob_net(nodes, links, distributions = distributions)

# Perform inference (simulate 1000 samples)
simulation_results <- prob_net_sim(graph, num_samples = 1000)
head(simulation_results)
#>   A        B         C        D
#> 1 1 1.700791 1.1118364 2.812627
#> 2 0 2.360289 0.8392896 3.199579
#> 3 0 0.957026 1.2533729 2.210399
#> 4 1 2.230492 1.6443797 3.874872
#> 5 0 2.359760 1.2469060 3.606666
#> 6 1 2.038799 1.3753373 3.414136
```
