# Compare Risk Responses on a Schedule.

Asks what a risk response is worth: how far the project finish and cost
would move if one or more risks were forced to a value, such as
prevented outright. Every response is evaluated on the same random draws
as the unmodified project, so differences are due to the response rather
than to sampling noise.

## Usage

``` r
sra_intervene(x, do, num_sims = 10000, level = FALSE, response_cost = 0)
```

## Arguments

- x:

  A `"pra_schedule"` object from
  [`project_schedule()`](https://paulgovan.github.io/PRA/reference/project_schedule.md)
  with `risks`, a `risk_net`, or both.

- do:

  The response: a named list (or numeric vector) giving the value to
  force on each risk. Names are risk event ids or `risk_net` node ids. A
  risk event is 0 (prevented) or 1 (certain); a discrete node takes one
  of its own values; a continuous node takes any number. To compare
  several responses, give a named list of such lists.

- num_sims:

  Number of Monte Carlo iterations. Default 10000.

- level:

  Logical. Resource-level each iteration. Default `FALSE`.

- response_cost:

  Cost of carrying out each response: one number for a single response,
  or a vector named by response, where any response left out costs 0.
  Default 0.

## Value

An S3 object of class `"sra_intervention"`, a list with:

- scenarios:

  Data frame with a row for the unmodified project (`"baseline"`) and
  one per response: mean, P50 and P80 of finish and cost, and the
  probability of meeting the deterministic finish.

- effects:

  Data frame with one row per response: the change from baseline in mean
  and P80 finish and cost, with standard errors of the mean changes.
  Negative numbers are improvements.

- finish, cost:

  Matrices of simulated finish and cost, one row per iteration and one
  column per scenario.

- do, response_cost:

  The responses and what they cost.

- deterministic_finish:

  Finish of the plan from
  [`cpm()`](https://paulgovan.github.io/PRA/reference/cpm.md).

- leveled, num_sims, project:

  Settings and the input schedule.

Objects of this class have
[`print.sra_intervention()`](https://paulgovan.github.io/PRA/reference/print.sra_intervention.md),
[`summary.sra_intervention()`](https://paulgovan.github.io/PRA/reference/summary.sra_intervention.md)
and
[`plot.sra_intervention()`](https://paulgovan.github.io/PRA/reference/plot.sra_intervention.md)
methods.

## Details

**Doing, not seeing.** Setting a network node is an intervention in the
sense of Pearl (2009): the node's own causes are cut off and left at
their original probabilities, while everything it drives responds. That
differs from looking at the iterations of an
[`sra()`](https://paulgovan.github.io/PRA/reference/sra.md) run in which
the risk happened not to occur, which also selects for favorable causes
and so credits the response with benefits it would not deliver.

**Response cost.** `response_cost` is added to the project cost of every
iteration of that response, so cost changes are net of what the response
costs to carry out.

**Precision.** The reported standard errors are of the change in the
mean, computed from paired iterations.

## References

Pearl, Judea. Causality: Models, Reasoning, and Inference. 2nd ed.
Cambridge University Press, 2009.

## See also

[`sra()`](https://paulgovan.github.io/PRA/reference/sra.md) for the
analysis without a response;
[`prob_net_update()`](https://paulgovan.github.io/PRA/reference/prob_net_update.md)
to intervene on a network alone; the guide [How to compare risk
responses](https://paulgovan.github.io/PRA/articles/howto-responses.html).

## Examples

``` r
proj <- project_schedule(
  data.frame(id = c("A", "B", "C"), duration = c(5, 8, 4), fixed_cost = 1000),
  data.frame(source = c("A", "B"), target = c("B", "C")),
  risks = list(
    list(id = "Late permit", prob = 0.4, activities = "A",
         impact = list(type = "triangular", a = 1, b = 3, c = 6)),
    list(id = "Rework", prob = 0.2, activities = "C",
         impact = list(type = "uniform", min = 1, max = 3),
         cost_impact = list(type = "uniform", min = 500, max = 1500))
  )
)
set.seed(1)
sra_intervene(proj, do = list("Late permit" = 0), num_sims = 2000)
#> Risk Response Comparison 
#> Iterations: 2,000 
#> Baseline P80 finish: 20.58 periods 
#> Baseline P80 cost: 3,000 
#> 
#> Change from baseline (negative is better)
#>             response mean_finish p80_finish mean_cost p80_cost
#>  do(Late permit = 0)       -1.38      -3.58        +0       +0

# Compare responses, net of what each costs.
set.seed(1)
res <- sra_intervene(proj,
  do = list(
    "Expedite permit" = list("Late permit" = 0),
    "Extra QA" = list("Rework" = 0),
    "Both" = list("Late permit" = 0, "Rework" = 0)
  ),
  response_cost = c("Expedite permit" = 400, "Extra QA" = 100, "Both" = 500),
  num_sims = 2000
)
res$effects
#>          response mean_finish_change mean_finish_se p80_finish_change
#> 1 Expedite permit         -1.3766043     0.03966305         -3.577542
#> 2        Extra QA         -0.3607253     0.01801423         -0.254773
#> 3            Both         -1.7373296     0.04408572         -3.577542
#>   mean_cost_change mean_cost_se p80_cost_change response_cost
#> 1         400.0000     0.000000             400           400
#> 2         -82.8877     9.152596             100           100
#> 3         317.1123     9.152596             500           500
plot(res)
```
