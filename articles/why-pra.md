# Why PRA?

This page explains what PRA is for, how it compares with other tools,
and when another tool is the better choice.

## The short version

**PRA suits you if** you want to analyze project cost and schedule risk
in R, with analyses you can rerun, review and automate, and you want the
causes of risk in the model as well as the uncertainty.

**Look elsewhere if** you need to work directly on Primavera P6 or
Microsoft Project files, you want a point-and-click application, or your
problem is a general statistical one that happens to come from a
project.

## What PRA is for

Project risk questions rarely stay inside one method. A finish date
leads to a question about contingency, which leads to a question about
which risk to act on, and later to whether the project is keeping up.
With separate tools, each step means moving numbers from one to the
next.

PRA covers those steps with functions that accept each other’s results:

- A simulation from
  [`mcs()`](https://paulgovan.github.io/PRA/reference/mcs.md) or
  [`sra()`](https://paulgovan.github.io/PRA/reference/sra.md) goes
  straight into
  [`contingency()`](https://paulgovan.github.io/PRA/reference/contingency.md).
- A schedule from
  [`project_schedule()`](https://paulgovan.github.io/PRA/reference/project_schedule.md)
  supplies the critical path, the risk analysis, the progress forecast
  and the earned value baseline.
- A causal network from
  [`prob_net()`](https://paulgovan.github.io/PRA/reference/prob_net.md)
  can drive the risks in that schedule.

### Causes, not only spreads

Many risk models list risks as separate events. In practice, risks share
causes: one labor shortage can slow several trades at once. PRA can
model those causes as a network that acts on resources, and so on every
activity that uses them.

That makes a different question possible. Instead of asking how the
project looked in the simulations where a risk happened not to occur,
you can ask what would change if you prevented it. The two answers can
differ, and the second is the one that a decision about a risk response
needs. The [schedule risk case
study](https://paulgovan.github.io/PRA/articles/schedule-risk.md) shows
a project where they do.

The approach comes from research on the resource-based view of project
risk ([Govan and Damnjanovic,
2016](https://doi.org/10.1061/(ASCE)CO.1943-7862.0001157)) and on the
structure of risk networks ([Govan and Damnjanovic,
2020](https://doi.org/10.1061/AJRUA6.0001041)).

### Analyses you can check

An analysis in PRA is a script. Someone else can read the assumptions,
rerun it with the same random seed and get the same numbers. That
matters most when a contingency or a date has to be defended later.

### Use from an AI agent

PRA can also [run as a set of tools for
Claude](https://paulgovan.github.io/PRA/articles/howto-claude.md) and
other AI agents. The agent chooses the method and explains the result,
and the package does the calculation.

## Other R packages

Several packages on CRAN cover part of the same ground:

|  | PRA | ProjectManagement | criticalpath | critpath | pmev |
|----|:--:|:--:|:--:|:--:|:--:|
| Critical path | Yes | Yes | Yes | Yes |  |
| Simulated schedule | Yes | Yes |  |  |  |
| Scheduling within resource limits | Yes | Yes |  |  |  |
| Earned value | Yes |  |  |  | Yes |
| Cost risk and contingency | Yes |  |  |  |  |
| Risk events and causal networks | Yes |  |  |  |  |

A blank means the package’s CRAN page and manual don’t describe it. Each
package also does things that PRA does not:

- [ProjectManagement](https://cran.r-project.org/package=ProjectManagement)
  shares out the cost of a delay among the activities that caused it,
  and can smooth out resource use over a schedule.
- [criticalpath](https://cran.r-project.org/package=criticalpath)
  measures the complexity of a schedule network.
- [critpath](https://cran.r-project.org/package=critpath) finds the
  least-cost way to shorten a schedule. It also estimates the chance of
  finishing by a date with the PERT formula instead of simulation.
- [pmev](https://cran.r-project.org/package=pmev) is a small package for
  earned value alone.

General-purpose packages go deeper than PRA in their own fields, and you
supply the project model yourself:

- **Causal and Bayesian networks:**
  [bnlearn](https://cran.r-project.org/package=bnlearn) learns networks
  from data, and [gRain](https://cran.r-project.org/package=gRain)
  calculates exact probabilities. PRA’s networks are simulated and must
  be specified by you.
- **Bayesian models:** [brms](https://cran.r-project.org/package=brms)
  and [rstan](https://cran.r-project.org/package=rstan) fit almost any
  model to data.
- **Sensitivity analysis:**
  [sensitivity](https://cran.r-project.org/package=sensitivity) has many
  methods for any model you can run.
- **Monte Carlo:** [mc2d](https://cran.r-project.org/package=mc2d)
  separates variability from uncertainty. PRA uses it for its triangular
  and PERT distributions.
- **Decisions:**
  [decisionSupport](https://cran.r-project.org/package=decisionSupport)
  compares options by their value, including the value of finding out
  more first.

## Commercial software

Commercial tools are the usual choice where schedules already live in
Primavera P6 or Microsoft Project:

- [@RISK Schedule Risk
  Analysis](https://help-risk.lumivero.com/v8_4/en/%40RISK/6-Schedule/About-Schedule-Risk-Analysis.htm)
  brings P6 and Microsoft Project schedules into Excel for a combined
  cost and schedule simulation.
- [Oracle Primavera
  Cloud](https://docs.oracle.com/cd/E80480_01/help/en/user/88293.htm)
  runs a Monte Carlo analysis on its own schedules and risk registers,
  and reports joint cost and schedule confidence.
- [Safran Risk](https://www.proadvise.com/en/products/safran-risk) links
  cost and schedule risk, and imports both P6 and Microsoft Project
  files.

They offer an interface, support, and a direct connection to the
schedule. PRA has none of those. It is free, its methods are open to
inspection, and it runs anywhere R does.

## Python

Python has packages with a similar scope.
[pmcontrols](https://pypi.org/project/pmcontrols/) covers the critical
path, schedule simulation, and earned value with earned schedule.
[pmdt](https://pypi.org/project/pmdt/) covers those and working
calendars. If your team works in Python, start there.

## What PRA does not do

- It does not read P6 or Microsoft Project files. You enter the schedule
  as data frames.
- One working calendar applies to the whole project.
- Resource leveling follows a priority rule, so it finds a workable
  schedule and not always the shortest one.
- Schedules cannot branch: a risk can add time or cost, but cannot
  switch to a different set of activities.

## About this comparison

It was checked in December 2026 against the packages’ CRAN and PyPI
pages and the vendors’ product pages. The commercial tools were not
tested. If something is wrong or out of date, please [open an
issue](https://github.com/paulgovan/PRA/issues).

## See also

- [Get
  started](https://paulgovan.github.io/PRA/articles/get-started.md), to
  try PRA on a small project
- [Overview of every
  module](https://paulgovan.github.io/PRA/articles/pra.md), for each
  method with working code
