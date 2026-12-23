# Internal: Spearman rank correlation that returns NA, without a warning, when
# either input is constant.
safe_spearman <- function(a, b) {
  if (stats::sd(a) == 0 || stats::sd(b) == 0) return(NA_real_)
  stats::cor(a, b, method = "spearman")
}


# Internal: mean of `v` where `o` is TRUE minus its mean where `o` is FALSE;
# NA when `o` is constant.
diff_mean <- function(v, o) {
  if (all(o) || !any(o)) return(NA_real_)
  mean(v[o]) - mean(v[!o])
}


# Internal: per-node statistics of a sampled risk network against the
# simulated finish and cost. Nodes whose draws are all 0 or 1 are treated as
# events; any other node as a continuous severity. `effect` has the finish and
# cost effect of removing each node, NA where not computed.
sra_net_stats <- function(net, finish, cost, effect) {
  rows <- lapply(seq_along(net), function(k) {
    v <- net[[k]]
    event <- sra_is_event(v)
    data.frame(
      id = names(net)[k],
      kind = if (event) "event" else "continuous",
      occurrence = if (event) mean(v == 1) else NA_real_,
      mean = mean(v),
      finish_effect = effect[k, "finish"],
      cost_effect = effect[k, "cost"],
      conditional_finish_impact = if (event) diff_mean(finish, v == 1) else NA_real_,
      conditional_cost_impact = if (event) diff_mean(cost, v == 1) else NA_real_,
      finish_sensitivity = safe_spearman(v, finish),
      cost_sensitivity = safe_spearman(v, cost),
      stringsAsFactors = FALSE
    )
  })
  out <- do.call(rbind, rows)
  out$rank <- sra_risk_rank(out)
  out
}


# Internal: does a node's draw behave as a risk event?
sra_is_event <- function(v) all(v %in% c(0, 1))


# Internal: rank risks by the effect of removing them on the finish, then on
# cost. Without effects, fall back to the conditional impacts.
sra_risk_rank <- function(tab) {
  use_effect <- any(!is.na(tab$finish_effect))
  f <- if (use_effect) tab$finish_effect else tab$conditional_finish_impact
  k <- if (use_effect) tab$cost_effect else tab$conditional_cost_impact
  low <- function(v) ifelse(is.na(v), -Inf, v)
  r <- integer(nrow(tab))
  r[order(-low(f), -low(k))] <- seq_len(nrow(tab))
  r
}


# Internal: validate a number of iterations and return it as an integer.
check_num_sims <- function(num_sims) {
  if (!is.numeric(num_sims) || length(num_sims) != 1) {
    stop("num_sims must be a single positive integer")
  }
  if (is.nan(num_sims)) stop("num_sims must not be NaN")
  if (is.na(num_sims)) stop("num_sims must not be NA")
  if (is.infinite(num_sims)) stop("num_sims must not be infinite")
  if (num_sims < 2 || num_sims != as.integer(num_sims)) {
    stop("num_sims must be an integer of at least 2")
  }
  as.integer(num_sims)
}


# Internal: draw every random number `num_sims` iterations of a schedule need.
#
# Nothing here depends on whether a risk occurs or on any network node's value,
# so sra_realize() can evaluate the same draws under different interventions.
# Differences between scenarios are then due to the intervention alone (common
# random numbers), not to sampling noise.
#
# Random numbers are consumed in a fixed order (duration distributions,
# baseline productivity, the risk register, then the risk network and its
# effects), so adding a risk network leaves every earlier draw unchanged for a
# given seed.
sra_draw <- function(x, num_sims) {
  m <- num_sims
  a <- x$activities
  D <- matrix(a$duration, m, nrow(a), byrow = TRUE)

  # Duration distributions, correlated through a Gaussian copula when a
  # correlation matrix is supplied (as in mcs()).
  nd <- length(x$dist_idx)
  if (nd > 0) {
    if (is.null(x$cor_mat)) {
      u <- matrix(stats::runif(m * nd), m, nd)
    } else {
      z <- matrix(stats::rnorm(m * nd), m, nd)
      u <- stats::pnorm(z %*% chol(x$cor_mat))
    }
    for (k in seq_len(nd)) {
      D[, x$dist_idx[k]] <- pra_qdist(x$duration_dists[[k]], u[, k])
    }
  }

  # Baseline productivity of each resource.
  P <- matrix(1, m, nrow(x$resources))
  for (nm in names(x$productivity_dists)) {
    r <- match(nm, x$resources$id)
    P[, r] <- pra_qdist(x$productivity_dists[[nm]], stats::runif(m))
  }

  # Discrete risk events: one occurrence draw and one impact draw per risk per
  # iteration.
  risks <- lapply(x$risks, function(rk) {
    occ <- stats::runif(m) < rk$prob
    list(
      occ = occ,
      impact = if (!is.null(rk$impact)) pra_qdist(rk$impact, stats::runif(m)),
      cost = if (!is.null(rk$cost_impact)) pra_qdist(rk$cost_impact, stats::runif(m))
    )
  })

  net <- if (!is.null(x$risk_net)) prob_net_noise(x$risk_net, m)
  magnitude <- lapply(if (is.null(net)) list() else x$risk_effects, function(e) {
    if (!identical(e$magnitude, "node")) pra_qdist(e$magnitude, stats::runif(m))
  })
  list(m = m, D = D, P = P, risks = risks, net = net, magnitude = magnitude)
}


