# Case Study: Schedule Risk Analysis of a Resource-Loaded Project with Causal Networks

``` r

library(PRA)

# 10,000 iterations locally; fewer on CRAN so the vignette builds quickly.
n_sims <- if (nzchar(Sys.getenv("NOT_CRAN"))) 10000L else 1000L
n_lev  <- if (nzchar(Sys.getenv("NOT_CRAN"))) 5000L else 500L
```

This case study analyzes the schedule of a mid-rise building. Its six
work packages run on overlapping paths, share one tower crane and two
finishing crews, and face two discrete risk events. Adding up task
durations misses two effects. Where parallel paths merge, the finish is
set by whichever path runs longest, so the expected finish is later than
any single path suggests (merge bias). And a shared resource can hold an
activity back after its predecessors are done. The analysis therefore
works on the network itself: a deterministic critical path, resource
leveling, and a Monte Carlo schedule risk analysis that reschedules the
network in every iteration. A causal risk network then replaces
independent risk events with risks that share a root cause and act
through the resources every activity depends on. Comparing the
traditional analysis with the network’s observational, conditional and
interventional queries shows what the causal structure adds.

## The project

The schedule has six work packages, with durations in weeks:

``` r

bp <- building_project
bp$schedule_activities
#>   id                           name duration fixed_cost
#> 1 T1  Site Preparation & Earthworks        6     200000
#> 2 T2                    Foundations        8     600000
#> 3 T3               Structural Frame       16    1600000
#> 4 T4              Building Envelope       11    1100000
#> 5 T5 Mechanical/Electrical/Plumbing       14    1200000
#> 6 T6    Interior Fit-out & Finishes       NA     500000
bp$schedule_links
#>   source target type lag
#> 1     T1     T2   FS   0
#> 2     T2     T3   FS   0
#> 3     T3     T4   SS   8
#> 4     T3     T4   FF   2
#> 5     T4     T5   SS   4
#> 6     T4     T6   FS   0
#> 7     T5     T6   SS   6
#> 8     T5     T6   FF   4
```

The envelope (T4) starts 8 weeks into the structural frame
(start-to-start) and finishes at least 2 weeks after it
(finish-to-finish). MEP rough-in starts 4 weeks into the envelope.
Fit-out follows envelope dry-in and must finish at least 4 weeks after
MEP. Fit-out has no fixed duration: it is 24 crew-weeks of work by two
finishing crews, so its duration depends on crew productivity.

``` r

bp$schedule_resources
#>                  id capacity  rate
#> 1   Excavation crew        1 18000
#> 2     Concrete crew        1 22000
#> 3     Steel erector        1 30000
#> 4       Tower crane        1 12000
#> 5 MEP subcontractor        2 35000
#> 6    Finishing crew        3 20000
bp$schedule_assignments
#>    activity          resource units work
#> 1        T1   Excavation crew     1   NA
#> 2        T2   Excavation crew     1   NA
#> 3        T2     Concrete crew     1   NA
#> 4        T3     Concrete crew     1   NA
#> 5        T3     Steel erector     1   NA
#> 6        T3       Tower crane     1   NA
#> 7        T2       Tower crane     1   NA
#> 8        T4       Tower crane     1   NA
#> 9        T4 MEP subcontractor     1   NA
#> 10       T5 MEP subcontractor     1   NA
#> 11       T5    Finishing crew     1   NA
#> 12       T6    Finishing crew     2   24
```

A single tower crane serves the foundations, frame and envelope. Each
resource has a cost per unit per week, and each activity can carry a
fixed cost for materials and lump sums.

The schedule model combines the network with the uncertainty: a duration
distribution for each estimated activity, a productivity distribution
for the finishing crews, a correlation matrix across the five estimated
durations, and the risk register.

