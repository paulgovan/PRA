# What-if comparison of risk responses on a schedule risk analysis.


# Internal: values a network node can take, or NULL when it is continuous.
node_support <- function(dist) {
  if (identical(dist$type, "discrete")) return(unique(dist$values))
  if (identical(dist$type, "conditional")) {
    a <- node_support(dist$true_dist)
    b <- node_support(dist$false_dist)
    if (!is.null(a) && !is.null(b)) return(unique(c(a, b)))
  }
  NULL
}


# Internal: validate one response, a named list or vector of forced values, and
# sort it into register risks and network nodes for sra_realize().
sra_check_do <- function(do, x, label) {
  ids <- names(do)
  if (length(do) == 0 || is.null(ids) || anyNA(ids) || any(ids == "")) {
    stop(paste(label, "must name each risk or network node it sets"))
  }
  if (anyDuplicated(ids)) {
    stop(paste(label, "must not set the same risk or node twice"))
  }
  risk_ids <- vapply(x$risks, `[[`, character(1), "id")
  node_ids <- as.character(x$risk_net$nodes$id)
  unknown <- setdiff(ids, c(risk_ids, node_ids))
  if (length(unknown) > 0) {
    stop(paste0(
      label, " names unknown risk(s): ", paste(unknown, collapse = ", "),
      ". Available: ", paste(c(risk_ids, node_ids), collapse = ", ")
    ))
  }
  both <- intersect(ids, intersect(risk_ids, node_ids))
  if (length(both) > 0) {
    stop(paste0(
      label, " is ambiguous: '", both[1], "' is both a risk event and a ",
      "network node; rename one of them"
    ))
  }
  for (id in ids) {
    v <- do[[id]]
    if (!is.numeric(v) || length(v) != 1 || !is.finite(v)) {
      stop(paste0(label, " must set '", id, "' to a single finite number"))
    }
    allowed <- if (id %in% risk_ids) c(0, 1) else node_support(x$risk_net$distributions[[id]])
    if (!is.null(allowed) && !v %in% allowed) {
      stop(paste0(
        label, " sets '", id, "' to ", format(v), ", but it can only be: ",
        paste(sort(allowed), collapse = ", ")
      ))
    }
  }
  do <- as.list(do)
  list(risks = do[ids %in% risk_ids], nodes = do[ids %in% node_ids])
}


