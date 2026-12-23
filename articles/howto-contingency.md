# How to set a schedule contingency

This guide shows you how to work out how much time to hold in reserve,
on top of a plan, to reach a chosen level of confidence. You need PRA
0.8.0 or later (`packageVersion("PRA")`).

## 1. Simulate the schedule

**If tasks run one after another**, simulate their total with
[`mcs()`](https://paulgovan.github.io/PRA/reference/mcs.md):

``` r

tasks <- list(
  list(type = "pert", a = 10, b = 15, c = 25),
  list(type = "pert", a = 10, b = 20, c = 60),
  list(type = "pert", a = 15, b = 20, c = 30)
)
set.seed(42)
in_sequence <- mcs(10000, tasks)
```

**If any tasks run in parallel, overlap or share crews**, describe the
network and use
[`sra()`](https://paulgovan.github.io/PRA/reference/sra.md), because
adding up durations gives the wrong finish:

``` r

library(PRA)

activities <- data.frame(
  id = c("Design", "Permits", "Foundations", "Building", "Landscaping"),
  duration = c(15, 20, 20, 40, 15),
  fixed_cost = c(30000, 5000, 60000, 180000, 25000)
)
links <- data.frame(
  source = c("Design", "Permits", "Foundations", "Foundations"),
  target = c("Permits", "Foundations", "Building", "Landscaping")
)
durations <- list(
  Design      = list(type = "pert", a = 10, b = 15, c = 25),
  Permits     = list(type = "pert", a = 10, b = 20, c = 60),
  Foundations = list(type = "pert", a = 15, b = 20, c = 30),
  Building    = list(type = "pert", a = 30, b = 40, c = 60),
  Landscaping = list(type = "pert", a = 10, b = 15, c = 25)
)
```

``` r

schedule <- project_schedule(
  activities, links,
  duration_dists = durations, time_unit = "days"
)
set.seed(42)
result <- sra(schedule)
```

If the schedule must respect limited resources, use
`sra(schedule, level = TRUE)`.

## 2. Choose a confidence level

- Use **P80** if you have no other instruction. It is a common choice
  for commitments.
- Go higher, such as P90, if finishing late is much more expensive than
  holding the extra time.
- Go lower if delay is cheap and the reserve would cost you the work.

## 3. Calculate the reserve

**If the team is working to the P50 date**, the reserve is the gap from
P50 to your level. This works for either kind of result:

``` r

contingency(result, phigh = 0.80, pbase = 0.50)
#>     80% 
#> 9.97442
```

**If the team is working to the original plan**, measure from the plan’s
own finish. The plan is usually earlier than the P50, so it needs a
larger reserve:

``` r

plan <- result$deterministic$finish
quantile(result$total_distribution, 0.80) - plan
#>      80% 
#> 17.52693
```

Say which one you used when you report the number. Here the second is
7.6 days larger.

## 4. Check that the number is stable

Repeat the simulation with a few different seeds:

``` r

sapply(1:4, function(seed) {
  set.seed(seed)
  quantile(sra(schedule)$total_distribution, 0.80) - plan
})
#>      80%      80%      80%      80% 
#> 17.45538 17.91272 17.64005 17.59601
```

If the answers differ by more than you care about, raise `num_sims`.

## If you also have a budget

An 80% date and an 80% budget together usually give less than 80%
confidence of meeting both. Use
[`joint_confidence()`](https://paulgovan.github.io/PRA/reference/joint_confidence.md)
to find a finish and cost that reach your level at the same time.

## See also

- [How to compare risk
  responses](https://paulgovan.github.io/PRA/articles/howto-responses.md),
  to shrink the reserve you need
- [`contingency()`](https://paulgovan.github.io/PRA/reference/contingency.md),
  [`sra()`](https://paulgovan.github.io/PRA/reference/sra.md) and
  [`joint_confidence()`](https://paulgovan.github.io/PRA/reference/joint_confidence.md)
  for every option
- [Why networks finish
  late](https://paulgovan.github.io/PRA/book/ch-schedule.html), for the
  reasoning
