# Internal: validate a numeric input column or vector. `label` names the input
# in every message, so messages stay unique across inputs. `bound` is "any",
# "nonneg" or "pos".
check_num_input <- function(v, label, allow_na = FALSE, bound = "any") {
  if (!is.numeric(v)) {
    stop(paste(label, "must be numeric"))
  }
  if (any(is.nan(v))) {
    stop(paste(label, "must not be NaN"))
  }
  if (!allow_na && anyNA(v)) {
    stop(paste(label, "must not be NA"))
  }
  if (any(is.infinite(v))) {
    stop(paste(label, "must not be infinite"))
  }
  w <- v[!is.na(v)]
  if (bound == "nonneg" && any(w < 0)) {
    stop(paste(label, "must be non-negative"))
  }
  if (bound == "pos" && any(w <= 0)) {
    stop(paste(label, "must be positive"))
  }
  invisible(TRUE)
}


# Internal: validate the ids of a data frame's id column.
check_ids <- function(ids, label) {
  if (anyNA(ids)) {
    stop(paste(label, "ids must not be NA"))
  }
  ids <- as.character(ids)
  if (any(ids == "")) {
    stop(paste(label, "ids must not be empty strings"))
  }
  if (anyDuplicated(ids)) {
    stop(paste(
      label, "ids must be unique. Duplicated:",
      paste(unique(ids[duplicated(ids)]), collapse = ", ")
    ))
  }
  ids
}


# Internal: the deterministic (baseline) value of a duration distribution: the
# mode for triangular and PERT, the median for lognormal, the mean otherwise.
dist_baseline <- function(dist) {
  switch(dist$type,
    triangular = dist$b,
    pert = dist$b,
    lognormal = exp(dist$meanlog),
    normal = dist$mean,
    uniform = (dist$min + dist$max) / 2
  )
}


#' Risk Effect Format.
#'
#' How the nodes of a risk network change the productivity and cost rates of
#' resources. This is the format of the `risk_effects` argument of
#' [project_schedule()].
#'
#' @details
#' `risk_effects` is a list of effects. Each effect is a list with:
#' * `node`: a node id in `risk_net`;
#' * `resources`: the resource ids it affects;
#' * `effect`: `"productivity"` (multiplies the resources' productivity, so
#'   a value of 0.8 makes their work take 1 / 0.8 = 1.25 times longer) or
#'   `"rate"` (multiplies their cost rate);
#' * `magnitude`: either a distribution for the multiplier (see
#'   [pra_distributions]), drawn once per iteration and applied whenever the node's
#'   sampled value is non-zero (for a 0/1 risk node, when the risk occurs), or the
#'   string `"node"`, which uses the node's own sampled value as the multiplier in
#'   every iteration (for severity nodes).
#'
#' **Reach.** One effect can name several resources, and every activity assigned to
#' an affected resource feels it, so a single risk can reach many activities.
#' Work-driven activities use the multiplier inside `work / (units * productivity)`;
#' any other activity has its duration divided by the smallest multiplier among its
#' assigned resources.
#'
#' **Combining.** Multipliers from several effects on one resource multiply
#' together. Productivity multipliers must be positive and rate multipliers
#' non-negative.
#'
#' **Baseline.** Effects act for the whole project and are not applied to the
#' deterministic baseline in [cpm()]. They differ from `productivity_dists`, which
#' apply only to work-driven activities, because a duration distribution already
#' includes ordinary productivity variation.
#'
#' @seealso [project_schedule()], which takes these effects, [prob_net()] for the
#'   network, and [sra()] for the results.
#' @examples
#' net <- prob_net(
#'   data.frame(id = "Shortage"),
#'   data.frame(source = character(), target = character()),
#'   list(Shortage = list(type = "discrete", values = c(1, 0), probs = c(0.4, 0.6)))
#' )
#' # A labor shortage slows the crew and raises what it costs
#' effects <- list(
#'   list(
#'     node = "Shortage", resources = "crew", effect = "productivity",
#'     magnitude = list(type = "pert", a = 0.6, b = 0.8, c = 0.95)
#'   ),
#'   list(
#'     node = "Shortage", resources = "crew", effect = "rate",
#'     magnitude = list(type = "uniform", min = 1.1, max = 1.3)
#'   )
#' )
#' proj <- project_schedule(
#'   data.frame(id = c("A", "B"), duration = c(5, 8)),
#'   data.frame(source = "A", target = "B"),
#'   resources = data.frame(id = "crew", rate = 1000),
#'   assignments = data.frame(activity = c("A", "B"), resource = "crew", units = 1),
#'   risk_net = net, risk_effects = effects
#' )
#' set.seed(42)
#' sra(proj, num_sims = 500)$risk_net_stats
#' @name risk_effects
NULL