#' Compare Risk Responses on a Schedule.
#'
#' Asks what a risk response is worth: how far the project finish and cost would
#' move if one or more risks were forced to a value, such as prevented outright.
#' Every response is evaluated on the same random draws as the unmodified
#' project, so differences are due to the response rather than to sampling noise.
#'
#' @details
#' **Doing, not seeing.** Setting a network node is an intervention in the sense
#' of Pearl (2009): the node's own causes are cut off and left at their original
#' probabilities, while everything it drives responds. That differs from looking
#' at the iterations of an [sra()] run in which the risk happened not to occur,
#' which also selects for favorable causes and so credits the response with
#' benefits it would not deliver.
#'
#' **Response cost.** `response_cost` is added to the project cost of every
#' iteration of that response, so cost changes are net of what the response
#' costs to carry out.
#'
#' **Precision.** The reported standard errors are of the change in the mean,
#' computed from paired iterations.
#'
#' @param x A `"pra_schedule"` object from [project_schedule()] with `risks`, a
#'   `risk_net`, or both.
#' @param do The response: a named list (or numeric vector) giving the value to
#'   force on each risk. Names are risk event ids or `risk_net` node ids. A risk
#'   event is 0 (prevented) or 1 (certain); a discrete node takes one of its own
#'   values; a continuous node takes any number. To compare several responses,
#'   give a named list of such lists.
#' @param num_sims Number of Monte Carlo iterations. Default 10000.
#' @param level Logical. Resource-level each iteration. Default `FALSE`.
#' @param response_cost Cost of carrying out each response: one number for a
#'   single response, or a vector named by response, where any response left out
#'   costs 0. Default 0.
#' @return An S3 object of class `"sra_intervention"`, a list with:
#' \describe{
#'   \item{scenarios}{Data frame with a row for the unmodified project
#'     (`"baseline"`) and one per response: mean, P50 and P80 of finish and
#'     cost, and the probability of meeting the deterministic finish.}
#'   \item{effects}{Data frame with one row per response: the change from
#'     baseline in mean and P80 finish and cost, with standard errors of the mean
#'     changes. Negative numbers are improvements.}
#'   \item{finish, cost}{Matrices of simulated finish and cost, one row per
#'     iteration and one column per scenario.}
#'   \item{do, response_cost}{The responses and what they cost.}
#'   \item{deterministic_finish}{Finish of the plan from [cpm()].}
#'   \item{leveled, num_sims, project}{Settings and the input schedule.}
#' }
#' Objects of this class have [print.sra_intervention()],
#' [summary.sra_intervention()] and [plot.sra_intervention()] methods.
#' @references
#' Pearl, Judea. Causality: Models, Reasoning, and Inference. 2nd ed. Cambridge
#' University Press, 2009.
#' @srrstats {G1.0} *Software lists primary references from published academic literature.*
#' @srrstats {G1.4} *Software uses roxygen2 to document all functions.*
#' @srrstats {G2.0} *Asserts that every forced value is a single number.*
#' @srrstats {G2.1} *Asserts the types of all inputs.*
#' @srrstats {G2.13} *Implements checks for missing values.*
#' @srrstats {G5.2a} *Each error message produced by stop() is unique.*
#' @seealso [sra()] for the analysis without a response; [prob_net_update()] to
#'   intervene on a network alone; the guide
#'   [How to compare risk responses](https://paulgovan.github.io/PRA/articles/howto-responses.html).
#' @examples
#' proj <- project_schedule(
#'   data.frame(id = c("A", "B", "C"), duration = c(5, 8, 4), fixed_cost = 1000),
#'   data.frame(source = c("A", "B"), target = c("B", "C")),
#'   risks = list(
#'     list(id = "Late permit", prob = 0.4, activities = "A",
#'          impact = list(type = "triangular", a = 1, b = 3, c = 6)),
#'     list(id = "Rework", prob = 0.2, activities = "C",
#'          impact = list(type = "uniform", min = 1, max = 3),
#'          cost_impact = list(type = "uniform", min = 500, max = 1500))
#'   )
#' )
#' set.seed(1)
#' sra_intervene(proj, do = list("Late permit" = 0), num_sims = 2000)
#'
#' # Compare responses, net of what each costs.
#' set.seed(1)
#' res <- sra_intervene(proj,
#'   do = list(
#'     "Expedite permit" = list("Late permit" = 0),
#'     "Extra QA" = list("Rework" = 0),
#'     "Both" = list("Late permit" = 0, "Rework" = 0)
#'   ),
#'   response_cost = c("Expedite permit" = 400, "Extra QA" = 100, "Both" = 500),
#'   num_sims = 2000
#' )
#' res$effects
#' plot(res)
#' @export
sra_intervene <- function(x, do, num_sims = 10000, level = FALSE, response_cost = 0) {
  check_schedule(x)
  num_sims <- check_num_sims(num_sims)
  check_flag(level, "level")
  if (length(x$risks) == 0 && is.null(x$risk_net)) {
    stop("x has no risks to respond to; add risks or a risk_net to project_schedule()")
  }
  if (!is.list(do) && !is.numeric(do)) {
    stop("do must be a named list of risk values, or a named list of such lists")
  }

  # One response is a list of numbers; several are a list of lists or vectors.
  nested <- is.list(do) && length(do) > 0 &&
    all(vapply(do, function(d) is.list(d) || !is.null(names(d)), logical(1)))
  if (!nested) {
    responses <- list(do)
    names(responses) <- paste0(
      "do(", paste(names(do), "=", vapply(do, function(v) format(v)[1], character(1)),
                   collapse = ", "), ")"
    )
  } else {
    responses <- do
    if (is.null(names(do)) || any(names(do) %in% c("", NA)) || anyDuplicated(names(do))) {
      stop("do must give every response its own name when comparing several")
    }
    if ("baseline" %in% names(do)) {
      stop("'baseline' is reserved for the unmodified project; rename that response")
    }
  }
  forced <- lapply(seq_along(responses), function(k) {
    sra_check_do(responses[[k]], x,
                 if (nested) paste0("do[['", names(responses)[k], "']]") else "do")
  })
  price <- sra_response_cost(response_cost, names(responses), nested)

  draws <- sra_draw(x, num_sims)
  runs <- c(
    list(sra_totals(draws, x, level)),
    lapply(seq_along(forced), function(k) {
      out <- sra_totals(draws, x, level, forced[[k]])
      out$cost <- out$cost + price[[k]]
      out
    })
  )
  labels <- c("baseline", names(responses))
  finish <- matrix(unlist(lapply(runs, `[[`, "finish")), num_sims,
                   dimnames = list(NULL, labels))
  cost <- matrix(unlist(lapply(runs, `[[`, "cost")), num_sims,
                 dimnames = list(NULL, labels))

  det <- cpm(x, level = level)$finish
  q <- function(M, p) unname(apply(M, 2, stats::quantile, probs = p, names = FALSE))
  scenarios <- data.frame(
    scenario = labels,
    mean_finish = unname(colMeans(finish)),
    p50_finish = q(finish, 0.5), p80_finish = q(finish, 0.8),
    prob_deterministic = unname(colMeans(finish <= det + sched_tol(det))),
    mean_cost = unname(colMeans(cost)),
    p50_cost = q(cost, 0.5), p80_cost = q(cost, 0.8),
    stringsAsFactors = FALSE
  )
  se <- function(M) {
    unname(apply(M[, -1, drop = FALSE] - M[, 1], 2, stats::sd)) / sqrt(num_sims)
  }
  change <- function(col) scenarios[[col]][-1] - scenarios[[col]][1]
  effects <- data.frame(
    response = names(responses),
    mean_finish_change = change("mean_finish"), mean_finish_se = se(finish),
    p80_finish_change = change("p80_finish"),
    mean_cost_change = change("mean_cost"), mean_cost_se = se(cost),
    p80_cost_change = change("p80_cost"),
    response_cost = price,
    stringsAsFactors = FALSE
  )

  result <- list(
    scenarios = scenarios, effects = effects, finish = finish, cost = cost,
    do = responses, response_cost = stats::setNames(price, names(responses)),
    deterministic_finish = det, leveled = level, num_sims = num_sims, project = x
  )
  class(result) <- "sra_intervention"
  result
}