# Internal: turn the draws from sra_draw() into an iterations x activities
# duration matrix, together with the per-iteration risk occurrences, risk costs,
# risk-network values and resource multipliers. `do` is an intervention from
# sra_check_do(): risks and network nodes forced to a value.
sra_realize <- function(draws, x, do = NULL) {
  a <- x$activities
  n <- nrow(a)
  m <- draws$m
  D <- draws$D
  P <- draws$P
  nr <- nrow(x$resources)

  # Time impacts are added after productivity effects below.
  K <- length(x$risks)
  occ <- matrix(FALSE, m, K)
  rcost <- matrix(0, m, K)
  added <- matrix(0, m, n)
  for (k in seq_len(K)) {
    rk <- draws$risks[[k]]
    forced <- do$risks[[x$risks[[k]]$id]]
    occ[, k] <- if (is.null(forced)) rk$occ else rep(forced == 1, m)
    if (!is.null(rk$impact)) {
      imp <- occ[, k] * rk$impact
      for (j in x$risks[[k]]$act_idx) added[, j] <- added[, j] + imp
    }
    if (!is.null(rk$cost)) rcost[, k] <- occ[, k] * rk$cost
  }

  # Risk network: resolve the nodes jointly, then turn each effect into a
  # per-iteration multiplier on its resources' productivity (Q) or rate (Rm).
  Q <- matrix(1, m, nr)
  Rm <- matrix(1, m, nr)
  net <- NULL
  if (!is.null(x$risk_net)) {
    net <- as.data.frame(prob_net_eval(x$risk_net, draws$net, do$nodes))
    names(net) <- as.character(x$risk_net$nodes$id)
    for (k in seq_along(x$risk_effects)) {
      e <- x$risk_effects[[k]]
      v <- net[[e$node_idx]]
      if (identical(e$magnitude, "node")) {
        mult <- v
        if (anyNA(mult)) {
          stop(paste0("risk_effects[[", k, "]] node '", e$node, "' produced NA values"))
        }
        if (e$effect == "productivity" && any(mult <= 0)) {
          stop(paste0(
            "risk_effects[[", k, "]] uses node '", e$node, "' as a productivity ",
            "multiplier, but it produced non-positive values"
          ))
        }
        if (e$effect == "rate" && any(mult < 0)) {
          stop(paste0(
            "risk_effects[[", k, "]] uses node '", e$node, "' as a rate ",
            "multiplier, but it produced negative values"
          ))
        }
      } else {
        mult <- ifelse(!is.na(v) & v != 0, draws$magnitude[[k]], 1)
      }
      for (r in e$res_idx) {
        if (e$effect == "productivity") {
          Q[, r] <- Q[, r] * mult
        } else {
          Rm[, r] <- Rm[, r] * mult
        }
      }
    }
  }

  # Resource-driven durations from work, units, baseline productivity and risk
  # multipliers.
  for (j in which(a$driver == "resource")) {
    d <- numeric(m)
    for (r in which(!is.na(x$work[j, ]))) {
      d <- pmax(d, x$work[j, r] / (x$units[j, r] * P[, r] * Q[, r]))
    }
    D[, j] <- d
  }
  # Every other activity is slowed by the most affected of its resources.
  if (!is.null(x$risk_net) && nr > 0) {
    for (j in which(a$driver != "resource")) {
      used <- which(x$units[j, ] > 0)
      if (length(used) == 0) next
      slow <- Q[, used[1]]
      for (r in used[-1]) slow <- pmin(slow, Q[, r])
      D[, j] <- D[, j] / slow
    }
  }

  eff <- sched_progress_durations(D, x, added)
  list(D = eff$D, past = eff$past, occ = occ, rcost = rcost, net = net, Q = Q, Rm = Rm)
}