#' Build a Project Schedule for Critical Path and Schedule Risk Analysis.
#'
#' Assembles and validates a resource-loaded project schedule: activities,
#' precedence links, duration uncertainty, resources with capacities and cost
#' rates, resource assignments, and a register of discrete risk events. The
#' result is the input to [cpm()] (deterministic critical path method) and
#' [sra()] (Monte Carlo schedule risk analysis).
#'
#' @details
#' **Durations.** Every activity needs exactly one duration source:
#' * a fixed `duration` in `activities`;
#' * an entry in `duration_dists` (its `duration`, if also given, is used as
#'   the deterministic baseline; otherwise the baseline is the mode of a
#'   triangular or PERT distribution, the median of a lognormal one, or the mean
#'   of a normal or uniform one);
#' * work assignments (`work` in `assignments`), in which case the activity is
#'   *resource-driven*: its duration is the longest of `work / (units *
#'   productivity)` across its work assignments, with productivity 1 in the
#'   deterministic baseline. A resource-driven activity cannot also have a
#'   duration distribution; uncertainty enters through `productivity_dists`.
#'
#' **Links.** Precedence links use the precedence diagramming method: `FS`
#' (finish-to-start), `SS` (start-to-start), `FF` (finish-to-finish) and `SF`
#' (start-to-finish), each with a `lag` in time units, which may be negative
#' (a lead). Links must form a directed acyclic graph; a cycle is an error
#' that names the activities on it.
#'
#' **Resources.** A resource with a finite `capacity` is capacity-limited and
#' is respected when scheduling with `level = TRUE` in [cpm()] or [sra()]; a
#' capacity of `NA` means unconstrained. `rate` is cost per unit of resource
#' per time unit, so an assignment costs `units * rate * duration`. No single
#' assignment may need more units than its resource's capacity.
#'
#' **Risks.** Each risk is a list with `id`, `prob` (probability of
#' occurring in an iteration), `activities` (ids it affects), `impact` (a
#' distribution of time added to each affected activity's duration when the
#' risk occurs) and optionally `cost_impact` (a distribution of cost added when
#' it occurs, shared equally among the affected activities for time-phasing).
#'
#' **Risk networks.** `risk_net` is a [prob_net()] of root causes and risk
#' events, sampled jointly in every [sra()] iteration so that risks sharing a
#' cause occur together. `risk_effects` says what its nodes do to the resources;
#' see [risk_effects] for the format.
#'
#' **Date constraints.** `start_no_earlier` holds an activity back until the given
#' time, such as a delivery or permit date. `deadline` is the time an activity
#' should be finished by. It never moves the schedule or changes the critical
#' path; [cpm()] reports the margin and [sra()] the probability of meeting it.
#' Both columns take numbers of time units from the start or, for a dated
#' schedule, dates.
#'
#' **Working calendar.** With `workdays` or `holidays`, durations and lags are in
#' working time: one `"days"` unit is a working day and one `"weeks"` unit is as
#' many working days as `workdays` has. The calendar turns that time into dates
#' and does not change durations, float or resource use. A finish date is the last
#' day worked, so five days from a Monday finish on Friday. One calendar applies to
#' the whole project; calendars for individual activities or resources are not
#' supported.
#'
#' **Distributions.** See [pra_distributions] for the types and their parameters.
#' Sampled durations are truncated at zero.
#'
#' @param activities A data frame with one row per activity and columns `id`
#'   (required, unique), `name` (optional label, defaults to `id`), `duration`
#'   (non-negative baseline duration; may be `NA` for activities whose duration
#'   comes from a distribution or work assignments), `fixed_cost`
#'   (optional non-resource cost, default 0), and the optional date constraints
#'   `start_no_earlier` and `deadline` (`NA` for none; see Details).
#' @param links A data frame of precedence links with columns `source` and
#'   `target` (activity ids), and optional `type` (`"FS"`, `"SS"`, `"FF"` or
#'   `"SF"`, case-insensitive, default `"FS"`) and `lag` (default 0). `NULL`
#'   for a schedule without links.
#' @param duration_dists Optional named list of duration distributions, named
#'   by activity id.
#' @param resources Optional data frame with columns `id` (required),
#'   `capacity` (positive units available, `NA` = unconstrained, default `NA`)
#'   and `rate` (non-negative cost per unit per time unit, default 0).
#' @param productivity_dists Optional named list of productivity multiplier
#'   distributions, named by resource id. A draw of 0.8 makes that resource's
#'   work-driven activities take 1 / 0.8 = 1.25 times longer.
#' @param assignments Optional data frame with columns `activity`, `resource`,
#'   `units` (positive units used per time unit while the activity runs) and
#'   optional `work` (positive total work; `NA` for an assignment that does
#'   not drive duration).
#' @param risks Optional list of risk events; see Details.
#' @param risk_net Optional [prob_net()] of root causes and risk events whose
#'   effects reach the schedule through `risk_effects`. Every node must have a
#'   distribution.
#' @param risk_effects Optional list of effects linking `risk_net` nodes to
#'   resources; see [risk_effects].
#' @param cor_mat Optional correlation matrix among the activities in
#'   `duration_dists`, in the order of `names(duration_dists)` or with
#'   matching dimnames. Must be positive definite. Induced by a Gaussian
#'   copula, as in [mcs()].
#' @param start_date Optional project start `Date` (or a string coercible by
#'   [as.Date()]). With a `time_unit` of days or weeks, results are also given as
#'   dates, and dates are accepted wherever a time is.
#' @param time_unit Character label for the time unit, such as `"days"` or
#'   `"weeks"`.
#' @param workdays Optional working days of the week, as names (`"Mon"`) or
#'   numbers from 1 (Monday) to 7. `NULL` works every day. See Details.
#' @param holidays Optional vector of `Date`s, or text such as `"2027-12-25"`,
#'   on which no work is done.
#' @return An S3 object of class `"pra_schedule"`: a list holding the
#'   validated and normalized inputs together with the topological order and
#'   adjacency matrix of the activity network. Objects of this class have
#'   [print.pra_schedule()], [summary.pra_schedule()] and [plot.pra_schedule()]
#'   methods.
#' @references
#' Damnjanovic, Ivan, and Kenneth Reinschmidt. Data analytics for engineering
#' and construction project risk management. Cham, Switzerland: Springer, 2020.
#'
#' Kolisch, Rainer. Serial and parallel resource-constrained project
#' scheduling methods revisited: Theory and computation. European Journal of
#' Operational Research 90.2 (1996): 320-333.
#' @srrstats {G1.0} *Software lists primary references from published academic literature.*
#' @srrstats {G1.4} *Software uses roxygen2 to document all functions.*
#' @srrstats {G2.0} *Implements assertions on lengths of inputs: data frame columns, distribution parameters and correlation matrix dimensions.*
#' @srrstats {G2.0a} *Parameter documentation states the expected input structure.*
#' @srrstats {G2.1} *Implements assertions on types of inputs.*
#' @srrstats {G2.1a} *Parameter documentation states the expected data types.*
#' @srrstats {G2.3a} *Link types are validated against an explicit set of allowed values.*
#' @srrstats {G2.3b} *Link types are matched case-insensitively.*
#' @srrstats {G2.7} *Accepts data frames for tabular inputs.*
#' @srrstats {G2.13} *Implements checks for NA values.*
#' @srrstats {G2.14a} *Errors on missing data with informative messages; NA is accepted only where documented to mean "not supplied".*
#' @srrstats {G2.15} *Implements checks for NaN values.*
#' @srrstats {G2.16} *Implements checks for Inf values.*
#' @srrstats {G3.1} *Correlation among activity durations is user-controlled via cor_mat.*
#' @srrstats {G5.2a} *Each error message produced by stop() is unique.*
#' @seealso [cpm()] and [sra()] to analyze the schedule; [schedule_update()] to
#'   record progress; [pra_distributions] and [risk_effects] for input formats; the guide
#'   [How to add a working calendar and deadlines](https://paulgovan.github.io/PRA/articles/howto-calendar.html).
#' @examples
#' activities <- data.frame(
#'   id = c("A", "B", "C", "D"),
#'   duration = c(3, 5, 4, 2)
#' )
#' links <- data.frame(
#'   source = c("A", "A", "B", "C"),
#'   target = c("B", "C", "D", "D"),
#'   type = c("FS", "SS", "FS", "FF"),
#'   lag = c(0, 1, 0, 1)
#' )
#' duration_dists <- list(
#'   B = list(type = "triangular", a = 4, b = 5, c = 9),
#'   C = list(type = "pert", a = 3, b = 4, c = 7)
#' )
#' resources <- data.frame(id = "crew", capacity = 1, rate = 1000)
#' assignments <- data.frame(
#'   activity = c("B", "C"), resource = "crew", units = 1
#' )
#' risks <- list(
#'   list(
#'     id = "Late permit", prob = 0.3, activities = "A",
#'     impact = list(type = "uniform", min = 1, max = 3)
#'   )
#' )
#' proj <- project_schedule(activities, links,
#'   duration_dists = duration_dists, resources = resources,
#'   assignments = assignments, risks = risks, time_unit = "days"
#' )
#' proj
#' @export
project_schedule <- function(activities, links = NULL, duration_dists = NULL,
                             resources = NULL, productivity_dists = NULL,
                             assignments = NULL, risks = NULL, cor_mat = NULL,
                             start_date = NULL, time_unit = "periods",
                             risk_net = NULL, risk_effects = NULL,
                             workdays = NULL, holidays = NULL) {
  # ---- Activities ----
  if (!is.data.frame(activities) || nrow(activities) == 0) {
    stop("activities must be a non-empty data frame")
  }
  if (!"id" %in% names(activities)) {
    stop("activities must contain an 'id' column")
  }
  ids <- check_ids(activities$id, "activity")
  n <- length(ids)
  act_name <- if ("name" %in% names(activities)) {
    nm <- as.character(activities$name)
    ifelse(is.na(nm) | nm == "", ids, nm)
  } else {
    ids
  }
  duration <- if ("duration" %in% names(activities)) activities$duration else rep(NA_real_, n)
  if (all(is.na(duration))) duration <- as.numeric(duration)
  check_num_input(duration, "activity durations", allow_na = TRUE, bound = "nonneg")
  fixed_cost <- if ("fixed_cost" %in% names(activities)) activities$fixed_cost else rep(0, n)
  check_num_input(fixed_cost, "activity fixed costs", bound = "nonneg")

  # ---- Links ----
  if (is.null(links)) {
    links <- data.frame(source = character(0), target = character(0))
  }
  if (!is.data.frame(links)) {
    stop("links must be a data frame or NULL")
  }
  if (!all(c("source", "target") %in% names(links))) {
    stop("links must contain 'source' and 'target' columns")
  }
  src <- as.character(links$source)
  tgt <- as.character(links$target)
  if (anyNA(src) || anyNA(tgt)) {
    stop("link sources and targets must not be NA")
  }
  unknown <- setdiff(c(src, tgt), ids)
  if (length(unknown) > 0) {
    stop(paste(
      "Every link source and target must be an activity id. Unknown:",
      paste(unique(unknown), collapse = ", ")
    ))
  }
  if (any(src == tgt)) {
    stop("links must not contain self-loops")
  }
  ltype <- if ("type" %in% names(links)) toupper(as.character(links$type)) else rep("FS", length(src))
  if (anyNA(ltype) || !all(ltype %in% c("FS", "SS", "FF", "SF"))) {
    stop("link types must each be one of 'FS', 'SS', 'FF' or 'SF'")
  }
  lag <- if ("lag" %in% names(links)) links$lag else rep(0, length(src))
  if (length(src) > 0) check_num_input(lag, "link lags")
  lag <- as.numeric(lag)
  if (anyDuplicated(paste(src, tgt, ltype))) {
    stop("links must not repeat the same source, target and type")
  }
  from_idx <- match(src, ids)
  to_idx <- match(tgt, ids)
  order <- sched_topo_order(ids, from_idx, to_idx)
  links_n <- data.frame(
    source = src, target = tgt, type = ltype, lag = lag,
    from_idx = from_idx, to_idx = to_idx, stringsAsFactors = FALSE
  )
  pred <- lapply(seq_len(n), function(j) which(to_idx == j))
  succ <- lapply(seq_len(n), function(i) which(from_idx == i))
  adj <- matrix(0, n, n, dimnames = list(ids, ids))
  adj[cbind(from_idx, to_idx)] <- 1

  # ---- Duration distributions ----
  if (!is.null(duration_dists)) {
    if (!is.list(duration_dists) || is.null(names(duration_dists)) ||
        any(names(duration_dists) == "")) {
      stop("duration_dists must be a list named by activity id")
    }
    bad <- setdiff(names(duration_dists), ids)
    if (length(bad) > 0) {
      stop(paste(
        "duration_dists names must be activity ids. Unknown:",
        paste(bad, collapse = ", ")
      ))
    }
    if (anyDuplicated(names(duration_dists))) {
      stop("duration_dists must not name an activity twice")
    }
    for (nm in names(duration_dists)) {
      validate_dist_spec(duration_dists[[nm]], paste0("duration_dists[['", nm, "']]"))
    }
  }
  dist_idx <- match(names(duration_dists), ids)

  # ---- Resources ----
  if (is.null(resources)) {
    resources <- data.frame(id = character(0))
  }
  if (!is.data.frame(resources)) {
    stop("resources must be a data frame or NULL")
  }
  if (!"id" %in% names(resources)) {
    stop("resources must contain an 'id' column")
  }
  rids <- check_ids(resources$id, "resource")
  nr <- length(rids)
  capacity <- if ("capacity" %in% names(resources)) resources$capacity else rep(NA_real_, nr)
  if (all(is.na(capacity))) capacity <- as.numeric(capacity)
  check_num_input(capacity, "resource capacities", allow_na = TRUE, bound = "pos")
  rate <- if ("rate" %in% names(resources)) resources$rate else rep(0, nr)
  check_num_input(rate, "resource rates", bound = "nonneg")
  res_n <- data.frame(
    id = rids, capacity = as.numeric(capacity), rate = as.numeric(rate),
    stringsAsFactors = FALSE
  )

  # ---- Productivity distributions ----
  if (!is.null(productivity_dists)) {
    if (!is.list(productivity_dists) || is.null(names(productivity_dists)) ||
        any(names(productivity_dists) == "")) {
      stop("productivity_dists must be a list named by resource id")
    }
    bad <- setdiff(names(productivity_dists), rids)
    if (length(bad) > 0) {
      stop(paste(
        "productivity_dists names must be resource ids. Unknown:",
        paste(bad, collapse = ", ")
      ))
    }
    for (nm in names(productivity_dists)) {
      what <- paste0("productivity_dists[['", nm, "']]")
      validate_dist_spec(productivity_dists[[nm]], what)
      pd <- productivity_dists[[nm]]
      if (pd$type %in% c("normal", "lognormal")) {
        stop(paste(what, "must use a bounded type (triangular, uniform or pert)"))
      }
      lower <- if (pd$type == "uniform") pd$min else pd$a
      if (lower <= 0) {
        stop(paste(what, "must have a positive minimum"))
      }
    }
  }

  # ---- Assignments ----
  units <- matrix(0, n, nr, dimnames = list(ids, rids))
  work <- matrix(NA_real_, n, nr, dimnames = list(ids, rids))
  if (!is.null(assignments)) {
    if (!is.data.frame(assignments)) {
      stop("assignments must be a data frame or NULL")
    }
    if (!all(c("activity", "resource", "units") %in% names(assignments))) {
      stop("assignments must contain 'activity', 'resource' and 'units' columns")
    }
    a_act <- as.character(assignments$activity)
    a_res <- as.character(assignments$resource)
    if (anyNA(a_act) || anyNA(a_res)) {
      stop("assignment activities and resources must not be NA")
    }
    bad <- setdiff(a_act, ids)
    if (length(bad) > 0) {
      stop(paste(
        "assignment activities must be activity ids. Unknown:",
        paste(unique(bad), collapse = ", ")
      ))
    }
    bad <- setdiff(a_res, rids)
    if (length(bad) > 0) {
      stop(paste(
        "assignment resources must be resource ids. Unknown:",
        paste(unique(bad), collapse = ", ")
      ))
    }
    if (anyDuplicated(paste(a_act, a_res, sep = "\r"))) {
      stop("assignments must not repeat an activity-resource pair")
    }
    check_num_input(assignments$units, "assignment units", bound = "pos")
    a_work <- if ("work" %in% names(assignments)) assignments$work else rep(NA_real_, length(a_act))
    if (all(is.na(a_work))) a_work <- as.numeric(a_work)
    check_num_input(a_work, "assignment work", allow_na = TRUE, bound = "pos")
    cells <- cbind(match(a_act, ids), match(a_res, rids))
    units[cells] <- assignments$units
    work[cells] <- a_work
    over <- !is.na(capacity[cells[, 2]]) & assignments$units > capacity[cells[, 2]]
    if (any(over)) {
      stop(paste(
        "assignment units must not exceed the resource's capacity:",
        paste(a_act[over], a_res[over], sep = "/", collapse = ", ")
      ))
    }
  }

  # ---- Duration source per activity ----
  driven <- rowSums(!is.na(work)) > 0
  has_dist <- seq_len(n) %in% dist_idx
  both <- driven & has_dist
  if (any(both)) {
    stop(paste(
      "Activities cannot have both a duration distribution and work",
      "assignments:", paste(ids[both], collapse = ", ")
    ))
  }
  baseline <- as.numeric(duration)
  for (k in seq_along(dist_idx)) {
    j <- dist_idx[k]
    if (is.na(baseline[j])) baseline[j] <- dist_baseline(duration_dists[[k]])
  }
  for (j in which(driven)) {
    w <- !is.na(work[j, ])
    baseline[j] <- max(work[j, w] / units[j, w])
  }
  if (anyNA(baseline)) {
    stop(paste(
      "Every activity needs a duration, a duration distribution or work",
      "assignments. Missing for:", paste(ids[is.na(baseline)], collapse = ", ")
    ))
  }
  driver <- ifelse(driven, "resource", ifelse(has_dist, "distribution", "fixed"))

  # ---- Risks ----
  risks_n <- list()
  if (!is.null(risks)) {
    if (!is.list(risks)) {
      stop("risks must be a list of risk lists or NULL")
    }
    for (k in seq_along(risks)) {
      r <- risks[[k]]
      lbl <- paste0("risks[[", k, "]]")
      if (!is.list(r)) {
        stop(paste(lbl, "must be a list"))
      }
      rid <- if (is.null(r$id)) paste0("R", k) else r$id
      if (!is.character(rid) || length(rid) != 1 || is.na(rid)) {
        stop(paste(lbl, "id must be a single string"))
      }
      if (is.null(r$prob)) {
        stop(paste(lbl, "must have a 'prob'"))
      }
      if (!is.numeric(r$prob) || length(r$prob) != 1) {
        stop(paste(lbl, "prob must be a single number"))
      }
      if (is.nan(r$prob)) stop(paste(lbl, "prob must not be NaN"))
      if (is.na(r$prob)) stop(paste(lbl, "prob must not be NA"))
      if (r$prob < 0 || r$prob > 1) {
        stop(paste(lbl, "prob must be between 0 and 1"))
      }
      ra <- r$activities
      if (is.null(ra) || length(ra) == 0) {
        stop(paste(lbl, "must name at least one affected activity"))
      }
      ra <- as.character(ra)
      bad <- setdiff(ra, ids)
      if (anyNA(ra) || length(bad) > 0) {
        stop(paste(lbl, "activities must be activity ids. Unknown:", paste(bad, collapse = ", ")))
      }
      if (is.null(r$impact) && is.null(r$cost_impact)) {
        stop(paste(lbl, "must have an 'impact' or a 'cost_impact'"))
      }
      if (!is.null(r$impact)) validate_dist_spec(r$impact, paste(lbl, "impact"))
      if (!is.null(r$cost_impact)) validate_dist_spec(r$cost_impact, paste(lbl, "cost_impact"))
      risks_n[[k]] <- list(
        id = rid, prob = r$prob, activities = ra,
        act_idx = match(ra, ids), impact = r$impact, cost_impact = r$cost_impact
      )
    }
    rid_all <- vapply(risks_n, `[[`, character(1), "id")
    if (anyDuplicated(rid_all)) {
      stop("risk ids must be unique")
    }
  }

  # ---- Risk network and its effects on resources ----
  effects_n <- list()
  if (!is.null(risk_net)) {
    if (!inherits(risk_net, "prob_net")) {
      stop("risk_net must be a prob_net object created by prob_net()")
    }
    net_ids <- as.character(risk_net$nodes$id)
    missing_dist <- setdiff(net_ids, names(risk_net$distributions))
    if (length(missing_dist) > 0) {
      stop(paste(
        "risk_net must give every node a distribution. Missing:",
        paste(missing_dist, collapse = ", ")
      ))
    }
  }
  if (!is.null(risk_effects)) {
    if (is.null(risk_net)) {
      stop("risk_effects requires risk_net")
    }
    if (!is.list(risk_effects) || is.data.frame(risk_effects)) {
      stop("risk_effects must be a list of effect lists or NULL")
    }
    for (k in seq_along(risk_effects)) {
      e <- risk_effects[[k]]
      lbl <- paste0("risk_effects[[", k, "]]")
      if (!is.list(e)) {
        stop(paste(lbl, "must be a list"))
      }
      if (!is.character(e$node) || length(e$node) != 1 || is.na(e$node)) {
        stop(paste(lbl, "node must be a single string"))
      }
      if (!e$node %in% net_ids) {
        stop(paste0(lbl, " node must be a risk_net node. Unknown: ", e$node))
      }
      er <- e$resources
      if (is.null(er) || length(er) == 0) {
        stop(paste(lbl, "must name at least one resource"))
      }
      er <- as.character(er)
      bad <- setdiff(er, rids)
      if (anyNA(er) || length(bad) > 0) {
        stop(paste(lbl, "resources must be resource ids. Unknown:", paste(bad, collapse = ", ")))
      }
      if (!is.character(e$effect) || length(e$effect) != 1 ||
          !e$effect %in% c("productivity", "rate")) {
        stop(paste(lbl, "effect must be 'productivity' or 'rate'"))
      }
      mag <- e$magnitude
      if (is.null(mag)) {
        stop(paste(lbl, "must have a 'magnitude'"))
      }
      if (is.character(mag)) {
        if (!identical(mag, "node")) {
          stop(paste(lbl, "magnitude must be a distribution or the string 'node'"))
        }
      } else {
        what <- paste(lbl, "magnitude")
        validate_dist_spec(mag, what)
        if (mag$type %in% c("normal", "lognormal")) {
          stop(paste(what, "must use a bounded type (triangular, uniform or pert)"))
        }
        lower <- if (mag$type == "uniform") mag$min else mag$a
        if (e$effect == "productivity" && lower <= 0) {
          stop(paste(what, "must have a positive minimum for a productivity effect"))
        }
        if (e$effect == "rate" && lower < 0) {
          stop(paste(what, "must have a non-negative minimum for a rate effect"))
        }
      }
      effects_n[[k]] <- list(
        node = e$node, node_idx = match(e$node, net_ids), resources = er,
        res_idx = match(er, rids), effect = e$effect, magnitude = mag
      )
    }
  }

  # ---- Correlation ----
  if (!is.null(cor_mat)) {
    if (is.null(duration_dists)) {
      stop("cor_mat requires duration_dists")
    }
    validate_cor_mat(cor_mat, length(duration_dists), require_positive_definite = TRUE)
    dn <- dimnames(cor_mat)
    if (!is.null(dn) && !is.null(dn[[1]])) {
      if (!setequal(dn[[1]], names(duration_dists)) ||
          !identical(dn[[1]], dn[[2]])) {
        stop("cor_mat dimnames must match the names of duration_dists")
      }
      cor_mat <- cor_mat[names(duration_dists), names(duration_dists)]
    }
  }

  # ---- Labels ----
  if (!is.null(start_date)) {
    start_date <- tryCatch(as.Date(start_date), error = function(e) NA)
    if (length(start_date) != 1 || is.na(start_date)) {
      stop("start_date must be a single Date")
    }
  }
  if (!is.character(time_unit) || length(time_unit) != 1 || is.na(time_unit)) {
    stop("time_unit must be a single string")
  }

  # ---- Calendar ----
  if (!is.null(workdays)) workdays <- parse_workdays(workdays)
  if (!is.null(holidays)) {
    holidays <- tryCatch(as.Date(holidays), error = function(e) NA)
    if (anyNA(holidays)) {
      stop("holidays must be dates, or text like 2027-12-25")
    }
    if (length(holidays) == 0) holidays <- NULL
  }
  when <- list(start_date = start_date, time_unit = time_unit,
               workdays = workdays, holidays = holidays)
  if (sched_has_calendar(when) && !sched_is_dated(when)) {
    stop("workdays and holidays need a start_date and a time_unit of days or weeks")
  }

  # ---- Constraints ----
  constraint <- function(name, edge) {
    v <- if (name %in% names(activities)) activities[[name]] else rep(NA_real_, n)
    sched_time_column(v, when, paste("activity", name), edge)
  }
  start_no_earlier <- constraint("start_no_earlier", "start")
  deadline <- constraint("deadline", "finish")

  result <- list(
    activities = data.frame(
      id = ids, name = act_name, duration = baseline,
      fixed_cost = as.numeric(fixed_cost), driver = driver,
      start_no_earlier = start_no_earlier, deadline = deadline,
      stringsAsFactors = FALSE
    ),
    links = links_n,
    order = order,
    pred = pred,
    succ = succ,
    adjacency_matrix = adj,
    duration_dists = duration_dists,
    dist_idx = dist_idx,
    resources = res_n,
    productivity_dists = productivity_dists,
    units = units,
    work = work,
    risks = risks_n,
    risk_net = risk_net,
    risk_effects = effects_n,
    cor_mat = cor_mat,
    start_date = start_date,
    time_unit = time_unit,
    workdays = workdays,
    holidays = holidays
  )
  result$engine <- sched_engine(result)
  class(result) <- "pra_schedule"
  result
}