``` r

proj <- project_schedule(
  activities         = bp$schedule_activities,
  links              = bp$schedule_links,
  duration_dists     = bp$duration_dists,
  resources          = bp$schedule_resources,
  productivity_dists = bp$productivity_dists,
  assignments        = bp$schedule_assignments,
  risks              = bp$risk_register,
  cor_mat            = bp$cor_mat[1:5, 1:5],
  start_date         = bp$start_date,
  time_unit          = "weeks"
)
proj
#> Project Schedule
#> Activities: 6   Links: 8   Resources: 6   Risks: 2 
#> Time unit: weeks  Start: 2027-03-01
#> 
#>  id                           name duration       driver       predecessors
#>  T1  Site Preparation & Earthworks        6 distribution                   
#>  T2                    Foundations        8 distribution                 T1
#>  T3               Structural Frame       16 distribution                 T2
#>  T4              Building Envelope       11 distribution     T3SS+8, T3FF+2
#>  T5 Mechanical/Electrical/Plumbing       14 distribution             T4SS+4
#>  T6    Interior Fit-out & Finishes       12     resource T4, T5SS+6, T5FF+4
```

``` r

plot(proj)
```

![Activity-on-node network. Red marks the deterministic critical path;
edge labels give non-FS link types and
lags.](schedule-risk_files/figure-html/network-plot-1.png)

Activity-on-node network. Red marks the deterministic critical path;
edge labels give non-FS link types and lags.

## Deterministic critical path

``` r

plan <- cpm(proj)
plan
#> Critical Path Method 
#> Project finish: 45 weeks (10 Jan 2028) 
#> Critical path: T1 -> T2 -> T3 -> T4 -> T6 
#> 
#>  id duration ES EF LS LF total_float free_float critical
#>  T1        6  0  6  0  6           0          0     TRUE
#>  T2        8  6 14  6 14           0          0     TRUE
#>  T3       16 14 30 14 30           0          0     TRUE
#>  T4       11 22 33 22 33           0          0     TRUE
#>  T5       14 26 40 27 41           1          1    FALSE
#>  T6       12 33 45 33 45           0          0     TRUE
```

The critical path method (Kelley and Walker, 1959) makes two passes
through the network. The forward pass gives each activity’s early start:
the latest of zero and the constraint of each incoming link. A
finish-to-start (FS) link gives predecessor finish + lag, start-to-start
(SS) gives predecessor start + lag, finish-to-finish (FF) gives
predecessor finish + lag − duration, and start-to-finish (SF) gives
predecessor start + lag − duration. The backward pass mirrors this from
the project finish to give late starts. *Total float* is late start
minus early start, and activities with zero total float form the
critical path. *Free float* is the slip an activity can absorb before it
delays any successor.

``` r

plot(plan)
```

![Deterministic schedule. Grey bars show total float; the dashed line is
the project finish.](schedule-risk_files/figure-html/cpm-gantt-1.png)

Deterministic schedule. Grey bars show total float; the dashed line is
the project finish.

### Resource leveling

The critical path plan overlaps the envelope with the frame, but both
need the one crane. Resource leveling resolves the conflict with a
serial schedule-generation scheme (Kolisch, 1996). It repeatedly takes
the eligible activity with the smallest late start and places it at the
earliest time that satisfies its links and keeps every resource within
capacity for the activity’s whole duration.

``` r

leveled <- cpm(proj, level = TRUE)
leveled$finish - plan$finish
#> [1] 8
```

``` r

plot(leveled)
```

![Resource-leveled schedule: the envelope waits for the
crane.](schedule-risk_files/figure-html/leveled-gantt-1.png)

Resource-leveled schedule: the envelope waits for the crane.

The crane conflict costs eight weeks. Once resources move dates, float
no longer identifies the critical activities. Criticality instead comes
from the *driving path*, traced back from the finish through binding
links and through resource hand-offs.

## Schedule risk analysis

Schedule risk analysis repeats the leveled schedule calculation many
times. In each iteration it samples correlated activity durations, crew
productivity and risk events, then reschedules the network with the
crane constraint in force:

``` r

set.seed(2027)
risk <- sra(proj, num_sims = n_lev, level = TRUE, importance = TRUE)
risk
#> Schedule Risk Analysis (resource-leveled) 
#> Iterations: 5,000 
#> Deterministic finish: 53 weeks (06 Mar 2028) (P11) 
#> Mean finish: 59.56 weeks   SD: 5.364 
#> Finish percentiles:
#>   10%   50%   80%   90% 
#> 52.82 59.31 64.19 66.64 
#> Finish by date: P50 20 Apr 2028, P80 24 May 2028, P90 10 Jun 2028
#> Cost percentiles:
#>       10%       50%       80%       90% 
#> 8,450,000 8,926,000 9,339,000 9,578,000 
#> Most critical activities:
#>  id criticality cruciality
#>  T1           1      0.601
#>  T2           1      0.658
#>  T3           1      0.706
#>  T4           1      0.562
#>  T6           1      0.114
```