# Internal: iterations x activities cost matrix. Each activity costs its
# duration times its resources' rates, scaled by that iteration's rate
# multipliers, plus its fixed cost and its share of any risk cost. Work already
# done is priced at planned rates, and a risk's cost falls on the activities it
# can still affect.
sra_activity_cost <- function(smp, x) {
  m <- nrow(smp$D)
  a <- x$activities
  rate_it <- smp$Rm * matrix(x$resources$rate, m, nrow(x$resources), byrow = TRUE)
  A <- smp$D * (rate_it %*% t(x$units)) +
    matrix(a$fixed_cost, m, nrow(a), byrow = TRUE)
  if (!is.null(smp$past)) {
    planned <- matrix(x$resources$rate, m, nrow(x$resources), byrow = TRUE)
    A <- A + smp$past * ((planned - rate_it) %*% t(x$units))
  }
  for (k in seq_along(x$risks)) {
    idx <- x$risks[[k]]$act_idx
    idx <- idx[!x$engine$complete[idx]]
    if (length(idx) == 0) next
    share <- smp$rcost[, k] / length(idx)
    for (j in idx) A[, j] <- A[, j] + share
  }
  A
}


# Internal: project finish and cost of the same draws under intervention `do`.
# Skips the passes that only criticality needs.
sra_totals <- function(draws, x, level, do = NULL) {
  smp <- sra_realize(draws, x, do)
  run <- if (level) sched_run(smp$D, x, level = TRUE) else sched_forward(smp$D, x)
  list(finish = run$finish, cost = rowSums(sra_activity_cost(smp, x)))
}


# Internal: drop in P80 finish and P80 cost when each of `ids` is prevented,
# as a matrix with one row per id. `slot` says whether the ids are register
# `risks` or network `nodes`; `skip` marks ids that cannot be prevented.
sra_effects <- function(draws, x, level, ids, slot, finish, cost,
                        skip = rep(FALSE, length(ids))) {
  out <- matrix(NA_real_, length(ids), 2, dimnames = list(NULL, c("finish", "cost")))
  p80 <- function(v) stats::quantile(v, 0.80, names = FALSE)
  for (k in which(!skip)) {
    do <- list()
    do[[slot]] <- stats::setNames(list(0), ids[k])
    alt <- sra_totals(draws, x, level, do)
    out[k, ] <- c(p80(finish) - p80(alt$finish), p80(cost) - p80(alt$cost))
  }
  out
}


#' Measures Reported by a Schedule Risk Analysis.
#'
#' Definitions of the columns in `activity_stats`, `risk_stats` and
#' `risk_net_stats`, returned by [sra()].
#'
#' @details
#' **Activity measures.**
#' * *Criticality index*: the proportion of iterations in which the activity
#'   is critical (zero total float, or on the driving path when leveled).
#' * *Duration sensitivity*: Spearman rank correlation between the activity's
#'   sampled duration and the project finish.
#' * *Cruciality index*: criticality index times duration sensitivity
#'   (Williams, 1992), which ranks activities by how much they actually move
#'   the finish date.
#' * *Schedule sensitivity index (SSI)*: criticality index times the ratio of
#'   the activity's duration standard deviation to the project finish standard
#'   deviation (PMI, 2009).
#'
#' Measures based on duration spread are `NA` for activities whose duration
#' never varies.
#'
#' **Risk measures.** Each risk's *effect* is how far the P80 finish and P80 cost
#' fall when that risk is prevented and everything else is left as drawn, which is
#' what a response that eliminates the risk is worth (see [sra_intervene()]). Risks
#' are ranked by it. The *conditional impact* is the mean finish (or cost) in
#' iterations where the risk occurred minus the mean where it did not; it is `NA`
#' when the risk always or never occurred. The two differ for risks that share a
#' cause: the conditional impact credits a risk with the effects of others that
#' tend to occur alongside it. Effects reschedule the project once per risk, so with
#' `level = TRUE` they are computed only when `importance = TRUE`, and risks are
#' otherwise ranked by conditional impact.
#'
#' **Risk networks.** When the schedule has a `risk_net` (see
#' [project_schedule()]), its nodes are sampled jointly with [prob_net_sim()]
#' in every iteration, so risks that share a root cause occur together, and
#' their `risk_effects` scale the productivity and cost rates of the resources
#' they name. A root cause's effect includes every risk it drives. Only event
#' nodes (0 or 1) have effects, since a severity has no natural "prevented" value;
#' use [sra_intervene()] to set one.
#'
#' @references
#' Williams, Terry M. Criticality in stochastic networks. Journal of the
#' Operational Research Society 43.4 (1992): 353-357.
#'
#' Project Management Institute. Practice Standard for Project Risk
#' Management. Newtown Square, PA: PMI, 2009.
#'
#' Vanhoucke, Mario. Measuring time: Improving project performance using
#' earned value management. Springer, 2009.
#' @seealso [sra()], and [sra_intervene()] to test a response to a risk. The book
#'   chapter [Schedule Risk Analysis](https://paulgovan.github.io/PRA/book/ch-schedule.html)
#'   works through an example.
#' @name sra_measures
NULL