#' Print a project schedule.
#'
#' @param x An object of class `"pra_schedule"`.
#' @param ... Additional arguments (not used).
#' @return Invisibly returns `x`.
#' @examples
#' proj <- project_schedule(
#'   data.frame(id = c("A", "B"), duration = c(2, 3)),
#'   data.frame(source = "A", target = "B")
#' )
#' print(proj)
#' @export
#' @method print pra_schedule
print.pra_schedule <- function(x, ...) {
  a <- x$activities
  cat("Project Schedule\n")
  cat("Activities:", nrow(a), "  Links:", nrow(x$links),
      "  Resources:", nrow(x$resources), "  Risks:", length(x$risks), "\n")
  if (!is.null(x$risk_net)) {
    cat("Risk network:", nrow(x$risk_net$nodes), "nodes,",
        length(x$risk_effects), "resource effects\n")
  }
  cat("Time unit:", x$time_unit)
  if (!is.null(x$start_date)) cat("  Start:", format(x$start_date))
  cat("\n")
  if (sched_has_calendar(x)) {
    days <- if (is.null(x$workdays)) 1:7 else x$workdays
    cat("Working days:",
        paste(c("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun")[days], collapse = " "),
        if (length(x$holidays) > 0) paste0("(", length(x$holidays), " holidays)"), "\n")
  }
  if (!is.null(x$progress)) {
    cat("Status:", format(signif(x$progress$status, 4)), x$time_unit,
        sched_date_note(x$progress$status, x), " Complete:", sum(x$engine$complete),
        "  In progress:", sum(x$engine$started & !x$engine$complete), "\n")
  }
  cat("\n")
  show <- data.frame(
    id = a$id, name = a$name, duration = a$duration, driver = a$driver,
    predecessors = vapply(seq_len(nrow(a)), function(j) {
      l <- x$pred[[j]]
      if (length(l) == 0) return("")
      lk <- x$links[l, ]
      lagtxt <- ifelse(lk$lag == 0, "", sprintf("%+g", lk$lag))
      paste0(lk$source, ifelse(lk$type == "FS" & lk$lag == 0, "", lk$type),
             lagtxt, collapse = ", ")
    }, character(1)),
    stringsAsFactors = FALSE
  )
  if (all(show$name == show$id)) show$name <- NULL
  for (col in c("start_no_earlier", "deadline")) {
    if (any(!is.na(a[[col]]))) show[[col]] <- signif(a[[col]], 4)
  }
  print(show, row.names = FALSE)
  invisible(x)
}