``` r

plot(risk, type = "finish")
plot(risk, type = "cdf")
```

![Project finish: histogram and cumulative
probability.](schedule-risk_files/figure-html/finish-plots-1.png)![Project
finish: histogram and cumulative
probability.](schedule-risk_files/figure-html/finish-plots-2.png)

Project finish: histogram and cumulative probability.

The leveled deterministic plan sits low on the cumulative curve. The gap
reflects merge bias, correlated and right-skewed durations, uncertain
crew productivity and the two risk events. Schedule contingency is the
gap between a high-confidence finish (P80) and the median (P50):

``` r

contingency(risk, phigh = 0.80, pbase = 0.50)
#>      80% 
#> 4.871851
```

### On time and on budget

Longer activities also cost more, so finish and cost move together. Each
iteration simulates both, which gives the probability of meeting the
date and the budget at once:

``` r

jcl <- joint_confidence(risk)
jcl
#> Joint Cost and Schedule Confidence (resource-leveled) 
#> Iterations: 5,000 
#> Finish within 53 weeks (06 Mar 2028): 10.8%
#> Cost within 8,515,000: 14.1%
#> Both together: 9.0%
#> For 70% joint confidence: finish within 63.68 weeks (20 May 2028) and cost within 9,289,430 (each at P77)
```

The joint probability can never exceed the smaller of the two separate
ones. In the same way, a P70 finish paired with a P70 cost gives less
than 70% joint confidence, so the pair that does reach 70% sits at a
higher percentile.

``` r

plot(jcl)
```

![Simulated finish and cost, colored by which deterministic targets each
iteration meets. The red line traces the finish and cost pairs with 70%
joint confidence; the diamond is the balanced
pair.](schedule-risk_files/figure-html/joint-plot-1.png)

Simulated finish and cost, colored by which deterministic targets each
iteration meets. The red line traces the finish and cost pairs with 70%
joint confidence; the diamond is the balanced pair.

A later finish allows a tighter budget and the reverse, and every pair
on the red line gives the same joint confidence. Pairs near the middle
of the line are the useful ones (NASA, 2015): at the ends, one target is
so loose that it protects nothing.

The finish target can also be a calendar date:

``` r

joint_confidence(risk, finish = as.Date("2028-05-01"), cost = 9e6)$prob_joint
#> [1] 0.5168
```

### Which activities drive the finish?

``` r

summary(risk)$activities
#>   id mean_duration mean_finish finish_p90 criticality sensitivity cruciality
#> 3 T3     17.346264    34.29191  40.150880      1.0000   0.7060928  0.7060928
#> 2 T2      9.458494    16.94564  21.266625      1.0000   0.6584114  0.6584114
#> 1 T1      7.487150     7.48715   9.833112      1.0000   0.6009286  0.6009286
#> 4 T4     12.476563    46.76847  53.891276      1.0000   0.5615552  0.5615552
#> 5 T5     15.453993    53.74590  60.927939      0.3482   0.4449984  0.1549484
#> 6 T6     12.362478    59.55973  66.638516      1.0000   0.1138562  0.1138562
#>         ssi
#> 3 0.4661365
#> 2 0.3188466
#> 1 0.3184848
#> 4 0.4200244
#> 5 0.1685860
#> 6 0.1579801
```

- The **criticality index** is the share of iterations in which the
  activity is critical.
- **Sensitivity** is the Spearman rank correlation between the
  activity’s duration and the project finish.
- The **cruciality index** is criticality × sensitivity (Williams,
  1992). It ranks activities by how much they actually move the finish.
  An activity that is always critical but never varies has a cruciality
  of zero.
- The **schedule sensitivity index** (SSI) is criticality × sd(duration)
  / sd(finish) (PMI, 2009).

``` r

plot(risk, type = "gantt")
```

![Deterministic bars shaded by criticality index, with P10-P90 finish
whiskers and P50 ticks.](schedule-risk_files/figure-html/gantt-1.png)

Deterministic bars shaded by criticality index, with P10-P90 finish
whiskers and P50 ticks.

