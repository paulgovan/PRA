# Joint Cost and Schedule Confidence.

The probability that a project meets a finish date *and* a budget
together, from the results of a schedule risk analysis. Also finds the
finish and cost needed to reach a chosen joint confidence level (JCL).

## Usage

``` r
joint_confidence(x, finish = NULL, cost = NULL, confidence = 0.7)
```

## Arguments

- x:

  An `"sra"` object from
  [`sra()`](https://paulgovan.github.io/PRA/reference/sra.md), for a
  schedule that carries cost (resource rates, fixed costs or risk cost
  impacts).

- finish:

  Target finish, in the schedule's time unit from its start, or a `Date`
  when the schedule has a `start_date` and a `time_unit` of days or
  weeks. Defaults to the deterministic finish.

- cost:

  Target cost. Defaults to the deterministic cost.

- confidence:

  Joint confidence level for `pair` and `frontier`, between 0 and 1.
  Default 0.70.

## Value

An S3 object of class `"joint_confidence"`, a list with:

- finish_target, cost_target:

  The targets assessed.

- prob_finish, prob_cost:

  Probability of meeting each target on its own.

- prob_joint:

  Probability of meeting both.

- outcomes:

  Named probabilities of the four outcomes, which sum to 1: `both`,
  `finish_only`, `cost_only` and `neither`.

- confidence:

  The joint confidence level requested.

- pair:

  One-row data frame with the balanced `finish` and `cost` for that
  level, their common `percentile`, and the joint probability
  `achieved`.

- frontier:

  Data frame of `finish` and `cost` pairs that reach the level.

- correlation:

  Spearman rank correlation of finish and cost (`NA` when either is
  constant).

- simulations:

  Data frame of the simulated `finish` and `cost`.

- num_sims, leveled, time_unit, project:

  Settings and the schedule.

Objects of this class have
[`print.joint_confidence()`](https://paulgovan.github.io/PRA/reference/print.joint_confidence.md),
[`summary.joint_confidence()`](https://paulgovan.github.io/PRA/reference/summary.joint_confidence.md)
and
[`plot.joint_confidence()`](https://paulgovan.github.io/PRA/reference/plot.joint_confidence.md)
methods.

## Details

Separate finish and cost percentiles say nothing about meeting both. The
joint probability can be no higher than the smaller of the two, and is
lower unless the iterations that meet one target also meet the other. A
P70 finish paired with a P70 cost therefore gives at most 70% joint
confidence, and usually less.
[`sra()`](https://paulgovan.github.io/PRA/reference/sra.md) simulates
finish and cost together in every iteration, so their dependence (longer
activities cost more, and a risk can hit both) is already in its
results.

Many finish and cost pairs reach the same joint confidence: a later date
allows a tighter budget, and the reverse. `pair` reports the balanced
one, with finish and cost at the same percentile. `frontier` traces the
others, giving the lowest cost that reaches the confidence level at each
finish. Prefer pairs near its middle: at the ends, one target is so
loose that it protects nothing.

The default `confidence` of 0.70 follows NASA, whose policy is to budget
projects above \$250 million at a 70% joint confidence level unless
another level is approved (NASA, 2015).

## References

National Aeronautics and Space Administration. NASA Cost Estimating
Handbook, Version 4.0, Appendix J: Joint Cost and Schedule Confidence
Level (JCL) Analysis. Washington, DC: NASA, 2015.

AACE International. Recommended Practice 57R-09: Integrated Cost and
Schedule Risk Analysis Using Risk Drivers and Monte Carlo Simulation of
a CPM Model. Morgantown, WV: AACE International, 2019.

## See also

[`sra()`](https://paulgovan.github.io/PRA/reference/sra.md) for the
simulation and
[`contingency()`](https://paulgovan.github.io/PRA/reference/contingency.md)
for a reserve on the finish alone.

## Examples

``` r
proj <- project_schedule(
  data.frame(id = c("A", "B", "C"), duration = c(3, 5, 4),
             fixed_cost = c(1000, 0, 500)),
  data.frame(source = c("A", "A"), target = c("B", "C")),
  duration_dists = list(
    B = list(type = "triangular", a = 4, b = 5, c = 9),
    C = list(type = "triangular", a = 3, b = 4, c = 8)
  ),
  resources = data.frame(id = "crew", rate = 200),
  assignments = data.frame(activity = c("B", "C"), resource = "crew", units = 1)
)
set.seed(42)
res <- sra(proj, num_sims = 2000)

# How likely is the plan to hold on both cost and finish?
joint_confidence(res)
#> Joint Cost and Schedule Confidence 
#> Iterations: 2,000 
#> Finish within 8 periods: 11.8%
#> Cost within 3,300: 9.7%
#> Both together: 7.3%
#> For 70% joint confidence: finish within 10.06 periods and cost within 3,926.91 (each at P77)

# A specific finish and budget, and what 80% joint confidence would take.
jcl <- joint_confidence(res, finish = 10, cost = 4000, confidence = 0.80)
jcl$prob_joint
#> [1] 0.7235
jcl$pair
#>   confidence   finish     cost percentile achieved
#> 1        0.8 10.44711 4045.131     0.8615      0.8
plot(jcl)
```
