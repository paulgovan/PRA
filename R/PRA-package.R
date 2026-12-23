#' PRA: Project Risk Analysis
#'
#' @description
#' Data analysis for Project Risk Management via the Second Moment Method,
#' Monte Carlo Simulation, Contingency Analysis, Sensitivity Analysis,
#' Earned Value Management, Learning Curves, Bayesian Methods, and more.
#'
#' @section Key modules:
#' \describe{
#'   \item{**Monte Carlo Simulation** (`mcs()`)}{
#'     Simulates total cost or duration from normal, lognormal, triangular,
#'     PERT or uniform task distributions, optionally correlated. Returns an S3 object with `print`,
#'     `summary` and `plot` methods.}
#'   \item{**Second Moment Method** (`smm()`)}{
#'     Analytical first- and second-moment propagation of uncertainty without
#'     simulation. Returns an S3 object with `print`, `summary` and `plot`
#'     methods.}
#'   \item{**Earned Value Management** (`pv()`, `ev()`, `ac()`, `sv()`, `cv()`,
#'     `spi()`, `cpi()`, `eac()`, `etc()`, `tcpi()`, `vac()`, `earned_schedule()`,
#'     `earned_value()`, `cost_baseline()`)}{
#'     EVM performance metrics and forecasts from period totals, earned schedule,
#'     and earned value measured against a project schedule.}
#'   \item{**Contingency Analysis** (`contingency()`)}{
#'     Derives cost or schedule contingency from simulation output at a
#'     user-specified confidence level.}
#'   \item{**Sensitivity Analysis** (`sensitivity()`)}{
#'     Ranks risk drivers by their contribution to overall project uncertainty.}
#'   \item{**Learning Curves** (`fit_sigmoidal()`, `predict_sigmoidal()`,
#'     `plot_sigmoidal()`)}{
#'     Fits Pearl, Gompertz, or Logistic sigmoidal growth models to
#'     cumulative cost or progress data using nonlinear least squares
#'     (`minpack.lm`).}
#'   \item{**Bayesian Risk Inference** (`risk_prob()`, `risk_post_prob()`)}{
#'     Risk event probabilities from root causes combined with a noisy-OR, and
#'     their update once some causes are observed.}
#'   \item{**Correlation Matrices** (`cor_matrix()`)}{
#'     Computes the sample correlation matrix of independent draws from the
#'     supplied distributions, as a near-independent baseline or test input. It
#'     does not estimate dependence between tasks.}
#'   \item{**Design Structure Matrix** (`parent_dsm()`, `grandparent_dsm()`)}{
#'     Counts the resources (parent) or risks (grandparent) shared by each pair
#'     of tasks, from a resource-task matrix and, for the grandparent, a
#'     risk-resource matrix. Returns an S3 object with
#'     `print`, `summary` and `plot` methods.}
#'   \item{**Critical Path and Schedule Risk Analysis** (`project_schedule()`,
#'     `schedule_update()`, `cpm()`, `sra()`, `sra_intervene()`,
#'     `joint_confidence()`)}{
#'     Deterministic critical path method with FS/SS/FF/SF links and lags, and
#'     Monte Carlo schedule risk analysis of resource-loaded schedules:
#'     uncertain durations and resource productivity, discrete risk events,
#'     optional resource leveling, criticality and cruciality indices, cost
#'     S-curves, resource profiles, comparison of risk responses, and joint cost
#'     and schedule confidence. Supports working calendars, date constraints and
#'     progress. Each returns an S3 object with `print`, `summary` and `plot`
#'     methods.}
#'   \item{**Probabilistic Networks** (`prob_net()`, `prob_net_sim()`,
#'     `prob_net_learn()`, `prob_net_update()`)}{
#'     Forward simulation and Bayesian conditioning over a causal network of
#'     risks, resources and tasks. `prob_net()` returns an S3 object with
#'     `print`, `summary` and `plot` methods.}
#' }
#'
#' @section References:
#' Damnjanovic, Ivan, and Kenneth Reinschmidt. Data analytics for engineering and
#' construction project risk management. No. 172534. Cham, Switzerland: Springer, 2020.
#'
#' @srrstats {G1.2} *Life Cycle Statement: This package is in active
#'   development. The API is considered stable for all exported functions.
#'   Future development will focus on additional risk analysis methods and
#'   performance improvements. Users can expect backward compatibility for
#'   existing functions.*
#'
#' @srrstats {G1.3} *All statistical terminology is defined in individual
#'   function documentation. Key terms include: Monte Carlo Simulation,
#'   Earned Value Management (EVM), Bayesian inference, sensitivity analysis,
#'   and sigmoidal growth models (Pearl, Gompertz, Logistic).*
#'
#' @author Paul Govan \email{paul.govan2@@gmail.com}
#'   (ORCID: \href{https://orcid.org/0000-0002-1821-8492}{0000-0002-1821-8492})
#'
#' @keywords internal
"_PACKAGE"

## usethis namespace: start
## usethis namespace: end
NULL