#' Schedule Risk Analysis.
#'
#' Monte Carlo schedule risk analysis of a resource-loaded project schedule.
#' Each iteration samples activity durations (from their distributions, or
#' from work and sampled resource productivity), samples which discrete risk
#' events occur and their impacts, and reschedules the network with the
#' critical path method (optionally resource-leveled; see [cpm()]). The
#' result describes the distribution of project finish and cost, how often
#' and how strongly each activity drives the finish, the impact of each risk,
#' and the uncertainty in the cost S-curve and resource usage over time.
#'
#' @details
#' **Measures.** See [sra_measures] for how the activity and risk measures are
#' defined.
#'
#' **Merge bias.** Where paths converge, the mean simulated finish usually exceeds
#' the deterministic finish even when every duration is symmetric, because the
#' longest of several uncertain paths sets the date. Summing durations with [mcs()]
#' misses this.
#'
#' **Time-phasing.** Each activity's cost (resource cost, fixed cost and its
#' share of risk costs) is spread linearly over its scheduled dates. Resource
#' usage is the sum of assigned units over the activities running at each
#' time. Both are evaluated on `grid_n` points from zero to the latest
#' simulated finish and summarized by their mean and P10, P50 and P90.
#'
#' **Performance.** Without leveling, the critical path passes are vectorized
#' across iterations and are fast. Leveling schedules every iteration
#' separately with a serial schedule-generation scheme whose cost grows with
#' the square of the number of activities, so large leveled models may need
#' fewer iterations.
#'
#' The returned object carries `total_distribution`, so [contingency()]
#' applies directly to schedule contingency. Finish and cost are simulated
#' together, so [joint_confidence()] gives the probability of meeting both a
#' date and a budget.
#'
#' @param x A `"pra_schedule"` object from [project_schedule()].
#' @param num_sims Number of Monte Carlo iterations. Default 10000.
#' @param level Logical. Resource-level each iteration. Default `FALSE`.
#' @param keep_samples Logical. Keep the per-iteration duration, start,
#'   finish, criticality and risk-occurrence matrices. Default `FALSE`.
#' @param grid_n Number of time points for the cost S-curve and resource
#'   profiles. Default 100.
#' @param importance Logical. Compute the effect of preventing each risk by
#'   rescheduling without it. Defaults to `TRUE` unless `level = TRUE`, where it
#'   multiplies the run time by the number of risks.
#' @return An S3 object of class `"sra"`, a list with:
#' \describe{
#'   \item{total_distribution}{Simulated project finish, one per iteration.}
#'   \item{total_mean, total_sd}{Mean and standard deviation of the finish.}
#'   \item{percentiles}{P10, P50, P80 and P90 of the finish.}
#'   \item{cost_distribution}{Simulated project cost, one per iteration.}
#'   \item{cost_percentiles}{P10, P50, P80 and P90 of the cost.}
#'   \item{deterministic}{The [cpm()] result on baseline durations.}
#'   \item{prob_deterministic}{Probability of finishing no later than the
#'     deterministic finish.}
#'   \item{activity_stats}{Data frame of per-activity results: deterministic
#'     start and finish, mean and standard deviation of duration, mean and
#'     P10/P50/P90 start and finish, criticality index, duration sensitivity,
#'     cruciality and SSI, and, when any activity has a deadline,
#'     `prob_deadline`, the probability of meeting it.}
#'   \item{risk_stats}{Data frame of per-risk results: probability, simulated
#'     occurrence rate, `finish_effect` and `cost_effect` (drop in P80 when the
#'     risk is prevented; `NA` when `importance = FALSE`),
#'     `conditional_finish_impact`, `conditional_cost_impact` and rank. Zero rows
#'     when there are no risks.}
#'   \item{risk_net_stats}{When the schedule has a `risk_net`, a data frame
#'     with one row per network node: `kind` (`"event"` for nodes whose draws
#'     are all 0 or 1, otherwise `"continuous"`), `occurrence` and `mean` of
#'     its draws, the same effect and conditional impact columns (events only),
#'     `finish_sensitivity` and `cost_sensitivity` (Spearman correlation of the
#'     node with finish and cost) and `rank`. `NULL` without a risk network.}
#'   \item{time_grid}{Time points used for the curves below.}
#'   \item{cost_curve}{Data frame of cumulative cost over `time_grid`:
#'     `mean`, `p10`, `p50`, `p90`.}
#'   \item{resource_profile}{Named list, one data frame per resource, of
#'     usage over `time_grid` (`mean`, `p10`, `p50`, `p90`) with a `capacity`
#'     attribute.}
#'   \item{samples}{When `keep_samples = TRUE`, a list of iteration x activity
#'     matrices `duration`, `start`, `finish`, `critical`, the iteration x
#'     risk matrix `risk_occurred`, the risk-network draws `risk_net` (a data
#'     frame, or `NULL`), and the iteration x resource matrices
#'     `productivity_multiplier` and `rate_multiplier`; otherwise `NULL`.}
#'   \item{leveled, num_sims, project}{Settings and the input schedule.}
#' }
#' Objects of this class have [print.sra()], [summary.sra()] and [plot.sra()]
#' methods.
#' @references
#' Williams, Terry M. Criticality in stochastic networks. Journal of the
#' Operational Research Society 43.4 (1992): 353-357.
#'
#' Project Management Institute. Practice Standard for Project Risk
#' Management. Newtown Square, PA: PMI, 2009.
#'
#' Vanhoucke, Mario. Measuring time: Improving project performance using
#' earned value management. Springer, 2009.
#' @srrstats {G1.0} *Software lists primary references from published academic literature.*
#' @srrstats {G1.4} *Software uses roxygen2 to document all functions.*
#' @srrstats {G2.0} *Asserts that num_sims, level, keep_samples and grid_n are single values.*
#' @srrstats {G2.1} *Asserts the types of all inputs.*
#' @srrstats {G2.2} *Prohibits multivariate input to univariate parameters.*
#' @srrstats {G2.4a} *Uses as.integer() for integer comparison of num_sims and grid_n.*
#' @srrstats {G2.13} *Implements checks for NA values in num_sims.*
#' @srrstats {G2.15} *Implements checks for NaN values in num_sims.*
#' @srrstats {G2.16} *Implements checks for Inf values in num_sims.*
#' @srrstats {G3.1} *Correlation among durations is user-controlled via the schedule's cor_mat.*
#' @srrstats {G5.2a} *Each error message produced by stop() is unique.*
#' @seealso [sra_measures] for definitions; [contingency()] and [joint_confidence()] to
#'   use the result; [sra_intervene()] to compare risk responses; [cpm()] for the
#'   deterministic schedule.
#' @examples
#' activities <- data.frame(id = c("A", "B", "C", "D"), duration = c(3, 5, 4, 2))
#' links <- data.frame(
#'   source = c("A", "A", "B", "C"),
#'   target = c("B", "C", "D", "D")
#' )
#' duration_dists <- list(
#'   B = list(type = "triangular", a = 4, b = 5, c = 9),
#'   C = list(type = "triangular", a = 3, b = 4, c = 8)
#' )
#' risks <- list(list(
#'   id = "Rework", prob = 0.2, activities = "D",
#'   impact = list(type = "uniform", min = 1, max = 2)
#' ))
#' proj <- project_schedule(activities, links,
#'   duration_dists = duration_dists, risks = risks
#' )
#' set.seed(42)
#' res <- sra(proj, num_sims = 2000)
#' res
#' res$activity_stats[, c("id", "criticality", "cruciality")]
#' contingency(res, phigh = 0.8, pbase = 0.5)
#'
#' # A supply-chain root cause drives a labor shortage that slows the crew on
#' # both B and C, so one risk delays two activities through a resource.
#' net <- prob_net(
#'   data.frame(id = c("SupplyChain", "Shortage")),
#'   data.frame(source = "SupplyChain", target = "Shortage"),
#'   list(
#'     SupplyChain = list(type = "discrete", values = c(1, 0), probs = c(0.3, 0.7)),
#'     Shortage = list(
#'       type = "conditional", condition = "SupplyChain",
#'       true_dist = list(type = "discrete", values = c(1, 0), probs = c(0.8, 0.2)),
#'       false_dist = list(type = "discrete", values = c(1, 0), probs = c(0.1, 0.9))
#'     )
#'   )
#' )
#' proj_net <- project_schedule(activities, links,
#'   duration_dists = duration_dists,
#'   resources = data.frame(id = "crew", rate = 500),
#'   assignments = data.frame(activity = c("B", "C"), resource = "crew", units = 1),
#'   risk_net = net,
#'   risk_effects = list(
#'     list(node = "Shortage", resources = "crew", effect = "productivity",
#'          magnitude = list(type = "triangular", a = 0.6, b = 0.8, c = 0.9)),
#'     list(node = "SupplyChain", resources = "crew", effect = "rate",
#'          magnitude = list(type = "uniform", min = 1.1, max = 1.3))
#'   )
#' )
#' res_net <- sra(proj_net, num_sims = 2000)
#' res_net$risk_net_stats
#' @export
sra <- function(x, num_sims = 10000, level = FALSE, keep_samples = FALSE,
                grid_n = 100, importance = !level) {
  check_schedule(x)
  num_sims <- check_num_sims(num_sims)
  check_flag(level, "level")
  check_flag(importance, "importance")
  check_flag(keep_samples, "keep_samples")
  if (!is.numeric(grid_n) || length(grid_n) != 1 || is.na(grid_n) ||
      is.infinite(grid_n) || grid_n < 2 || grid_n != as.integer(grid_n)) {
    stop("grid_n must be a single integer of at least 2")
  }

  a <- x$activities
  n <- nrow(a)
  if (level && n * num_sims > 2e6) {
    message(
      "Resource leveling schedules each of the ", num_sims, " iterations ",
      "separately; consider fewer iterations if this is slow."
    )
  }

  draws <- sra_draw(x, num_sims)
  smp <- sra_realize(draws, x)
  D <- smp$D
  run <- sched_run(D, x, level = level)
  finish <- run$finish
  crit <- run$critical

  A <- sra_activity_cost(smp, x)
  cost <- rowSums(A)

  # ---- Activity measures ----
  sd_T <- stats::sd(finish)
  ci <- colMeans(crit)
  sens <- vapply(seq_len(n), function(j) safe_spearman(D[, j], finish), numeric(1))
  sd_d <- apply(D, 2, stats::sd)
  q3 <- function(M, p) apply(M, 2, stats::quantile, probs = p, names = FALSE)
  det <- cpm(x, level = level)
  activity_stats <- data.frame(
    id = a$id, name = a$name,
    det_start = det$activities$ES, det_finish = det$activities$EF,
    mean_duration = colMeans(D), sd_duration = sd_d,
    mean_start = colMeans(run$ES),
    start_p10 = q3(run$ES, 0.10), start_p50 = q3(run$ES, 0.50),
    start_p90 = q3(run$ES, 0.90),
    mean_finish = colMeans(run$EF),
    finish_p10 = q3(run$EF, 0.10), finish_p50 = q3(run$EF, 0.50),
    finish_p90 = q3(run$EF, 0.90),
    criticality = ci,
    sensitivity = sens,
    cruciality = ci * sens,
    ssi = if (sd_T > 0) ci * sd_d / sd_T else rep(NA_real_, n),
    stringsAsFactors = FALSE
  )
  activity_stats$ssi[sd_d == 0] <- NA_real_
  if (any(!is.na(a$deadline))) {
    activity_stats$prob_deadline <- vapply(seq_len(n), function(j) {
      mean(run$EF[, j] <= a$deadline[j] + sched_tol(a$deadline[j]))
    }, numeric(1))
  }

  # ---- Risk measures ----
  risk_ids <- vapply(x$risks, `[[`, character(1), "id")
  risk_stats <- data.frame(
    id = risk_ids,
    prob = vapply(x$risks, `[[`, numeric(1), "prob"),
    occurrence = colMeans(smp$occ),
    finish_effect = rep(NA_real_, length(risk_ids)),
    cost_effect = rep(NA_real_, length(risk_ids)),
    conditional_finish_impact = apply(smp$occ, 2, diff_mean, v = finish),
    conditional_cost_impact = apply(smp$occ, 2, diff_mean, v = cost),
    stringsAsFactors = FALSE
  )
  if (importance && length(risk_ids) > 0) {
    risk_stats[c("finish_effect", "cost_effect")] <-
      sra_effects(draws, x, level, risk_ids, "risks", finish, cost)
  }
  risk_stats$rank <- sra_risk_rank(risk_stats)

  risk_net_stats <- if (!is.null(smp$net)) {
    event <- vapply(smp$net, sra_is_event, logical(1))
    sra_net_stats(smp$net, finish, cost, effect = sra_effects(
      draws, x, level, names(smp$net), "nodes", finish, cost,
      skip = !(importance & event)
    ))
  }

  # ---- Time-phased curves ----
  grid <- seq(0, max(finish, sched_tol(0)), length.out = grid_n)
  cost_curve <- sched_band(sched_cumulative(A, run$ES, run$EF, grid), grid)
  resource_profile <- list()
  for (r in seq_len(nrow(x$resources))) {
    band <- sched_band(sched_usage(x$units[, r], run$ES, run$EF, grid), grid)
    attr(band, "capacity") <- x$resources$capacity[r]
    resource_profile[[x$resources$id[r]]] <- band
  }

  probs <- c(0.10, 0.50, 0.80, 0.90)
  result <- list(
    total_distribution = finish,
    total_mean = mean(finish),
    total_sd = sd_T,
    percentiles = stats::quantile(finish, probs = probs),
    cost_distribution = cost,
    cost_percentiles = stats::quantile(cost, probs = probs),
    deterministic = det,
    prob_deterministic = mean(finish <= det$finish + sched_tol(det$finish)),
    activity_stats = activity_stats,
    risk_stats = risk_stats,
    risk_net_stats = risk_net_stats,
    time_grid = grid,
    cost_curve = cost_curve,
    resource_profile = resource_profile,
    samples = if (keep_samples) {
      list(
        duration = D, start = run$ES, finish = run$EF, critical = crit,
        risk_occurred = smp$occ, risk_net = smp$net,
        productivity_multiplier = smp$Q, rate_multiplier = smp$Rm
      )
    },
    leveled = level,
    num_sims = num_sims,
    project = x
  )
  class(result) <- "sra"
  result
}