``` r

plot(risk, type = "tornado")
```

![Activities ranked by
cruciality.](schedule-risk_files/figure-html/tornado-1.png)

Activities ranked by cruciality.

``` r

plot(risk, type = "network")
```

![Network shaded by criticality
index.](schedule-risk_files/figure-html/crit-network-1.png)

Network shaded by criticality index.

### Risk events

Each risk in the register occurs independently in each iteration with
its stated probability. When it occurs, a sampled delay is added to
every activity it affects, and its cost impact is added to project cost.

``` r

risk$risk_stats
#>                    id prob occurrence finish_effect cost_effect
#> 1     Adverse weather 0.35     0.3520      2.086993    115335.1
#> 2 Late design changes 0.25     0.2432      1.141633    235756.9
#>   conditional_finish_impact conditional_cost_impact rank
#> 1                  4.572095                262732.7    1
#> 2                  3.515081                642740.6    2
```

A risk’s *effect* is how far the P80 finish and cost fall when that risk
is prevented and every other draw is left alone, which is what a
response that eliminates it would be worth. Risks are ranked by it. The
*conditional impact* is the mean in iterations where the risk occurred
minus the mean where it did not. For independent risks like these the
two tell the same story; the next sections show when they do not.

``` r

plot(risk, type = "tornado", metric = "risk")
```

![Risk events ranked by the P80 finish saved by preventing each
one.](schedule-risk_files/figure-html/risk-tornado-1.png)

Risk events ranked by the P80 finish saved by preventing each one.

### Risks with a shared cause

The risk register treats each risk as independent and aims it at named
activities. Real risks are rarely like that. A regional construction
boom tightens the labor market and the supply chain at the same time,
and a labor shortage does not hit one activity: it slows every activity
that uses the affected crews.

A causal risk network captures both effects. Its nodes are root causes
and risk events, its arcs carry conditional probabilities, and every
node is sampled jointly in each iteration, so risks that share a cause
occur together. Each risk node is then linked to resources rather than
activities. A *productivity* effect multiplies the productivity of the
named resources, so a multiplier of 0.8 makes their work take 1 / 0.8 =
1.25 times longer. A *rate* effect multiplies their cost rate.

In this network a construction boom (probability 0.4) raises the chance
of a labor shortage from 0.15 to 0.8 and the chance of supply-chain
pressure from 0.1 to 0.7. The labor shortage slows the MEP subcontractor
and the finishing crews, and so the envelope, MEP and fit-out.
Supply-chain pressure raises the cost rates of the concrete and steel
crews.

The resources are the interface between the two networks. The causal
network decides, in each iteration, which risks occur. The resources
carry those risks to every activity they work on. The schedule network
then turns the changed durations and costs into a finish date and a
project cost:

![How the causal risk network reaches the schedule. Risk nodes act on
resources (dashed arrows: productivity or cost-rate multipliers);
resources are assigned to activities (grey); activities are linked by
precedence (black, with non-FS link types and
lags).](schedule-risk_files/figure-html/interface-1.png)

How the causal risk network reaches the schedule. Risk nodes act on
resources (dashed arrows: productivity or cost-rate multipliers);
resources are assigned to activities (grey); activities are linked by
precedence (black, with non-FS link types and lags).

A single labor-shortage node therefore slows three activities at once,
and because labor and supply share a root cause, bad news arrives in
clusters. The model adds the causal network to the schedule built
earlier:

``` r

boom_net <- prob_net(
  data.frame(id = c("Boom", "Labor", "Supply")),
  data.frame(source = c("Boom", "Boom"), target = c("Labor", "Supply")),
  list(
    Boom = list(type = "discrete", values = c(1, 0), probs = c(0.4, 0.6)),
    Labor = list(type = "conditional", condition = "Boom",
      true_dist  = list(type = "discrete", values = c(1, 0), probs = c(0.8, 0.2)),
      false_dist = list(type = "discrete", values = c(1, 0), probs = c(0.15, 0.85))),
    Supply = list(type = "conditional", condition = "Boom",
      true_dist  = list(type = "discrete", values = c(1, 0), probs = c(0.7, 0.3)),
      false_dist = list(type = "discrete", values = c(1, 0), probs = c(0.1, 0.9)))
  )
)

boom_effects <- list(
  list(node = "Labor", resources = c("MEP subcontractor", "Finishing crew"),
       effect = "productivity",
       magnitude = list(type = "pert", a = 0.7, b = 0.85, c = 0.95)),
  list(node = "Supply", resources = c("Concrete crew", "Steel erector"),
       effect = "rate",
       magnitude = list(type = "uniform", min = 1.1, max = 1.3))
)

# The building schedule with a given risk network attached.
with_net <- function(net) {
  project_schedule(
    activities         = bp$schedule_activities,
    links              = bp$schedule_links,
    duration_dists     = bp$duration_dists,
    resources          = bp$schedule_resources,
    productivity_dists = bp$productivity_dists,
    assignments        = bp$schedule_assignments,
    risks              = bp$risk_register,
    cor_mat            = bp$cor_mat[1:5, 1:5],
    start_date         = bp$start_date,
    time_unit          = "weeks",
    risk_net           = net,
    risk_effects       = boom_effects
  )
}

set.seed(2027)
risk_boom <- sra(with_net(boom_net), num_sims = n_sims, level = TRUE,
                 keep_samples = TRUE)
rbind(
  register_only = risk$percentiles,
  with_network  = risk_boom$percentiles
)
#>                    10%      50%      80%      90%
#> register_only 52.81628 59.31473 64.18658 66.63852
#> with_network  53.63303 60.94378 66.31555 69.13879
```

With the network, the P80 finish moves from 64.2 to 66.3 weeks.

### Traditional analysis versus causal queries

A causal network answers three different kinds of question about the
project finish or cost, *Y* (Pearl, 2009):

- **Observational**, *P*(*Y*): what to expect given everything the model
  knows. This is the plain simulation above.
- **Conditional** (“seeing”), *P*(*Y* \| *X* = *x*): what to expect in
  the iterations where risk *X* took the value *x*. Conditioning keeps
  the iterations that match, so evidence also updates the risk’s causes
  and, through them, every other risk those causes drive.
- **Interventional** (“doing”), *P*(*Y* \| do(*X* = *x*)): what to
  expect if a response *forces* *X* to *x*. The intervention cuts the
  arcs into *X*, fixes its value and reruns the analysis, so the risk’s
  causes, and the other risks they drive, keep their original
  probabilities.

A traditional analysis has no such distinction. It is either
deterministic (the leveled critical path) or a simulation in which every
risk is an independent register entry. To compare like with like, the
independent version below keeps the labor shortage and supply-chain
pressure at their overall probabilities (0.41 and 0.34) but drops the
boom that links them. The causal queries ask what securing labor is
worth: conditioning on no labor shortage, against intervening to prevent
one.

``` r

discrete <- function(p) list(type = "discrete", values = c(1, 0),
                             probs = c(p, 1 - p))

# Traditional: the same two risks, independent, at their overall probabilities.
indep_net <- prob_net(
  data.frame(id = c("Labor", "Supply")),
  data.frame(source = character(), target = character()),
  list(Labor  = discrete(0.4 * 0.8 + 0.6 * 0.15),
       Supply = discrete(0.4 * 0.7 + 0.6 * 0.1))
)

# Intervention: cut the arc from the boom into a node and fix its value.
do_net <- function(node, value) {
  prob_net_update(boom_net,
    remove_links = data.frame(source = "Boom", target = node),
    update_distributions = setNames(list(discrete(value)), node)
  )
}

run <- function(net) {
  set.seed(2027)
  sra(with_net(net), num_sims = n_sims, level = TRUE, keep_samples = TRUE)
}
indep    <- run(indep_net)
do_labor <- run(do_net("Labor", 0))

# Conditioning: keep the iterations with no labor shortage.
draws    <- risk_boom$samples$risk_net
no_labor <- draws$Labor == 0

query <- function(finish, cost) {
  c(finish_mean = mean(finish),
    finish_P80  = unname(quantile(finish, 0.8)),
    cost_mean   = mean(cost) / 1e6,
    cost_P80    = unname(quantile(cost, 0.8)) / 1e6)
}
round(rbind(
  "Deterministic (leveled CPM)" =
    c(leveled$finish, leveled$finish, leveled$cost / 1e6, leveled$cost / 1e6),
  "Simulation, independent risks" =
    query(indep$total_distribution, indep$cost_distribution),
  "Observational P(Y)" =
    query(risk_boom$total_distribution, risk_boom$cost_distribution),
  "Seeing P(Y | Labor = 0)" =
    query(risk_boom$total_distribution[no_labor],
          risk_boom$cost_distribution[no_labor]),
  "Doing P(Y | do(Labor = 0))" =
    query(do_labor$total_distribution, do_labor$cost_distribution)
), 2)
#>                               finish_mean finish_P80 cost_mean cost_P80
#> Deterministic (leveled CPM)         53.00      53.00      8.52     8.52
#> Simulation, independent risks       61.28      66.27      9.19     9.61
#> Observational P(Y)                  61.27      66.32      9.19     9.62
#> Seeing P(Y | Labor = 0)             59.49      64.11      9.01     9.38
#> Doing P(Y | do(Labor = 0))          59.50      64.14      9.05     9.43
```