#' Summarize a project schedule.
#'
#' @param object An object of class `"pra_schedule"`.
#' @param ... Additional arguments (not used).
#' @return An object of class `"summary.pra_schedule"`, a list with the
#'   number of activities, links, resources and risks; counts of activities by
#'   duration source; counts of links by type; the start and end activities of
#'   the network; and the deterministic finish and cost from [cpm()].
#' @examples
#' proj <- project_schedule(
#'   data.frame(id = c("A", "B"), duration = c(2, 3)),
#'   data.frame(source = "A", target = "B")
#' )
#' summary(proj)
#' @export
#' @method summary pra_schedule
summary.pra_schedule <- function(object, ...) {
  a <- object$activities
  adj <- object$adjacency_matrix
  det <- cpm(object)
  result <- list(
    num_activities = nrow(a),
    num_links = nrow(object$links),
    num_resources = nrow(object$resources),
    num_risks = length(object$risks),
    num_risk_net_nodes = if (is.null(object$risk_net)) 0L else nrow(object$risk_net$nodes),
    num_risk_effects = length(object$risk_effects),
    drivers = table(factor(a$driver, levels = c("fixed", "distribution", "resource"))),
    link_types = table(factor(object$links$type, levels = c("FS", "SS", "FF", "SF"))),
    start_activities = a$id[colSums(adj) == 0],
    end_activities = a$id[rowSums(adj) == 0],
    constrained_resources = object$resources$id[!is.na(object$resources$capacity)],
    deterministic_finish = det$finish,
    deterministic_cost = det$cost,
    time_unit = object$time_unit
  )
  class(result) <- "summary.pra_schedule"
  result
}