# Internal: response costs as one number per response.
sra_response_cost <- function(v, responses, nested) {
  if (!is.numeric(v) || length(v) == 0 || any(!is.finite(v)) || any(v < 0)) {
    stop("response_cost must be finite, non-negative numbers")
  }
  if (is.null(names(v))) {
    if (length(v) != 1 || (nested && v != 0)) {
      stop("response_cost must be named by response when comparing several")
    }
    return(rep(unname(v), length(responses)))
  }
  unknown <- setdiff(names(v), responses)
  if (length(unknown) > 0) {
    stop(paste("response_cost names must be responses in do. Unknown:",
               paste(unknown, collapse = ", ")))
  }
  out <- stats::setNames(numeric(length(responses)), responses)
  out[names(v)] <- v
  unname(out)
}


#' Print a comparison of risk responses.
#'
#' @param x An object of class `"sra_intervention"`.
#' @param ... Additional arguments (not used).
#' @return Invisibly returns `x`.
#' @examples
#' proj <- project_schedule(data.frame(id = "A", duration = 5),
#'   risks = list(list(id = "Rework", prob = 0.3, activities = "A",
#'                     impact = list(type = "uniform", min = 1, max = 3)))
#' )
#' print(sra_intervene(proj, do = list(Rework = 0), num_sims = 500))
#' @export
#' @method print sra_intervention
print.sra_intervention <- function(x, ...) {
  cat("Risk Response Comparison", if (x$leveled) "(resource-leveled)", "\n")
  cat("Iterations:", format(x$num_sims, big.mark = ",", scientific = FALSE), "\n")
  b <- x$scenarios[1, ]
  cat("Baseline P80 finish:", format(signif(b$p80_finish, 4), scientific = FALSE),
      x$project$time_unit, "\n")
  has_cost <- any(x$cost != 0)
  if (has_cost) {
    cat("Baseline P80 cost:",
        format(signif(b$p80_cost, 6), big.mark = ",", scientific = FALSE), "\n")
  }
  cat("\nChange from baseline (negative is better)\n")
  e <- x$effects
  tab <- data.frame(
    response = e$response,
    mean_finish = sprintf("%+.2f", e$mean_finish_change),
    p80_finish = sprintf("%+.2f", e$p80_finish_change)
  )
  if (has_cost) {
    money <- function(v) {
      size <- vapply(abs(signif(v, 4)), format, character(1), big.mark = ",",
                     scientific = FALSE)
      paste0(ifelse(v < 0, "-", "+"), size)
    }
    tab$mean_cost <- money(e$mean_cost_change)
    tab$p80_cost <- money(e$p80_cost_change)
  }
  print(tab, row.names = FALSE)
  if (any(x$response_cost > 0)) cat("Cost changes include the cost of each response.\n")
  invisible(x)
}