Costs are in millions.

![Project finish under the traditional analyses and the causal queries.
Curves that coincide are drawn wide underneath and narrow on
top.](schedule-risk_files/figure-html/causal-cdf-1.png)

Project finish under the traditional analyses and the causal queries.
Curves that coincide are drawn wide underneath and narrow on top.

Three points stand out.

- **The deterministic plan is optimistic.** Every simulated view
  finishes later than the leveled critical path.
- **Totals barely change between the independent and causal models.**
  The finish depends only on the labor shortage, whose overall
  probability is the same in both, and supply pressure moves cost only a
  little. In this project, the shared cause matters less for the totals
  than for deciding where to act.
- **Seeing and doing agree on the finish but not on cost.** Iterations
  with no labor shortage are mostly iterations with no boom, so supply
  pressure occurs in 17% of them, against 34% when labor is secured by
  intervention. Conditioning therefore credits securing labor with cost
  savings that really come from a calmer supply market.

The gap is clearest when the risks are ranked. The ranking statistics
used earlier compare iterations where a risk occurred with those where
it did not, which is a conditional (seeing) comparison. The
interventional effect of supply pressure compares runs with the risk
forced on and forced off:

``` r

do_on  <- run(do_net("Supply", 1))
do_off <- run(do_net("Supply", 0))
supply <- function(stats) {
  row <- stats[stats$id == "Supply", ]
  c(finish_impact = row$conditional_finish_impact,
    cost_impact   = row$conditional_cost_impact)
}
effect <- rbind(
  "Traditional (independent risks)" = supply(indep$risk_net_stats),
  "Seeing (causal network)"         = supply(risk_boom$risk_net_stats),
  "Doing (causal network)"          =
    c(do_on$total_mean - do_off$total_mean,
      mean(do_on$cost_distribution) - mean(do_off$cost_distribution))
)
effect[, "cost_impact"] <- effect[, "cost_impact"] / 1e6
round(effect, 2)
#>                                 finish_impact cost_impact
#> Traditional (independent risks)          0.13        0.23
#> Seeing (causal network)                  1.93        0.37
#> Doing (causal network)                   0.00        0.22
```

![Effect of supply-chain pressure on the finish and on cost, by type of
analysis.](schedule-risk_files/figure-html/supply-effect-plot-1.png)

Effect of supply-chain pressure on the finish and on cost, by type of
analysis.

Supply pressure only raises cost rates, so it cannot delay the finish.
Seeing nonetheless credits it with a delay of about 1.9 weeks, borrowed
from the labor shortage through their shared cause, and overstates its
cost impact for the same reason. Doing gives the true effect: no delay,
and only the extra cost of the concrete and steel crews. The independent
model shows no systematic delay either (what remains is sampling noise),
but only because it assumes the shared cause away. It cannot represent
the boom at all, so it cannot say what insulating the project from it
would be worth. Risk responses should be ranked by interventional
effects, which only a causal model can supply.

### Comparing responses