# Internal: costs as named text with thousands separators, for print methods.
sra_format_cost <- function(cost, digits) {
  out <- format(signif(cost, digits), big.mark = ",", scientific = FALSE, trim = TRUE)
  stats::setNames(out, names(cost))
}


#' Print schedule risk analysis results.
#'
#' @param x An object of class `"sra"`.
#' @param ... Additional arguments (not used).
#' @return Invisibly returns `x`.
#' @examples
#' proj <- project_schedule(
#'   data.frame(id = c("A", "B"), duration = c(2, 3)),
#'   data.frame(source = "A", target = "B"),
#'   duration_dists = list(B = list(type = "triangular", a = 2, b = 3, c = 6))
#' )
#' print(sra(proj, num_sims = 500))
#' @export
#' @method print sra
print.sra <- function(x, ...) {
  tu <- x$project$time_unit
  cat("Schedule Risk Analysis", if (x$leveled) "(resource-leveled)", "\n")
  cat("Iterations:", format(x$num_sims, big.mark = ",", scientific = FALSE), "\n")
  cat("Deterministic finish:", format(signif(x$deterministic$finish, 4), scientific = FALSE), tu,
      sched_date_note(x$deterministic$finish, x$project),
      sprintf("(P%.0f)", 100 * x$prob_deterministic), "\n")
  cat("Mean finish:", format(signif(x$total_mean, 4), scientific = FALSE), tu,
      "  SD:", format(signif(x$total_sd, 4), scientific = FALSE), "\n")
  cat("Finish percentiles:\n")
  print(signif(x$percentiles, 4))
  if (sched_is_dated(x$project)) {
    d <- sched_date_label(x$percentiles, x$project)
    cat("Finish by date: P50 ", d[2], ", P80 ", d[3], ", P90 ", d[4], "\n", sep = "")
  }
  if (any(x$cost_distribution != 0)) {
    cat("Cost percentiles:\n")
    print(sra_format_cost(x$cost_percentiles, 4), quote = FALSE)
  }
  top <- x$activity_stats[order(-x$activity_stats$criticality), ]
  top <- top[top$criticality > 0, c("id", "criticality", "cruciality")]
  top <- top[seq_len(min(5, nrow(top))), , drop = FALSE]
  if (nrow(top) > 0) {
    cat("Most critical activities:\n")
    top[-1] <- lapply(top[-1], round, 3)
    print(top, row.names = FALSE)
  }
  invisible(x)
}