#' Summarize a comparison of risk responses.
#'
#' @param object An object of class `"sra_intervention"`.
#' @param ... Additional arguments (not used).
#' @return An object of class `"summary.sra_intervention"`: a list with the
#'   `scenarios` and `effects` tables, the probability that each response
#'   finishes earlier (`prob_earlier`) and costs less (`prob_cheaper`) than the
#'   baseline in the same iteration, and the settings.
#' @examples
#' proj <- project_schedule(data.frame(id = "A", duration = 5),
#'   risks = list(list(id = "Rework", prob = 0.3, activities = "A",
#'                     impact = list(type = "uniform", min = 1, max = 3)))
#' )
#' summary(sra_intervene(proj, do = list(Rework = 0), num_sims = 500))
#' @export
#' @method summary sra_intervention
summary.sra_intervention <- function(object, ...) {
  less <- function(M) {
    base <- M[, 1]
    unname(colMeans(M[, -1, drop = FALSE] < base - sched_tol(max(abs(base)))))
  }
  result <- list(
    scenarios = object$scenarios,
    effects = object$effects,
    odds = data.frame(
      response = object$effects$response,
      prob_earlier = less(object$finish), prob_cheaper = less(object$cost),
      stringsAsFactors = FALSE
    ),
    deterministic_finish = object$deterministic_finish,
    num_sims = object$num_sims, leveled = object$leveled,
    time_unit = object$project$time_unit
  )
  class(result) <- "summary.sra_intervention"
  result
}