[`sra_intervene()`](https://paulgovan.github.io/PRA/reference/sra_intervene.md)
packages the “doing” comparison. Name the risks each response settles
and the value it forces on them; the function evaluates every response
on the same random draws, so differences come from the response and not
from sampling noise. A response can also carry its own cost, here a
premium for securing labor early and for ordering steel ahead:

``` r

set.seed(2027)
responses <- sra_intervene(with_net(boom_net),
  do = list(
    "Secure labor" = list(Labor = 0),
    "Pre-order steel" = list(Supply = 0),
    "Both" = list(Labor = 0, Supply = 0)
  ),
  response_cost = c("Secure labor" = 60000, "Pre-order steel" = 40000,
                    "Both" = 100000),
  num_sims = n_sims, level = TRUE
)
responses
#> Risk Response Comparison (resource-leveled) 
#> Iterations: 10,000 
#> Baseline P80 finish: 66.32 weeks 
#> Baseline P80 cost: 9,615,960 
#> 
#> Change from baseline (negative is better)
#>         response mean_finish p80_finish mean_cost p80_cost
#>     Secure labor       -1.77      -2.17   -84,610 -129,900
#>  Pre-order steel       +0.00      +0.00   -34,560  -65,500
#>             Both       -1.77      -2.17  -119,200 -189,600
#> Cost changes include the cost of each response.
```

``` r

plot(responses)
```

![Finish under each response. Pre-ordering steel leaves the finish
unchanged, so its curve lies on the
baseline.](schedule-risk_files/figure-html/responses-plot-1.png)

Finish under each response. Pre-ordering steel leaves the finish
unchanged, so its curve lies on the baseline.

### Cost and resources over time

Each activity’s cost is its resource cost (units × rate × duration) plus
fixed cost plus its share of risk costs. It is spread over the
activity’s dates in each iteration and accumulated into a cost S-curve
band:

``` r

plot(risk, type = "cost")
```

![Cumulative cost: P50 line and P10-P90
band.](schedule-risk_files/figure-html/cost-1.png)

Cumulative cost: P50 line and P10-P90 band.

``` r

risk$cost_percentiles
#>     10%     50%     80%     90% 
#> 8450214 8926197 9338805 9577579
```

Resource usage is summarized the same way. With leveling, no iteration
exceeds capacity:

``` r

plot(risk, type = "resources")
```

![Resource usage against
capacity.](schedule-risk_files/figure-html/resource-usage-1.png)

Resource usage against capacity.

### What does the crane constraint cost?

Repeating the analysis without leveling prices the resource constraint
in probabilistic terms:

``` r

set.seed(2027)
free <- sra(proj, num_sims = n_sims)
rbind(
  unconstrained = free$percentiles,
  leveled       = risk$percentiles
)
#>                    10%      50%      80%      90%
#> unconstrained 45.53820 50.58434 54.33120 56.28304
#> leveled       52.81628 59.31473 64.18658 66.63852
```

With a single crane, the P80 finish moves from 54.3 to 64.2 weeks. That
is the figure to weigh against the cost of a second crane.

## Dates, deadlines and progress

The schedule so far runs seven days a week. `workdays` and `holidays`
give it a working calendar, and activities can carry a
`start_no_earlier` date and a `deadline`. Times are unchanged, because
the calendar only decides which dates they fall on:

``` r

activities <- bp$schedule_activities
activities$deadline <- NA
activities$deadline[activities$id == "T4"] <- "2027-11-26"

build <- function(...) {
  project_schedule(
    activities, bp$schedule_links, bp$duration_dists, bp$schedule_resources,
    bp$productivity_dists, bp$schedule_assignments, bp$risk_register,
    cor_mat = bp$cor_mat[1:5, 1:5], start_date = bp$start_date,
    time_unit = "weeks", ...
  )
}
dated <- build(workdays = c("Mon", "Tue", "Wed", "Thu", "Fri"))
cpm(dated)$activities[, c("id", "start_date", "finish_date", "deadline_margin")]
#>   id start_date finish_date deadline_margin
#> 1 T1 2027-03-01  2027-04-09              NA
#> 2 T2 2027-04-12  2027-06-04              NA
#> 3 T3 2027-06-07  2027-09-24              NA
#> 4 T4 2027-08-02  2027-10-15               6
#> 5 T5 2027-08-30  2027-12-03              NA
#> 6 T6 2027-10-18  2028-01-07              NA
```

Once work is under way,
[`schedule_update()`](https://paulgovan.github.io/PRA/reference/schedule_update.md)
records what has happened and reschedules what is left. Suppose that at
week 9, site preparation has finished two weeks late and the foundations
are one week in:

``` r

plan <- cpm(dated)$activities
late <- plan$EF[1] + 2
now <- schedule_update(dated, status = late + 1, progress = data.frame(
  activity = c("T1", "T2"),
  actual_start = c(0, late),
  actual_finish = c(late, NA),
  remaining = c(NA, plan$duration[2] - 1)
))
set.seed(2027)
updated <- sra(now, num_sims = n_sims)
updated
#> Schedule Risk Analysis 
#> Iterations: 10,000 
#> Deterministic finish: 47 weeks (21 Jan 2028) (P7) 
#> Mean finish: 51.25 weeks   SD: 2.966 
#> Finish percentiles:
#>   10%   50%   80%   90% 
#> 47.48 51.06 53.82 55.24 
#> Finish by date: P50 21 Feb 2028, P80 10 Mar 2028, P90 21 Mar 2028
#> Cost percentiles:
#>       10%       50%       80%       90% 
#> 8,465,000 8,929,000 9,321,000 9,546,000 
#> Most critical activities:
#>  id criticality cruciality
#>  T2       1.000      0.627
#>  T3       1.000      0.577
#>  T4       1.000      0.590
#>  T6       1.000      0.200
#>  T5       0.346      0.177
updated$activity_stats[, c("id", "criticality", "prob_deadline")]
#>   id criticality prob_deadline
#> 1 T1      0.0000            NA
#> 2 T2      1.0000            NA
#> 3 T3      1.0000            NA
#> 4 T4      1.0000        0.5892
#> 5 T5      0.3457            NA
#> 6 T6      1.0000            NA
```

Completed work is certain, so the remaining spread comes only from work
still to do.
[`earned_value()`](https://paulgovan.github.io/PRA/reference/earned_value.md)
compares progress and actual cost with the original plan. It reports
schedule performance in time as well as in cost, so a project that is
late still shows as late when it finishes:

``` r

earned_value(now, at = late + 1,
             percent_complete = c(T1 = 1, T2 = 1 / plan$duration[2]),
             actual_cost = 480000)
#> Earned Value Management
#> Budget at completion: 8,515,000 
#> Planned value: 689,000   Earned value: 435,000   Actual cost: 480,000 
#> 
#> Cost
#> CV: -45,000 (over budget)   CPI: 0.91 
#> Estimate at completion: 9,395,860   TCPI: 1.01 
#> 
#> Schedule
#> Earned schedule: 7 weeks of work, after 9 elapsed (45 planned in all) 
#> SV(t): -2 weeks (late)   SPI(t): 0.78 
#> Forecast duration at this pace: 57.86 (07 Apr 2028) 
#> Pace needed to finish on time (TSPI): 1.06
```

## Limitations

- One working calendar applies to the whole project. Calendars for
  individual activities or resources are not supported.
- Duration correlation uses a Gaussian copula, which preserves every
  marginal distribution. Productivity draws and risk register events are
  independent; dependence between risks enters only through the causal
  risk network.
- Risk-network effects act on the whole project in an iteration and do
  not change the deterministic baseline.
- Conditioning keeps the iterations that match the evidence, so it suits
  discrete events; rare evidence leaves few iterations and noisy
  estimates.
- Sampled durations are truncated at zero.
- Leveling uses one priority rule. It is a realistic heuristic, not an
  optimizer, and it reschedules each iteration separately.

## References

Kelley, J. E., and Walker, M. R. (1959). Critical-path planning and
scheduling. *Proceedings of the Eastern Joint Computer Conference*,
160–173.

Kolisch, R. (1996). Serial and parallel resource-constrained project
scheduling methods revisited: Theory and computation. *European Journal
of Operational Research*, 90(2), 320–333.

Lipke, W. (2003). Schedule is different. *The Measurable News*, 31–34.

National Aeronautics and Space Administration (2015). *NASA Cost
Estimating Handbook, Version 4.0*, Appendix J: Joint Cost and Schedule
Confidence Level (JCL) Analysis. NASA.

Pearl, J. (2009). *Causality: Models, Reasoning, and Inference* (2nd
ed.). Cambridge University Press.

Project Management Institute (2009). *Practice Standard for Project Risk
Management*. PMI.

Williams, T. M. (1992). Criticality in stochastic networks. *Journal of
the Operational Research Society*, 43(4), 353–357.
