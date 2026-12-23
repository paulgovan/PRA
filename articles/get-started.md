# Get started: your first project risk analysis

In this tutorial we will analyze the schedule of a small construction
project, a park pavilion. We will start from rough estimates and finish
with a date we can defend, a time reserve, and a way to improve both.

You need R installed. You do not need to know any statistics.

## Set up

Install PRA if you have not already:

``` r

install.packages("PRA")
```

Load it, and check which version you have:

``` r

library(PRA)
packageVersion("PRA")
#> [1] '0.8.0'
```

This tutorial needs version 0.8.0 or later. If yours is older, install
the latest one from GitHub, then restart R and load it again:

``` r

install.packages("remotes")
remotes::install_github("paulgovan/PRA")
```

## Describe the project

The pavilion has four tasks, done one after another. For each one we
have three estimates in weeks: the shortest it could take, the most
likely, and the longest.

| Task        | Shortest | Most likely | Longest |
|-------------|---------:|------------:|--------:|
| Design      |        2 |           3 |       5 |
| Permits     |        2 |           4 |      12 |
| Foundations |        3 |           4 |       6 |
| Building    |        6 |           8 |      12 |

Enter them like this, with `a` for the shortest, `b` for the most likely
and `c` for the longest:

``` r

tasks <- list(
  Design      = list(type = "triangular", a = 2, b = 3, c = 5),
  Permits     = list(type = "triangular", a = 2, b = 4, c = 12),
  Foundations = list(type = "triangular", a = 3, b = 4, c = 6),
  Building    = list(type = "triangular", a = 6, b = 8, c = 12)
)
```

Now add up the most likely durations:

``` r

3 + 4 + 4 + 8
#> [1] 19
```

Nineteen weeks. That is the date most people would promise. Let us see
how good a promise it is.

## Simulate the project

We will have R carry out the project 10,000 times, drawing a duration
for every task each time.
[`set.seed()`](https://rdrr.io/r/base/Random.html) makes the random
draws repeatable, so your numbers will match the ones here:

``` r

set.seed(42)
result <- mcs(10000, tasks)
result
#> Monte Carlo Simulation Results:
#> Simulations: 10,000 
#> Total Mean: 22.32508 
#> Total Variance: 7.050764 
#> Total Standard Deviation: 2.655327 
#> Percentiles:
#>       5%      50%      95% 
#> 18.27503 22.12112 27.00847
```

If your numbers differ, run both lines again together, starting with
`set.seed(42)`.

Look at the percentiles. Half of the simulated projects finished within
the `50%` figure, about 22 weeks. That is already later than nineteen.

Draw a picture of all 10,000 finishes:

``` r

plot(result, xlab = "Project duration (weeks)")
```

![Histogram of simulated project durations, from about 15 to 31 weeks,
with a longer tail on the
right.](get-started_files/figure-html/unnamed-chunk-8-1.png)

Find 19 on the bottom axis. Notice how much of the histogram lies to its
right.

## Check the promise

The simulated durations are in `result$total_distribution`. Count the
share that finished within 19 weeks:

``` r

mean(result$total_distribution <= 19)
#> [1] 0.0995
```

Only about 10% of them did. The “most likely” plan would be late about
nine times out of ten.

Try a different promise. Change 19 to 22 and run the line again:

``` r

mean(result$total_distribution <= 22)
#> [1] 0.4806
```

That is close to a coin toss.

## Choose a date you can defend

Turn the question around: which duration would be met 80% of the time?

``` r

p80 <- quantile(result$total_distribution, 0.80)
p80
#>      80% 
#> 24.61923
```

About 24.6 weeks. This is called the *P80*, and it is a date you can put
in front of a client.

## Set a reserve

Suppose the team works towards the middle estimate, the P50, and you
hold back the extra time needed to reach the P80.
[`contingency()`](https://paulgovan.github.io/PRA/reference/contingency.md)
tells you how much that is:

``` r

contingency(result, phigh = 0.80, pbase = 0.50)
#>      80% 
#> 2.498107
```

You now have a schedule reserve of about two and a half weeks, and a
reason for it.

## Find what matters most

Which task is causing the uncertainty?
[`sensitivity()`](https://paulgovan.github.io/PRA/reference/sensitivity.md)
gives each task’s share of it:

``` r

drivers <- sensitivity(tasks)
names(drivers) <- names(tasks)
round(drivers, 2)
#>      Design     Permits Foundations    Building 
#>        0.06        0.67        0.06        0.22

barplot(sort(drivers), horiz = TRUE, las = 1, cex.names = 0.8,
        xlab = "Share of the uncertainty")
```

![Bar chart of each task's share of the uncertainty. Permits is by far
the longest bar.](get-started_files/figure-html/unnamed-chunk-13-1.png)

Permits accounts for about two thirds. Notice that it is not the longest
task: Building takes twice as long but matters far less here.

## Do something about it

Suppose you could apply for the permits early, so that they take three
weeks and five at worst. Copy the tasks, change that one, and simulate
again:

``` r

early <- tasks
early$Permits <- list(type = "triangular", a = 2, b = 3, c = 5)

set.seed(42)
result_early <- mcs(10000, early)
quantile(result_early$total_distribution, 0.80)
#>      80% 
#> 21.10877
```

The P80 has moved from 24.6 weeks to 21.1. Applying early is worth about
3.5 weeks, and you can say so before spending any money on it.

## What you have done

You started with twelve rough estimates and now have:

- a finish you can defend, the P80
- a reserve, with a reason for its size
- the task that deserves your attention
- the value of a specific action, in weeks

Now try it with your own project. Replace the tasks with yours and run
the same steps.

## Where to go next

- **To understand why this works**, read [Monte Carlo
  simulation](https://paulgovan.github.io/PRA/book/ch-mcs.html) in the
  book.
- **If your tasks overlap or share crews**, adding up durations is not
  enough. See
  [`vignette("schedule-risk", package = "PRA")`](https://paulgovan.github.io/PRA/articles/schedule-risk.md).
- **If your project has already started**, see [how to update a schedule
  with
  progress](https://paulgovan.github.io/PRA/articles/howto-progress.html).
- **To do something specific**, look through the [how-to
  guides](https://paulgovan.github.io/PRA/articles/index.html).
- **To look up a function**, use the
  [reference](https://paulgovan.github.io/PRA/reference/index.html).