#' Print a summary of a risk response comparison.
#'
#' @param x An object of class `"summary.sra_intervention"`.
#' @param ... Additional arguments (not used).
#' @return Invisibly returns `x`.
#' @examples
#' proj <- project_schedule(data.frame(id = "A", duration = 5),
#'   risks = list(list(id = "Rework", prob = 0.3, activities = "A",
#'                     impact = list(type = "uniform", min = 1, max = 3)))
#' )
#' print(summary(sra_intervene(proj, do = list(Rework = 0), num_sims = 500)))
#' @export
#' @method print summary.sra_intervention
print.summary.sra_intervention <- function(x, ...) {
  cat("Risk Response Comparison Summary", if (x$leveled) "(resource-leveled)", "\n")
  cat("------------------------------\n")
  cat("Iterations:", format(x$num_sims, big.mark = ",", scientific = FALSE), "\n")
  cat("Deterministic finish:", format(signif(x$deterministic_finish, 4), scientific = FALSE),
      x$time_unit, "\n")
  show <- function(tab, digits) {
    num <- vapply(tab, is.numeric, logical(1))
    tab[num] <- lapply(tab[num], function(v) {
      format(signif(v, digits), big.mark = ",", scientific = FALSE, trim = TRUE,
             drop0trailing = TRUE)
    })
    print(tab, row.names = FALSE)
  }
  cat("\nScenarios\n")
  show(x$scenarios, 5)
  cat("\nChange from baseline (negative is better)\n")
  show(x$effects, 3)
  cat("\nChance of beating the baseline in the same iteration\n")
  show(x$odds, 3)
  invisible(x)
}


#' Plot a comparison of risk responses.
#'
#' Draws the cumulative probability of the project finish (or cost) for the
#' baseline and each response. A response's curve further left is an
#' improvement, and the horizontal gap at 80% is the P80 it saves.
#'
#' @param x An object of class `"sra_intervention"`.
#' @param type `"finish"` (default) or `"cost"`.
#' @param main Optional plot title.
#' @param ... Additional arguments passed to [graphics::plot()].
#' @return Invisibly returns `x`.
#' @srrstats {G1.4} *Documented with roxygen2.*
#' @seealso [sra_intervene()].
#' @examples
#' proj <- project_schedule(data.frame(id = "A", duration = 5),
#'   risks = list(list(id = "Rework", prob = 0.3, activities = "A",
#'                     impact = list(type = "uniform", min = 1, max = 3)))
#' )
#' plot(sra_intervene(proj, do = list(Rework = 0), num_sims = 500))
#' @export
#' @method plot sra_intervention
plot.sra_intervention <- function(x, type = c("finish", "cost"), main = NULL, ...) {
  type <- match.arg(type)
  M <- x[[type]]
  if (type == "cost" && all(M == 0)) {
    message("Nothing to plot: the schedule carries no cost.")
    return(invisible(x))
  }
  pal <- pra_cols()
  if (is.null(main)) main <- paste0("Project ", if (type == "finish") "Finish" else "Cost", " by Risk Response")
  axis_fn <- if (type == "finish") sched_axis_fn(x$project)
  k <- ncol(M)
  cols <- c(unname(pal["ink"]),
            rep_len(c("#3498db", "#e74c3c", "#18bc9c", "#d68910", "#8e44ad"), k - 1))
  ltys <- c(2, 1 + (seq_len(k - 1) - 1) %/% 5 * 2)
  pr <- seq_len(nrow(M)) / nrow(M)
  graphics::plot(NA,
    xlim = range(M), ylim = c(0, 1), main = main, xaxt = "n", las = 1,
    xlab = if (type == "finish") sched_xlab(x$project) else "Project cost",
    ylab = "Cumulative probability", ...
  )
  if (!is.null(axis_fn)) {
    axis_fn()
  } else {
    at <- pretty(graphics::par("usr")[1:2])
    graphics::axis(1, at = at, labels = format(at, big.mark = ",", scientific = FALSE,
                                               trim = TRUE))
  }
  graphics::abline(h = 0.8, col = "grey80")
  for (j in rev(seq_len(k))) {
    graphics::lines(sort(M[, j]), pr, type = "s", col = cols[j], lty = ltys[j], lwd = 2)
  }
  graphics::legend("bottomright", legend = colnames(M), col = cols, lty = ltys,
                   lwd = 2, cex = 0.8, bg = "white")
  invisible(x)
}
