# Sensitivity Analysis.

This function performs sensitivity analysis on a project with multiple
tasks, each having its own cost distribution. It calculates the
sensitivity of the variance in total project cost with respect to the
variance in each task's cost. It can also account for correlations
between task costs if a correlation matrix is provided.

## Usage

``` r
sensitivity(task_dists, cor_mat = NULL)
```

## Arguments

- task_dists:

  A list with one distribution per task, as for
  [`mcs()`](https://paulgovan.github.io/PRA/reference/mcs.md). See
  [pra_distributions](https://paulgovan.github.io/PRA/reference/pra_distributions.md)
  for the types and their parameters.

- cor_mat:

  The correlation matrix for the tasks (Optional). If provided, it
  should be a square matrix with dimensions equal to the number of
  tasks. If not provided, tasks are assumed to be independent.

## Value

The function returns a vector of sensitivity results with respect to
each task. Each element is that task's contribution (own variance plus
its covariance with all other tasks) to total project variance,
expressed as a proportion of total variance. The elements sum to 1 by
construction. Individual elements can be negative when a task is
negatively correlated with the others, because its covariance term then
offsets its own variance; a warning is issued when this occurs, and such
an index has no tornado-chart reading.

## References

Damnjanovic, Ivan, and Kenneth Reinschmidt. Data analytics for
engineering and construction project risk management. No. 172534. Cham,
Switzerland: Springer, 2020.

## See also

[pra_distributions](https://paulgovan.github.io/PRA/reference/pra_distributions.md)
for distribution formats;
[`mcs()`](https://paulgovan.github.io/PRA/reference/mcs.md) to simulate
the total; [`sra()`](https://paulgovan.github.io/PRA/reference/sra.md)
for the drivers of a schedule network.

## Examples

``` r
# Set the task distributions for a toy project.
task_dists <- list(
  list(type = "normal", mean = 10, sd = 2), # Task A: Normal distribution
  list(type = "triangular", a = 5, b = 10, c = 15), # Task B: Triangular distribution
  list(type = "uniform", min = 8, max = 12) # Task C: Uniform distribution
)

# Set the correlation matrix between the tasks.
cor_mat <- matrix(c(
  1, 0.5, 0.3,
  0.5, 1, 0.4,
  0.3, 0.4, 1
), nrow = 3, byrow = TRUE)

# Calculate the sensitivity of each task and print the results
sensitivity_results <- sensitivity(task_dists, cor_mat)
print(sensitivity_results)
#> [1] 0.3995589 0.4242807 0.1761604

# Build a vertical barchart and display the results.
data <- data.frame(
  Tasks = c("A", "B", "C"),
  Sensitivity = sensitivity_results
)
barplot(
  height = data$Sensitivity, names = data$Tasks, col = "skyblue",
  horiz = TRUE, xlab = "Sensitivity", ylab = "Tasks"
)
title("Sensitivity Analysis of Project Tasks")


# Without correlation matrix
sensitivity_results_indep <- sensitivity(task_dists)
print(sensitivity_results_indep)
#> [1] 0.4210526 0.4385965 0.1403509

# Build a vertical barchart and display the results.
data_indep <- data.frame(
  Tasks = c("A", "B", "C"),
  Sensitivity = sensitivity_results_indep
)
barplot(
  height = data_indep$Sensitivity, names = data_indep$Tasks,
  col = "lightgreen",
  horiz = TRUE, xlab = "Sensitivity", ylab = "Tasks"
)
title("Sensitivity Analysis of Project Tasks (Independent)")

```