#' Print a project schedule summary.
#'
#' @param x An object of class `"summary.pra_schedule"`.
#' @param ... Additional arguments (not used).
#' @return Invisibly returns `x`.
#' @examples
#' proj <- project_schedule(
#'   data.frame(id = c("A", "B"), duration = c(2, 3)),
#'   data.frame(source = "A", target = "B")
#' )
#' print(summary(proj))
#' @export
#' @method print summary.pra_schedule
print.summary.pra_schedule <- function(x, ...) {
  cat("Project Schedule Summary\n")
  cat("------------------------\n")
  cat("Activities:", x$num_activities, " (fixed:", x$drivers[["fixed"]],
      " distribution:", x$drivers[["distribution"]],
      " resource-driven:", x$drivers[["resource"]], ")\n")
  cat("Links:", x$num_links, " (",
      paste(names(x$link_types), x$link_types, sep = ": ", collapse = "  "), ")\n")
  cat("Resources:", x$num_resources, " (capacity-limited:",
      length(x$constrained_resources), ")\n")
  cat("Risk events:", x$num_risks, "\n")
  if (x$num_risk_net_nodes > 0) {
    cat("Risk network:", x$num_risk_net_nodes, "nodes,", x$num_risk_effects,
        "resource effects\n")
  }
  cat("Start activities:", paste(x$start_activities, collapse = ", "), "\n")
  cat("End activities:", paste(x$end_activities, collapse = ", "), "\n")
  cat("Deterministic finish:", format(x$deterministic_finish), x$time_unit, "\n")
  cat("Deterministic cost:", format(x$deterministic_cost, big.mark = ",",
                                    scientific = FALSE), "\n")
  invisible(x)
}
