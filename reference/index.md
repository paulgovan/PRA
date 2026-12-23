# Package index

## Input formats

How to describe uncertainty and risk effects in the functions below.

- [`pra_distributions`](https://paulgovan.github.io/PRA/reference/pra_distributions.md)
  : Distribution Formats.
- [`risk_effects`](https://paulgovan.github.io/PRA/reference/risk_effects.md)
  : Risk Effect Format.

## Uncertainty and contingency

Propagate task-level uncertainty to project totals, reserves and
drivers.

- [`mcs()`](https://paulgovan.github.io/PRA/reference/mcs.md) : Monte
  Carlo Simulation.
- [`smm()`](https://paulgovan.github.io/PRA/reference/smm.md) : Second
  Moment Method Analysis.
- [`contingency()`](https://paulgovan.github.io/PRA/reference/contingency.md)
  : Contingency Calculation.
- [`sensitivity()`](https://paulgovan.github.io/PRA/reference/sensitivity.md)
  : Sensitivity Analysis.
- [`cor_matrix()`](https://paulgovan.github.io/PRA/reference/cor_matrix.md)
  : Generate Correlation Matrix from Random Samples.

## Critical path and schedule risk

Resource-loaded schedules, Monte Carlo schedule risk, and joint cost and
schedule confidence.

- [`project_schedule()`](https://paulgovan.github.io/PRA/reference/project_schedule.md)
  : Build a Project Schedule for Critical Path and Schedule Risk
  Analysis.
- [`schedule_update()`](https://paulgovan.github.io/PRA/reference/schedule_update.md)
  : Update a Schedule with Progress.
- [`cpm()`](https://paulgovan.github.io/PRA/reference/cpm.md) : Critical
  Path Method.
- [`sra()`](https://paulgovan.github.io/PRA/reference/sra.md) : Schedule
  Risk Analysis.
- [`sra_measures`](https://paulgovan.github.io/PRA/reference/sra_measures.md)
  : Measures Reported by a Schedule Risk Analysis.
- [`sra_intervene()`](https://paulgovan.github.io/PRA/reference/sra_intervene.md)
  : Compare Risk Responses on a Schedule.
- [`joint_confidence()`](https://paulgovan.github.io/PRA/reference/joint_confidence.md)
  : Joint Cost and Schedule Confidence.

## Earned value management

Performance and forecasts from period totals, or against a project
schedule.

- [`earned_value()`](https://paulgovan.github.io/PRA/reference/earned_value.md)
  : Earned Value Management Against a Schedule Baseline.
- [`cost_baseline()`](https://paulgovan.github.io/PRA/reference/cost_baseline.md)
  : Cost Baseline of a Schedule.
- [`earned_schedule()`](https://paulgovan.github.io/PRA/reference/earned_schedule.md)
  : Earned Schedule.
- [`pv()`](https://paulgovan.github.io/PRA/reference/pv.md) : Planned
  Value (PV).
- [`ev()`](https://paulgovan.github.io/PRA/reference/ev.md) : Earned
  Value (EV).
- [`ac()`](https://paulgovan.github.io/PRA/reference/ac.md) : Actual
  Cost (AC).
- [`sv()`](https://paulgovan.github.io/PRA/reference/sv.md) : Schedule
  Variance (SV).
- [`cv()`](https://paulgovan.github.io/PRA/reference/cv.md) : Cost
  Variance (CV).
- [`spi()`](https://paulgovan.github.io/PRA/reference/spi.md) : Schedule
  Performance Index (SPI).
- [`cpi()`](https://paulgovan.github.io/PRA/reference/cpi.md) : Cost
  Performance Index (CPI).
- [`eac()`](https://paulgovan.github.io/PRA/reference/eac.md) : Estimate
  at Completion (EAC).
- [`etc()`](https://paulgovan.github.io/PRA/reference/etc.md) : Estimate
  to Complete (ETC).
- [`vac()`](https://paulgovan.github.io/PRA/reference/vac.md) : Variance
  at Completion (VAC).
- [`tcpi()`](https://paulgovan.github.io/PRA/reference/tcpi.md) :
  To-Complete Performance Index (TCPI).

## Bayesian risk

Risk probabilities and cost distributions, before and after evidence.

- [`risk_prob()`](https://paulgovan.github.io/PRA/reference/risk_prob.md)
  : Bayesian Inference for Risk Probability.
- [`risk_post_prob()`](https://paulgovan.github.io/PRA/reference/risk_post_prob.md)
  : Posterior Risk Probability.
- [`cost_pdf()`](https://paulgovan.github.io/PRA/reference/cost_pdf.md)
  : Cost Probability Density.
- [`cost_post_pdf()`](https://paulgovan.github.io/PRA/reference/cost_post_pdf.md)
  : Posterior Cost Probability Density.

## Probabilistic networks

Causal networks of risks, resources and tasks.

- [`prob_net()`](https://paulgovan.github.io/PRA/reference/prob_net.md)
  : Probabilistic Network of Project Risks.
- [`prob_net_sim()`](https://paulgovan.github.io/PRA/reference/prob_net_sim.md)
  : Perform Inference on a Probabilistic Network of Project Risks.
- [`prob_net_learn()`](https://paulgovan.github.io/PRA/reference/prob_net_learn.md)
  : Perform Bayesian Learning on a Probabilistic Network of Project
  Risks.
- [`prob_net_update()`](https://paulgovan.github.io/PRA/reference/prob_net_update.md)
  : Update a Probabilistic Network of Project Risks.

## Learning curves

- [`fit_sigmoidal()`](https://paulgovan.github.io/PRA/reference/fit_sigmoidal.md)
  : Fit a Sigmoidal Model to Data.
- [`predict_sigmoidal()`](https://paulgovan.github.io/PRA/reference/predict_sigmoidal.md)
  : Predict a Sigmoidal Function Using Fitted Model.
- [`plot_sigmoidal()`](https://paulgovan.github.io/PRA/reference/plot_sigmoidal.md)
  : Plot a Fitted Sigmoidal Model.

## Design structure matrices

- [`parent_dsm()`](https://paulgovan.github.io/PRA/reference/parent_dsm.md)
  : Resource-based 'Parent' Design Structure Matrix (DSM).
- [`grandparent_dsm()`](https://paulgovan.github.io/PRA/reference/grandparent_dsm.md)
  : Risk-based 'Grandparent' Design Structure Matrix (DSM).

## AI agent integration

- [`pra_mcp_server()`](https://paulgovan.github.io/PRA/reference/pra_mcp_server.md)
  : Start a PRA MCP Server
- [`pra_tools()`](https://paulgovan.github.io/PRA/reference/pra_tools.md)
  : Create PRA Tool Definitions for LLM Agent

## Data

- [`building_project`](https://paulgovan.github.io/PRA/reference/building_project.md)
  : Mid-Rise Commercial Building Construction Project

## Methods

Print, summary, plot and predict methods for the classes above.

- [`print(`*`<cpm>`*`)`](https://paulgovan.github.io/PRA/reference/print.cpm.md)
  : Print critical path method results.
- [`print(`*`<dsm>`*`)`](https://paulgovan.github.io/PRA/reference/print.dsm.md)
  : Print a DSM object.
- [`print(`*`<earned_schedule>`*`)`](https://paulgovan.github.io/PRA/reference/print.earned_schedule.md)
  : Print earned schedule results.
- [`print(`*`<earned_value>`*`)`](https://paulgovan.github.io/PRA/reference/print.earned_value.md)
  : Print earned value results.
- [`print(`*`<joint_confidence>`*`)`](https://paulgovan.github.io/PRA/reference/print.joint_confidence.md)
  : Print joint cost and schedule confidence.
- [`print(`*`<mcs>`*`)`](https://paulgovan.github.io/PRA/reference/print.mcs.md)
  : Print method for Monte Carlo Simulation results.
- [`print(`*`<pra_schedule>`*`)`](https://paulgovan.github.io/PRA/reference/print.pra_schedule.md)
  : Print a project schedule.
- [`print(`*`<pra_sigmoidal_fit>`*`)`](https://paulgovan.github.io/PRA/reference/print.pra_sigmoidal_fit.md)
  : Print method for Sigmoidal Model
- [`print(`*`<prob_net>`*`)`](https://paulgovan.github.io/PRA/reference/print.prob_net.md)
  : Print a probabilistic network.
- [`print(`*`<smm>`*`)`](https://paulgovan.github.io/PRA/reference/print.smm.md)
  : Print method for SMM results.
- [`print(`*`<sra>`*`)`](https://paulgovan.github.io/PRA/reference/print.sra.md)
  : Print schedule risk analysis results.
- [`print(`*`<sra_intervention>`*`)`](https://paulgovan.github.io/PRA/reference/print.sra_intervention.md)
  : Print a comparison of risk responses.
- [`print(`*`<summary.cpm>`*`)`](https://paulgovan.github.io/PRA/reference/print.summary.cpm.md)
  : Print a critical path method summary.
- [`print(`*`<summary.dsm>`*`)`](https://paulgovan.github.io/PRA/reference/print.summary.dsm.md)
  : Print a DSM summary.
- [`print(`*`<summary.earned_schedule>`*`)`](https://paulgovan.github.io/PRA/reference/print.summary.earned_schedule.md)
  : Print an earned schedule summary.
- [`print(`*`<summary.earned_value>`*`)`](https://paulgovan.github.io/PRA/reference/print.summary.earned_value.md)
  : Print an earned value summary.
- [`print(`*`<summary.joint_confidence>`*`)`](https://paulgovan.github.io/PRA/reference/print.summary.joint_confidence.md)
  : Print a joint cost and schedule confidence summary.
- [`print(`*`<summary.mcs>`*`)`](https://paulgovan.github.io/PRA/reference/print.summary.mcs.md)
  : Print a Monte Carlo Simulation summary.
- [`print(`*`<summary.pra_schedule>`*`)`](https://paulgovan.github.io/PRA/reference/print.summary.pra_schedule.md)
  : Print a project schedule summary.
- [`print(`*`<summary.pra_sigmoidal_fit>`*`)`](https://paulgovan.github.io/PRA/reference/print.summary.pra_sigmoidal_fit.md)
  : Print a sigmoidal model fit summary.
- [`print(`*`<summary.prob_net>`*`)`](https://paulgovan.github.io/PRA/reference/print.summary.prob_net.md)
  : Print a probabilistic network summary.
- [`print(`*`<summary.smm>`*`)`](https://paulgovan.github.io/PRA/reference/print.summary.smm.md)
  : Print a Second Moment Method summary.
- [`print(`*`<summary.sra>`*`)`](https://paulgovan.github.io/PRA/reference/print.summary.sra.md)
  : Print a schedule risk analysis summary.
- [`print(`*`<summary.sra_intervention>`*`)`](https://paulgovan.github.io/PRA/reference/print.summary.sra_intervention.md)
  : Print a summary of a risk response comparison.
- [`summary(`*`<cpm>`*`)`](https://paulgovan.github.io/PRA/reference/summary.cpm.md)
  : Summarize critical path method results.
- [`summary(`*`<dsm>`*`)`](https://paulgovan.github.io/PRA/reference/summary.dsm.md)
  : Summarize a DSM object.
- [`summary(`*`<earned_schedule>`*`)`](https://paulgovan.github.io/PRA/reference/summary.earned_schedule.md)
  : Summarize earned schedule results.
- [`summary(`*`<earned_value>`*`)`](https://paulgovan.github.io/PRA/reference/summary.earned_value.md)
  : Summarize earned value results.
- [`summary(`*`<joint_confidence>`*`)`](https://paulgovan.github.io/PRA/reference/summary.joint_confidence.md)
  : Summarize joint cost and schedule confidence.
- [`summary(`*`<mcs>`*`)`](https://paulgovan.github.io/PRA/reference/summary.mcs.md)
  : Summarize Monte Carlo Simulation results.
- [`summary(`*`<pra_schedule>`*`)`](https://paulgovan.github.io/PRA/reference/summary.pra_schedule.md)
  : Summarize a project schedule.
- [`summary(`*`<pra_sigmoidal_fit>`*`)`](https://paulgovan.github.io/PRA/reference/summary.pra_sigmoidal_fit.md)
  : Summarize a sigmoidal model fit.
- [`summary(`*`<prob_net>`*`)`](https://paulgovan.github.io/PRA/reference/summary.prob_net.md)
  : Summarize a probabilistic network.
- [`summary(`*`<smm>`*`)`](https://paulgovan.github.io/PRA/reference/summary.smm.md)
  : Summarize Second Moment Method results.
- [`summary(`*`<sra>`*`)`](https://paulgovan.github.io/PRA/reference/summary.sra.md)
  : Summarize schedule risk analysis results.
- [`summary(`*`<sra_intervention>`*`)`](https://paulgovan.github.io/PRA/reference/summary.sra_intervention.md)
  : Summarize a comparison of risk responses.
- [`plot(`*`<cpm>`*`)`](https://paulgovan.github.io/PRA/reference/plot.cpm.md)
  : Plot critical path method results.
- [`plot(`*`<dsm>`*`)`](https://paulgovan.github.io/PRA/reference/plot.dsm.md)
  : Plot a DSM heatmap.
- [`plot(`*`<earned_schedule>`*`)`](https://paulgovan.github.io/PRA/reference/plot.earned_schedule.md)
  : Plot earned schedule results.
- [`plot(`*`<earned_value>`*`)`](https://paulgovan.github.io/PRA/reference/plot.earned_value.md)
  : Plot earned value results.
- [`plot(`*`<joint_confidence>`*`)`](https://paulgovan.github.io/PRA/reference/plot.joint_confidence.md)
  : Plot joint cost and schedule confidence.
- [`plot(`*`<mcs>`*`)`](https://paulgovan.github.io/PRA/reference/plot.mcs.md)
  : Plot Monte Carlo Simulation results.
- [`plot(`*`<pra_schedule>`*`)`](https://paulgovan.github.io/PRA/reference/plot.pra_schedule.md)
  : Plot a project schedule network.
- [`plot(`*`<pra_sigmoidal_fit>`*`)`](https://paulgovan.github.io/PRA/reference/plot.pra_sigmoidal_fit.md)
  : Plot a sigmoidal model fit.
- [`plot(`*`<prob_net>`*`)`](https://paulgovan.github.io/PRA/reference/plot.prob_net.md)
  : Plot a probabilistic network.
- [`plot(`*`<smm>`*`)`](https://paulgovan.github.io/PRA/reference/plot.smm.md)
  : Plot Second Moment Method results.
- [`plot(`*`<sra>`*`)`](https://paulgovan.github.io/PRA/reference/plot.sra.md)
  : Plot schedule risk analysis results.
- [`plot(`*`<sra_intervention>`*`)`](https://paulgovan.github.io/PRA/reference/plot.sra_intervention.md)
  : Plot a comparison of risk responses.
- [`plot_sigmoidal()`](https://paulgovan.github.io/PRA/reference/plot_sigmoidal.md)
  : Plot a Fitted Sigmoidal Model.
- [`predict(`*`<pra_sigmoidal_fit>`*`)`](https://paulgovan.github.io/PRA/reference/predict.pra_sigmoidal_fit.md)
  : Predict from a sigmoidal model fit.
- [`predict_sigmoidal()`](https://paulgovan.github.io/PRA/reference/predict_sigmoidal.md)
  : Predict a Sigmoidal Function Using Fitted Model.
