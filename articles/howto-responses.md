# How to compare risk responses

This guide shows you how to decide which risk response is worth paying
for, by finding how much time and money each one would save. You need
PRA 0.8.0 or later (`packageVersion("PRA")`).

## 1. Describe the schedule and its risks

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

Give each risk a probability, the activities it hits, and its effect in
time, cost or both:

``` r

risks <- list(
  list(
    id = "Late permit", prob = 0.40, activities = "Permits",
    impact = list(type = "pert", a = 5, b = 15, c = 40)
  ),
  list(
    id = "Bad ground", prob = 0.25, activities = "Foundations",
    impact = list(type = "pert", a = 5, b = 10, c = 20),
    cost_impact = list(type = "uniform", min = 10000, max = 40000)
  )
)
schedule <- project_schedule(
  activities, links,
  duration_dists = durations, risks = risks, time_unit = "days"
)
```

If your risks share a cause, describe them with a `risk_net` instead, as
in [the case
study](https://paulgovan.github.io/PRA/articles/schedule-risk.md). In
step 2, read `result$risk_net_stats` instead of `result$risk_stats`.

## 2. See which risks matter

``` r

set.seed(42)
result <- sra(schedule)
result$risk_stats[, c("id", "finish_effect", "cost_effect")]
#>            id finish_effect cost_effect
#> 1 Late permit     10.218784        0.00
#> 2  Bad ground      3.415317    16161.61
```

`finish_effect` and `cost_effect` are what you would save at P80 by
preventing each risk. Skip responses to risks that save less than they
would cost.

## 3. Compare the responses

Name each response and list the risks it settles. Use `0` for a risk it
prevents. Add what each response costs to carry out:

``` r

set.seed(42)
comparison <- sra_intervene(
  schedule,
  do = list(
    "Hire permit consultant" = list("Late permit" = 0),
    "Survey the ground" = list("Bad ground" = 0),
    "Both" = list("Late permit" = 0, "Bad ground" = 0)
  ),
  response_cost = c(
    "Hire permit consultant" = 8000,
    "Survey the ground" = 12000,
    "Both" = 20000
  )
)
comparison
#> Risk Response Comparison 
#> Iterations: 10,000 
#> Baseline P80 finish: 126.3 days 
#> Baseline P80 cost: 316,162 
#> 
#> Change from baseline (negative is better)
#>                response mean_finish p80_finish mean_cost p80_cost
#>  Hire permit consultant       -6.95     -10.22    +8,000   +8,000
#>       Survey the ground       -2.71      -3.42    +5,729   -4,162
#>                    Both       -9.67     -13.75   +13,730   +3,838
#> Cost changes include the cost of each response.
```

Negative numbers are savings. Cost changes already include the cost of
the response.

``` r

plot(comparison)
```

![Cumulative probability of finishing by each time, with one curve for
the baseline and one for each
response.](howto-responses_files/figure-html/unnamed-chunk-6-1.png)

If you level resources in your analysis, add `level = TRUE`.

## 4. Choose

- **If a response saves both time and money**, do it.
- **If it saves time but costs money**, divide its P80 cost change by
  the days it saves, and compare that with what a day of delay costs
  you.
- **If two responses save almost the same**, check `mean_finish_se` in
  `comparison$effects`. If the difference is not much larger than that,
  raise `num_sims`.

``` r

effects <- comparison$effects
data.frame(
  response = effects$response,
  cost_per_day_saved = effects$p80_cost_change / -effects$p80_finish_change
)
#>                 response cost_per_day_saved
#> 1 Hire permit consultant           782.8720
#> 2      Survey the ground         -1218.5150
#> 3                   Both           279.2373
```

A negative cost per day means the response pays for itself.

## If a response only reduces a risk

[`sra_intervene()`](https://paulgovan.github.io/PRA/reference/sra_intervene.md)
forces a risk to happen or not. If a response makes the risk less likely
instead, change its probability, rebuild the schedule and compare the
two results, using the same seed for both:

``` r

reduced <- risks
reduced[[1]]$prob <- 0.10
schedule_reduced <- project_schedule(
  activities, links,
  duration_dists = durations, risks = reduced, time_unit = "days"
)
set.seed(42)
result_reduced <- sra(schedule_reduced)
result_reduced$percentiles[["80%"]] - result$percentiles[["80%"]]
#> [1] -7.790128
```

## See also

- [How to set a schedule
  contingency](https://paulgovan.github.io/PRA/articles/howto-contingency.md),
  for the risk you decide to keep
- [`sra_intervene()`](https://paulgovan.github.io/PRA/reference/sra_intervene.md)
  for every option
- [Traditional analysis versus causal
  queries](https://paulgovan.github.io/PRA/articles/schedule-risk.md),
  for why this differs from comparing simulations where the risk did and
  did not occur