#' Summarize schedule risk analysis results.
#'
#' @param object An object of class `"sra"`.
#' @param ... Additional arguments (not used).
#' @return An object of class `"summary.sra"`, a list with the finish and cost
#'   distribution summaries (mean, standard deviation, coefficient of
#'   variation and P5-P95 percentiles), the deterministic finish and cost and
#'   the probability of meeting each and both (see [joint_confidence()]), the activity table ordered by
#'   cruciality, the risk table ordered by rank, and the risk-network node
#'   table ordered by rank (`NULL` without a risk network).
#' @examples
#' proj <- project_schedule(
#'   data.frame(id = c("A", "B"), duration = c(2, 3)),
#'   data.frame(source = "A", target = "B"),
#'   duration_dists = list(B = list(type = "triangular", a = 2, b = 3, c = 6))
#' )
#' summary(sra(proj, num_sims = 500))
#' @export
#' @method summary sra
summary.sra <- function(object, ...) {
  probs <- c(0.05, 0.10, 0.25, 0.50, 0.75, 0.80, 0.90, 0.95)
  dsum <- function(v) {
    m <- mean(v)
    list(
      mean = m, sd = stats::sd(v),
      cv = if (m != 0) stats::sd(v) / m else NA_real_,
      percentiles = stats::quantile(v, probs = probs)
    )
  }
  act <- object$activity_stats
  ord <- order(-ifelse(is.na(act$cruciality), -Inf, act$cruciality), -act$criticality)
  result <- list(
    num_sims = object$num_sims,
    leveled = object$leveled,
    finish = dsum(object$total_distribution),
    cost = dsum(object$cost_distribution),
    deterministic_finish = object$deterministic$finish,
    deterministic_cost = object$deterministic$cost,
    prob_deterministic = object$prob_deterministic,
    prob_deterministic_cost = mean(object$cost_distribution <=
      object$deterministic$cost + sched_tol(object$deterministic$cost)),
    prob_deterministic_joint = mean(
      object$total_distribution <= object$deterministic$finish +
        sched_tol(object$deterministic$finish) &
      object$cost_distribution <= object$deterministic$cost +
        sched_tol(object$deterministic$cost)
    ),
    activities = act[ord, c("id", "mean_duration", "mean_finish", "finish_p90",
                            "criticality", "sensitivity", "cruciality", "ssi",
                            if ("prob_deadline" %in% names(act)) "prob_deadline")],
    risks = object$risk_stats[order(object$risk_stats$rank), ],
    risk_net = if (!is.null(object$risk_net_stats)) {
      object$risk_net_stats[order(object$risk_net_stats$rank), ]
    },
    time_unit = object$project$time_unit
  )
  class(result) <- "summary.sra"
  result
}


