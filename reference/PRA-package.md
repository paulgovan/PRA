# PRA: Project Risk Analysis

Data analysis for Project Risk Management via the Second Moment Method,
Monte Carlo Simulation, Contingency Analysis, Sensitivity Analysis,
Earned Value Management, Learning Curves, Bayesian Methods, and more.

## Key modules

- **Monte Carlo Simulation**
  ([`mcs()`](https://paulgovan.github.io/PRA/reference/mcs.md)):

  Simulates total cost or duration from normal, lognormal, triangular,
  PERT or uniform task distributions, optionally correlated. Returns an
  S3 object with `print`, `summary` and `plot` methods.

- **Second Moment Method**
  ([`smm()`](https://paulgovan.github.io/PRA/reference/smm.md)):

  Analytical first- and second-moment propagation of uncertainty without
  simulation. Returns an S3 object with `print`, `summary` and `plot`
  methods.

- **Earned Value Management**
  ([`pv()`](https://paulgovan.github.io/PRA/reference/pv.md),
  [`ev()`](https://paulgovan.github.io/PRA/reference/ev.md),
  [`ac()`](https://paulgovan.github.io/PRA/reference/ac.md),
  [`sv()`](https://paulgovan.github.io/PRA/reference/sv.md),
  [`cv()`](https://paulgovan.github.io/PRA/reference/cv.md),
  [`spi()`](https://paulgovan.github.io/PRA/reference/spi.md),
  [`cpi()`](https://paulgovan.github.io/PRA/reference/cpi.md),
  [`eac()`](https://paulgovan.github.io/PRA/reference/eac.md),
  [`etc()`](https://paulgovan.github.io/PRA/reference/etc.md),
  [`tcpi()`](https://paulgovan.github.io/PRA/reference/tcpi.md),
  [`vac()`](https://paulgovan.github.io/PRA/reference/vac.md),
  [`earned_schedule()`](https://paulgovan.github.io/PRA/reference/earned_schedule.md),
  [`earned_value()`](https://paulgovan.github.io/PRA/reference/earned_value.md),
  [`cost_baseline()`](https://paulgovan.github.io/PRA/reference/cost_baseline.md)):

  EVM performance metrics and forecasts from period totals, earned
  schedule, and earned value measured against a project schedule.

- **Contingency Analysis**
  ([`contingency()`](https://paulgovan.github.io/PRA/reference/contingency.md)):

  Derives cost or schedule contingency from simulation output at a
  user-specified confidence level.

- **Sensitivity Analysis**
  ([`sensitivity()`](https://paulgovan.github.io/PRA/reference/sensitivity.md)):

  Ranks risk drivers by their contribution to overall project
  uncertainty.

- **Learning Curves**
  ([`fit_sigmoidal()`](https://paulgovan.github.io/PRA/reference/fit_sigmoidal.md),
  [`predict_sigmoidal()`](https://paulgovan.github.io/PRA/reference/predict_sigmoidal.md),
  [`plot_sigmoidal()`](https://paulgovan.github.io/PRA/reference/plot_sigmoidal.md)):

  Fits Pearl, Gompertz, or Logistic sigmoidal growth models to
  cumulative cost or progress data using nonlinear least squares
  (`minpack.lm`).

- **Bayesian Risk Inference**
  ([`risk_prob()`](https://paulgovan.github.io/PRA/reference/risk_prob.md),
  [`risk_post_prob()`](https://paulgovan.github.io/PRA/reference/risk_post_prob.md)):

  Risk event probabilities from root causes combined with a noisy-OR,
  and their update once some causes are observed.

- **Correlation Matrices**
  ([`cor_matrix()`](https://paulgovan.github.io/PRA/reference/cor_matrix.md)):

  Computes the sample correlation matrix of independent draws from the
  supplied distributions, as a near-independent baseline or test input.
  It does not estimate dependence between tasks.

- **Design Structure Matrix**
  ([`parent_dsm()`](https://paulgovan.github.io/PRA/reference/parent_dsm.md),
  [`grandparent_dsm()`](https://paulgovan.github.io/PRA/reference/grandparent_dsm.md)):

  Counts the resources (parent) or risks (grandparent) shared by each
  pair of tasks, from a resource-task matrix and, for the grandparent, a
  risk-resource matrix. Returns an S3 object with `print`, `summary` and
  `plot` methods.

- **Critical Path and Schedule Risk Analysis**
  ([`project_schedule()`](https://paulgovan.github.io/PRA/reference/project_schedule.md),
  [`schedule_update()`](https://paulgovan.github.io/PRA/reference/schedule_update.md),
  [`cpm()`](https://paulgovan.github.io/PRA/reference/cpm.md),
  [`sra()`](https://paulgovan.github.io/PRA/reference/sra.md),
  [`sra_intervene()`](https://paulgovan.github.io/PRA/reference/sra_intervene.md),
  [`joint_confidence()`](https://paulgovan.github.io/PRA/reference/joint_confidence.md)):

  Deterministic critical path method with FS/SS/FF/SF links and lags,
  and Monte Carlo schedule risk analysis of resource-loaded schedules:
  uncertain durations and resource productivity, discrete risk events,
  optional resource leveling, criticality and cruciality indices, cost
  S-curves, resource profiles, comparison of risk responses, and joint
  cost and schedule confidence. Supports working calendars, date
  constraints and progress. Each returns an S3 object with `print`,
  `summary` and `plot` methods.

- **Probabilistic Networks**
  ([`prob_net()`](https://paulgovan.github.io/PRA/reference/prob_net.md),
  [`prob_net_sim()`](https://paulgovan.github.io/PRA/reference/prob_net_sim.md),
  [`prob_net_learn()`](https://paulgovan.github.io/PRA/reference/prob_net_learn.md),
  [`prob_net_update()`](https://paulgovan.github.io/PRA/reference/prob_net_update.md)):

  Forward simulation and Bayesian conditioning over a causal network of
  risks, resources and tasks.
  [`prob_net()`](https://paulgovan.github.io/PRA/reference/prob_net.md)
  returns an S3 object with `print`, `summary` and `plot` methods.

## References

Damnjanovic, Ivan, and Kenneth Reinschmidt. Data analytics for
engineering and construction project risk management. No. 172534. Cham,
Switzerland: Springer, 2020.

## See also

Useful links:

- <https://paulgovan.github.io/PRA/>

- <https://github.com/paulgovan/PRA>

- Report bugs at <https://github.com/paulgovan/PRA/issues>

## Author

Paul Govan <paul.govan2@gmail.com> (ORCID:
[0000-0002-1821-8492](https://orcid.org/0000-0002-1821-8492))