#' Print a schedule risk analysis summary.
#'
#' @param x An object of class `"summary.sra"`.
#' @param ... Additional arguments (not used).
#' @return Invisibly returns `x`.
#' @examples
#' proj <- project_schedule(
#'   data.frame(id = c("A", "B"), duration = c(2, 3)),
#'   data.frame(source = "A", target = "B"),
#'   duration_dists = list(B = list(type = "triangular", a = 2, b = 3, c = 6))
#' )
#' print(summary(sra(proj, num_sims = 500)))
#' @export
#' @method print summary.sra
print.summary.sra <- function(x, ...) {
  tu <- x$time_unit
  cat("Schedule Risk Analysis Summary", if (x$leveled) "(resource-leveled)", "\n")
  cat("------------------------------\n")
  cat("Iterations:", format(x$num_sims, big.mark = ",", scientific = FALSE), "\n\n")
  cat("Finish (", tu, ")\n", sep = "")
  cat("  Deterministic:", format(signif(x$deterministic_finish, 4), scientific = FALSE),
      sprintf(" (probability of meeting it: %.1f%%)", 100 * x$prob_deterministic), "\n")
  cat("  Mean:", format(signif(x$finish$mean, 4), scientific = FALSE), "  SD:",
      format(signif(x$finish$sd, 4), scientific = FALSE),
      "  CV:", format(round(x$finish$cv, 4)), "\n")
  print(signif(x$finish$percentiles, 4))
  if (x$cost$mean != 0 || x$deterministic_cost != 0) {
    cat("\nCost\n")
    cat("  Deterministic:", format(signif(x$deterministic_cost, 6), big.mark = ",", scientific = FALSE),
        sprintf(" (probability of meeting it: %.1f%%)", 100 * x$prob_deterministic_cost), "\n")
    cat("  Mean:", format(signif(x$cost$mean, 6), big.mark = ",", scientific = FALSE),
        "  SD:", format(signif(x$cost$sd, 6), big.mark = ",", scientific = FALSE), "\n")
    print(sra_format_cost(x$cost$percentiles, 6), quote = FALSE)
    cat(sprintf("\nProbability of meeting both deterministic finish and cost: %.1f%%\n",
                100 * x$prob_deterministic_joint))
  }
  cat("\nActivities (by cruciality)\n")
  act <- x$activities
  num <- vapply(act, is.numeric, logical(1))
  act[num] <- lapply(act[num], round, 3)
  print(act, row.names = FALSE)
  if (nrow(x$risks) > 0) {
    cat("\nRisk events (by finish effect or impact)\n")
    rk <- x$risks
    num <- vapply(rk, is.numeric, logical(1))
    rk[num] <- lapply(rk[num], signif, 4)
    print(rk, row.names = FALSE)
  }
  if (!is.null(x$risk_net)) {
    cat("\nRisk network nodes (by finish effect or impact)\n")
    rn <- x$risk_net
    num <- vapply(rn, is.numeric, logical(1))
    rn[num] <- lapply(rn[num], signif, 4)
    print(rn, row.names = FALSE)
  }
  invisible(x)
}
