#' Create PRA Tool Definitions for LLM Agent
#'
#' Creates a list of ellmer tool objects that wrap PRA's exported functions for
#' use with an LLM agent. Each tool includes a description that helps the LLM
#' select the appropriate analysis method and properly format parameters.
#'
#' @return A list of ellmer tool objects.
#'
#' @details
#' Tool wrappers handle serialization between the LLM (JSON strings) and R
#' (lists, matrices, data.frames). Complex inputs like task distribution lists
#' and correlation matrices are accepted as JSON strings and deserialized
#' internally.
#'
#' Large output vectors (e.g., Monte Carlo simulation samples) are summarized
#' to mean, sd, and key percentiles rather than returning the full vector to
#' the LLM. The full results are stored in the package environment for use by
#' downstream tools (e.g., contingency analysis needs the full distribution).
#'
#' Tool results carry rich HTML display with inline plots via
#' `ellmer::ContentToolResult` for MCP clients that render it, and degrade
#' gracefully to plain text otherwise.
#' @seealso [pra_mcp_server()] to serve these tools to an AI agent.
#'
#' @examples
#' \dontrun{
#' # The tool set is served to MCP clients by pra_mcp_server().
#' tools <- pra_tools()
#' pra_mcp_server()
#' }
#'
#' @export
pra_tools <- function() {
  if (!requireNamespace("ellmer", quietly = TRUE)) {
    stop("Package 'ellmer' is required for pra_tools(). Install with: install.packages('ellmer')")
  }

  list(
    # ---- Monte Carlo Simulation ----
    ellmer::tool(
      mcs_tool,
      "Run a Monte Carlo simulation to estimate total project cost or duration. Use when the user provides task-level uncertainty distributions (normal, triangular, uniform, pert, lognormal) and wants the range of possible project outcomes. Returns mean, standard deviation, and key percentiles (P5, P50, P95). Follow up with contingency_tool or sensitivity_tool.",
      arguments = list(
        num_sims = ellmer::type_integer("Number of simulations to run, typically 10000."),
        task_dists_json = ellmer::type_string(
          "JSON array of task distributions. Each element is an object with 'type' and parameters. Example: [{\"type\":\"normal\",\"mean\":10,\"sd\":2},{\"type\":\"triangular\",\"a\":5,\"b\":10,\"c\":15},{\"type\":\"uniform\",\"min\":8,\"max\":12},{\"type\":\"pert\",\"a\":5,\"b\":10,\"c\":15},{\"type\":\"lognormal\",\"meanlog\":2,\"sdlog\":0.3}]"
        ),
        cor_mat_json = ellmer::type_string(
          "Optional JSON 2D array for the correlation matrix. Use 'null' or omit if tasks are independent. Example for 3 tasks: [[1,0.5,0.3],[0.5,1,0.4],[0.3,0.4,1]]"
        )
      ),
      annotations = ellmer::tool_annotations(title = "Monte Carlo Simulation")
    ),

    # ---- Second Moment Method ----
    ellmer::tool(
      smm_tool,
      "Quick analytical estimate of total project mean and variance using the Second Moment Method. Use when you need a fast approximation without running a full simulation, or when only means and variances are known (not full distributions).",
      arguments = list(
        mean_json = ellmer::type_string("JSON array of task mean values. Example: [10, 12, 8]"),
        var_json = ellmer::type_string("JSON array of task variance values. Example: [4, 9, 2]"),
        cor_mat_json = ellmer::type_string(
          "Optional JSON 2D array for the correlation matrix. Use 'null' or omit if tasks are independent."
        )
      ),
      annotations = ellmer::tool_annotations(title = "Second Moment Method")
    ),

    # ---- Contingency ----
    ellmer::tool(
      contingency_tool,
      "Calculate the contingency reserve from Monte Carlo simulation results. MUST be called after mcs_tool. Returns the dollar/time buffer needed between a base estimate (P50) and a high-confidence estimate (P95).",
      arguments = list(
        phigh = ellmer::type_number("High percentile for contingency (default 0.95)."),
        pbase = ellmer::type_number("Base percentile (default 0.50).")
      ),
      annotations = ellmer::tool_annotations(title = "Contingency Analysis")
    ),

    # ---- Sensitivity ----
    ellmer::tool(
      sensitivity_tool,
      "Identify which tasks contribute most to total project uncertainty. Returns sensitivity values for each task. Higher values mean the task is a bigger driver of total variance.",
      arguments = list(
        task_dists_json = ellmer::type_string("JSON array of task distributions (same format as mcs_tool)."),
        cor_mat_json = ellmer::type_string("Optional JSON 2D array for the correlation matrix. Use 'null' or omit if independent.")
      ),
      annotations = ellmer::tool_annotations(title = "Sensitivity Analysis")
    ),

    # ---- EVM: Full Analysis (composite) ----
    ellmer::tool(
      evm_analysis_tool,
      "Run a complete Earned Value Management analysis in one call. Computes PV, EV, AC, SV, CV, SPI, CPI, EAC (all 3 methods), ETC, VAC, and TCPI. Use this instead of individual EVM tools. Returns a full dashboard table.",
      arguments = list(
        bac = ellmer::type_number("Budget at Completion (total planned budget)."),
        schedule_json = ellmer::type_string("JSON array of cumulative planned completion fractions. Example: [0.1, 0.2, 0.4, 0.7, 1.0]"),
        time_period = ellmer::type_integer("Current time period (1-based index into schedule)."),
        actual_per_complete = ellmer::type_number("Actual percent complete as a decimal (e.g., 0.35 for 35%)."),
        actual_costs_json = ellmer::type_string("JSON array of cumulative actual costs per period. Example: [10000, 22000, 37000]"),
        cumulative = ellmer::type_enum("Whether costs are already cumulative ('true') or per-period ('false'). Default 'true'.", values = c("true", "false"))
      ),
      annotations = ellmer::tool_annotations(title = "Earned Value Management")
    ),

    # ---- Bayesian: Prior Risk Probability ----
    ellmer::tool(
      risk_prob_tool,
      "Calculate the prior probability of a risk event from root causes. Use when you have identified root causes with estimated probabilities and conditional risk probabilities.",
      arguments = list(
        cause_probs_json = ellmer::type_string("JSON array of root cause probabilities. Example: [0.3, 0.2]"),
        risks_given_causes_json = ellmer::type_string("JSON array of P(Risk|Cause). Example: [0.8, 0.6]"),
        risks_given_not_causes_json = ellmer::type_string("JSON array of P(Risk|Not Cause). Example: [0.2, 0.4]")
      ),
      annotations = ellmer::tool_annotations(title = "Bayesian Risk (Prior)")
    ),

    # ---- Bayesian: Posterior Risk Probability ----
    ellmer::tool(
      risk_post_prob_tool,
      "Update risk probability after observing whether causes occurred. Use after risk_prob_tool when new information is available about root causes.",
      arguments = list(
        cause_probs_json = ellmer::type_string("JSON array of root cause probabilities."),
        risks_given_causes_json = ellmer::type_string("JSON array of P(Risk|Cause)."),
        risks_given_not_causes_json = ellmer::type_string("JSON array of P(Risk|Not Cause)."),
        observed_causes_json = ellmer::type_string("JSON array of observed cause states: 1 (occurred), 0 (did not occur), null (unknown). Example: [1, null]")
      ),
      annotations = ellmer::tool_annotations(title = "Bayesian Risk (Posterior)")
    ),

    # ---- Bayesian: Prior Cost Distribution ----
    ellmer::tool(
      cost_pdf_tool,
      "Simulate prior cost distribution from risk probabilities. Returns summary statistics (mean, sd, percentiles) of simulated project costs.",
      arguments = list(
        num_sims = ellmer::type_integer("Number of simulations (typically 10000)."),
        risk_probs_json = ellmer::type_string("JSON array of risk probabilities (one per risk)."),
        means_given_risks_json = ellmer::type_string("JSON array of mean additional cost if risk occurs."),
        sds_given_risks_json = ellmer::type_string("JSON array of SD of additional cost if risk occurs."),
        base_cost = ellmer::type_number("Baseline project cost before risk impacts (default 0).")
      ),
      annotations = ellmer::tool_annotations(title = "Prior Cost Distribution")
    ),

    # ---- Bayesian: Posterior Cost Distribution ----
    ellmer::tool(
      cost_post_pdf_tool,
      "Simulate posterior cost distribution after observing risk outcomes. Use after observing which risks actually occurred.",
      arguments = list(
        num_sims = ellmer::type_integer("Number of simulations."),
        observed_risks_json = ellmer::type_string("JSON array of observed risk states: true (occurred), false (did not), null (unknown)."),
        means_given_risks_json = ellmer::type_string("JSON array of mean additional cost if risk occurs."),
        sds_given_risks_json = ellmer::type_string("JSON array of SD of additional cost if risk occurs."),
        base_cost = ellmer::type_number("Baseline project cost (default 0)."),
        risk_probs_json = ellmer::type_string("JSON array of prior probabilities, used to draw the risks left unknown (null) in observed_risks. Omit to treat unknown risks as not occurring.")
      ),
      annotations = ellmer::tool_annotations(title = "Posterior Cost Distribution")
    ),

    # ---- Learning Curves: Fit and Predict (composite) ----
    ellmer::tool(
      fit_and_predict_sigmoidal_tool,
      "Fit a sigmoidal learning curve model and generate predictions. Use when the user has historical time/completion data and wants to model the learning curve. Models: pearl, gompertz, logistic.",
      arguments = list(
        x_json = ellmer::type_string("JSON array of x values (time or unit number). Example: [1,2,3,4,5,6,7,8,9,10]"),
        y_json = ellmer::type_string("JSON array of y values (cost, completion, etc.). Example: [5,15,40,60,70,75,80,85,90,95]"),
        model_type = ellmer::type_enum("Sigmoidal model type.", values = c("pearl", "gompertz", "logistic")),
        predict_x_json = ellmer::type_string("JSON array of x values to predict at. If omitted, predicts at the original x values."),
        conf_level = ellmer::type_number("Confidence level for prediction intervals (e.g., 0.95). Omit for no intervals.")
      ),
      annotations = ellmer::tool_annotations(title = "Learning Curve")
    ),

    # ---- DSM: Parent ----
    ellmer::tool(
      parent_dsm_tool,
      "Compute the resource-task dependency structure matrix (DSM). Shows which tasks share resources and are therefore coupled. Input is a resources x tasks matrix.",
      arguments = list(
        matrix_json = ellmer::type_string("JSON 2D array for a resources x tasks matrix. Example: [[1,0,1,0],[0,1,0,1],[1,0,1,1]]")
      ),
      annotations = ellmer::tool_annotations(title = "Parent DSM")
    ),

    # ---- DSM: Grandparent ----
    ellmer::tool(
      grandparent_dsm_tool,
      "Compute the risk-based task dependency structure matrix. Shows how tasks are coupled through shared risk-resource pathways. Requires both a resource-task matrix (S) and a risk-resource matrix (R).",
      arguments = list(
        s_matrix_json = ellmer::type_string("JSON 2D array for the resource-task matrix S (resources x tasks)."),
        r_matrix_json = ellmer::type_string("JSON 2D array for the risk-resource matrix R (risks x resources).")
      ),
      annotations = ellmer::tool_annotations(title = "Grandparent DSM")
    ),

    # ---- Critical Path Method ----
    ellmer::tool(
      cpm_tool,
      "Compute the deterministic critical path schedule of a project network: early/late start and finish, total and free float, critical path, and deterministic cost. Supports FS/SS/FF/SF links with lags, resource-driven durations and optional resource leveling against capacity. Use before sra_tool to show the baseline plan.",
      arguments = list(
        activities_json = ellmer::type_string(
          "JSON array of activities. Each has 'id' and usually 'duration'; optional 'name', 'fixed_cost', and 'dist' (a duration distribution: normal {mean,sd}, triangular {a=min,b=mode,c=max}, uniform {min,max}, pert {a,b,c} or lognormal {meanlog,sdlog}), 'start_no_earlier' and 'deadline' (numbers, or dates like '2027-03-01' when calendar_json gives a start date). Example: [{\"id\":\"A\",\"duration\":5},{\"id\":\"B\",\"duration\":3,\"dist\":{\"type\":\"triangular\",\"a\":2,\"b\":3,\"c\":6}}]"
        ),
        links_json = ellmer::type_string(
          "Optional JSON array of precedence links {source, target, type, lag}; type is FS (default), SS, FF or SF. Example: [{\"source\":\"A\",\"target\":\"B\",\"type\":\"SS\",\"lag\":2}]. Use 'null' for none."
        ),
        resources_json = ellmer::type_string(
          "Optional JSON array of resources {id, capacity, rate, productivity}; capacity null = unlimited, rate is cost per unit per time unit, productivity is an optional multiplier distribution (triangular/uniform/pert with positive minimum). Use 'null' for none."
        ),
        assignments_json = ellmer::type_string(
          "Optional JSON array of assignments {activity, resource, units, work}; 'work' (optional) makes the activity's duration work / (units * productivity). Use 'null' for none."
        ),
        level = ellmer::type_enum("Level resources against capacity ('true') or not ('false', default).", values = c("true", "false")),
        time_unit = ellmer::type_string("Label for the time unit, e.g. 'days' or 'weeks'. Default 'periods'."),
        calendar_json = ellmer::type_string(
          "Optional JSON object giving real dates: {start_date, workdays, holidays}. Needs time_unit 'days' or 'weeks'. With workdays or holidays, durations are working time. Example: {\"start_date\":\"2027-01-04\",\"workdays\":[\"Mon\",\"Tue\",\"Wed\",\"Thu\",\"Fri\"],\"holidays\":[\"2027-01-18\"]}. Use 'null' for none."
        ),
        progress_json = ellmer::type_string(
          "Optional JSON object for a project under way: {status, activities}, where status is the status time or date and activities lists each started activity as {activity, actual_start, actual_finish} if complete or {activity, actual_start, remaining} if in progress. Only the remaining work is then rescheduled. Use 'null' for a project not yet started."
        )
      ),
      annotations = ellmer::tool_annotations(title = "Critical Path Method")
    ),

    # ---- Schedule Risk Analysis ----
    ellmer::tool(
      sra_tool,
      "Run a Monte Carlo schedule risk analysis on a project network (CPM with uncertain durations, resource productivity and discrete risk events). Use instead of mcs_tool whenever the user has precedence logic between activities, parallel paths, resources, or a risk register. Returns finish and cost percentiles, the probability of meeting the deterministic finish, criticality/cruciality per activity, and risk rankings. Follow up with contingency_tool for a schedule reserve and, when the schedule has costs, joint_confidence_tool. Use sra_intervene_tool to compare risk responses.",
      arguments = list(
        num_sims = ellmer::type_integer("Number of iterations, typically 10000 (fewer, e.g. 2000, when level = 'true')."),
        activities_json = ellmer::type_string("JSON array of activities, as in cpm_tool. Give uncertain activities a 'dist'."),
        links_json = ellmer::type_string("Optional JSON array of links, as in cpm_tool. Use 'null' for none."),
        resources_json = ellmer::type_string("Optional JSON array of resources, as in cpm_tool. Use 'null' for none."),
        assignments_json = ellmer::type_string("Optional JSON array of assignments, as in cpm_tool. Use 'null' for none."),
        risks_json = ellmer::type_string(
          "Optional JSON array of discrete risk events {id, prob, activities, impact, cost_impact}: 'activities' is an array of affected activity ids, 'impact' a distribution of added duration, 'cost_impact' an optional distribution of added cost. Example: [{\"id\":\"Weather\",\"prob\":0.3,\"activities\":[\"A\"],\"impact\":{\"type\":\"triangular\",\"a\":1,\"b\":2,\"c\":4}}]. Use 'null' for none."
        ),
        cor_mat_json = ellmer::type_string("Optional JSON 2D correlation matrix among the activities that have a 'dist', in the order they appear. Use 'null' for independent durations."),
        level = ellmer::type_enum("Level resources against capacity in every iteration ('true') or not ('false', default).", values = c("true", "false")),
        time_unit = ellmer::type_string("Label for the time unit, e.g. 'days' or 'weeks'. Default 'periods'."),
        calendar_json = ellmer::type_string(
          "Optional JSON object giving real dates: {start_date, workdays, holidays}. Needs time_unit 'days' or 'weeks'. With workdays or holidays, durations are working time. Example: {\"start_date\":\"2027-01-04\",\"workdays\":[\"Mon\",\"Tue\",\"Wed\",\"Thu\",\"Fri\"],\"holidays\":[\"2027-01-18\"]}. Use 'null' for none."
        ),
        progress_json = ellmer::type_string(
          "Optional JSON object for a project under way: {status, activities}, where status is the status time or date and activities lists each started activity as {activity, actual_start, actual_finish} if complete or {activity, actual_start, remaining} if in progress. Only the remaining work is then rescheduled. Use 'null' for a project not yet started."
        ),
        risk_net_json = ellmer::type_string(
          "Optional JSON object for risks that share causes and act through resources: {nodes, effects}. 'nodes' is as in prob_net_tool. Each effect is {node, resources, effect, magnitude}: effect is 'productivity' (below 1 slows every activity using the resource) or 'rate' (above 1 raises its cost), and magnitude is a triangular, uniform or pert multiplier distribution, or 'node' to use the node's own value. Use 'null' for none."
        )
      ),
      annotations = ellmer::tool_annotations(title = "Schedule Risk Analysis")
    ),

    # ---- Joint Cost and Schedule Confidence ----
    ellmer::tool(
      joint_confidence_tool,
      "Calculate the probability of meeting a finish date AND a budget together (joint confidence level, JCL), and the finish and cost needed for a chosen joint confidence. MUST be called after sra_tool on a schedule with costs (resource rates, fixed costs or risk cost impacts). Use whenever the user asks about being both on time and on budget: separate finish and cost percentiles overstate it.",
      arguments = list(
        finish = ellmer::type_string("Target finish: a number in the schedule's time unit, or a date like 2027-03-01 when the schedule has a start date. Omit to use the deterministic finish.", required = FALSE),
        cost = ellmer::type_number("Target cost. Omit to use the deterministic cost.", required = FALSE),
        confidence = ellmer::type_number("Joint confidence level to plan for, between 0 and 1 (default 0.70).", required = FALSE)
      ),
      annotations = ellmer::tool_annotations(title = "Joint Cost and Schedule Confidence")
    ),

    # ---- Risk Response Comparison ----
    ellmer::tool(
      sra_intervene_tool,
      "Compare risk responses by what each would save on the project finish and cost. MUST be called after sra_tool on a schedule with risks or a risk network. Use whenever the user asks what mitigating, preventing or accepting a risk is worth, or which response to choose: comparing iterations where a risk did and did not occur overstates risks that share a cause.",
      arguments = list(
        responses_json = ellmer::type_string(
          "JSON object of responses, each an object of risk or node ids and the value to force (0 = prevented, 1 = certain). Example: {\"Expedite permit\":{\"Late permit\":0},\"Do both\":{\"Late permit\":0,\"Rework\":0}}"
        ),
        response_costs_json = ellmer::type_string("Optional JSON object of what each response costs to carry out. Example: {\"Expedite permit\":5000}. Use 'null' for none."),
        num_sims = ellmer::type_integer("Number of iterations. Omit to use the same number as the last sra_tool run.", required = FALSE)
      ),
      annotations = ellmer::tool_annotations(title = "Risk Response Comparison")
    ),

    # ---- Earned Value Against a Schedule ----
    ellmer::tool(
      earned_value_tool,
      "Earned value management against the plan last given to cpm_tool or sra_tool. MUST be called after one of them on a schedule with costs. Use instead of evm_analysis_tool when the user has an activity schedule: planned value comes from the plan itself, and schedule performance is also reported in time (earned schedule), with a forecast finish.",
      arguments = list(
        at = ellmer::type_string("Status time: a number in the schedule's time unit, or a date like 2027-03-01 when the schedule has a start date."),
        percent_complete_json = ellmer::type_string("JSON object of proportion complete by activity id, 0 to 1. Activities left out have not started. Example: {\"A\":1,\"B\":0.4}"),
        actual_cost_json = ellmer::type_string("Actual cost to date: one number, or a JSON object of cost by activity id.")
      ),
      annotations = ellmer::tool_annotations(title = "Earned Value Against a Schedule")
    ),

    # ---- Probabilistic Risk Network ----
    ellmer::tool(
      prob_net_tool,
      "Simulate a causal network of risks, and ask how evidence or action changes it. Use when risks share causes or lead to one another. Give observe_json for 'we have learned that X happened' (updates causes as well as consequences) and do_json for 'we will force X' (changes consequences only). Do not use observe_json to judge the value of a mitigation.",
      arguments = list(
        nodes_json = ellmer::type_string(
          "JSON array of nodes {id, dist}. dist types: discrete {values, probs}; conditional {condition, true_dist, false_dist}, where condition is a parent node and true_dist applies when it equals 1; aggregate {nodes}, the sum of other nodes; and normal, uniform, triangular, pert, lognormal. Example: [{\"id\":\"Storm\",\"dist\":{\"type\":\"discrete\",\"values\":[1,0],\"probs\":[0.2,0.8]}},{\"id\":\"Delay\",\"dist\":{\"type\":\"conditional\",\"condition\":\"Storm\",\"true_dist\":{\"type\":\"uniform\",\"min\":5,\"max\":10},\"false_dist\":{\"type\":\"uniform\",\"min\":0,\"max\":2}}}]"
        ),
        observe_json = ellmer::type_string("Optional JSON object of observed values for discrete nodes. Example: {\"Storm\":1}. Use 'null' for none."),
        do_json = ellmer::type_string("Optional JSON object of values to force on nodes. Example: {\"Storm\":0}. Use 'null' for none."),
        num_sims = ellmer::type_integer("Number of samples, typically 10000.", required = FALSE)
      ),
      annotations = ellmer::tool_annotations(title = "Probabilistic Risk Network")
    )
  )
}

# Suppress R CMD check note for 'x' used in graphics::curve() expressions
utils::globalVariables("x")

# ============================================================================
# Internal tool wrapper functions
# ============================================================================

# Package-level environment to store full simulation results for chaining
.pra_agent_env <- new.env(parent = emptyenv())

#' @keywords internal
check_package <- function(pkg, purpose = NULL) {
  if (!requireNamespace(pkg, quietly = TRUE)) {
    msg <- sprintf("Package '%s' is required", pkg)
    if (!is.null(purpose)) msg <- paste0(msg, " for ", purpose)
    stop(paste0(msg, ". Install with: install.packages('", pkg, "')"), call. = FALSE)
  }
}

#' @keywords internal
parse_json_param <- function(json_str, param_name, tool_name) {
  if (is.null(json_str) || json_str == "null" || json_str == "") {
    return(NULL)
  }
  check_package("jsonlite")
  tryCatch(
    jsonlite::fromJSON(json_str, simplifyVector = TRUE),
    error = function(e) {
      stop(sprintf(
        "Invalid JSON for '%s' in %s: %s\nReceived: %s",
        param_name, tool_name, e$message, json_str
      ), call. = FALSE)
    }
  )
}

#' @keywords internal
parse_json <- function(json_str) {
  check_package("jsonlite")
  if (is.null(json_str) || json_str == "null" || json_str == "") {
    return(NULL)
  }

  # Clean common LLM formatting mistakes before parsing
  cleaned <- json_str

  # Remove smart quotes that some models produce
  cleaned <- gsub("\u201c|\u201d", "\"", cleaned)
  cleaned <- gsub("\u2018|\u2019", "'", cleaned)

  # Strip leading/trailing whitespace

  cleaned <- trimws(cleaned)

  # If it looks like a bare comma-separated list (no brackets), wrap in []
  if (!grepl("^\\s*[\\[{]", cleaned) && grepl("^\\s*-?[0-9]", cleaned)) {
    cleaned <- paste0("[", cleaned, "]")
  }

  # Try strict parse first, then fallback with cleanup
  tryCatch(
    jsonlite::fromJSON(cleaned, simplifyVector = TRUE),
    error = function(e) {
      # Try removing trailing commas: [1, 2,] -> [1, 2]
      cleaned2 <- gsub(",\\s*([\\]\\}])", "\\1", cleaned)
      # Try replacing single quotes with double quotes
      cleaned2 <- gsub("'", "\"", cleaned2)
      tryCatch(
        jsonlite::fromJSON(cleaned2, simplifyVector = TRUE),
        error = function(e2) {
          # Last resort: try to extract numbers from the string
          nums <- regmatches(cleaned, gregexpr("-?[0-9]*\\.?[0-9]+", cleaned))[[1]]
          if (length(nums) > 0) {
            as.numeric(nums)
          } else {
            stop("Cannot parse JSON: ", json_str, call. = FALSE)
          }
        }
      )
    }
  )
}

#' Coerce an input to an R object
#'
#' Accepts either a JSON string (from LLM tool calls) or a native R object
#' (from direct R usage). If the input is a single character string, it is
#' parsed as JSON. Otherwise it is returned as-is.
#' @keywords internal
as_r_input <- function(x) {
  if (is.null(x)) {
    return(NULL)
  }
  if (is.character(x) && length(x) == 1) {
    parse_json(x)
  } else {
    x
  }
}

#' Coerce input to a numeric vector
#'
#' Parses JSON input and ensures the result is a numeric vector. Handles
#' cases where LLMs send string representations of numbers.
#' @keywords internal
as_numeric_input <- function(x) {
  val <- as_r_input(x)
  if (is.null(val)) {
    return(NULL)
  }
  as.numeric(val)
}

#' Validate task distributions parsed from JSON
#' @keywords internal
validate_task_dists <- function(task_dists, tool_name = "mcs_tool") {
  if (!is.list(task_dists) || length(task_dists) == 0) {
    stop(tool_name, ": task_dists_json must be a non-empty JSON array of distribution objects.", call. = FALSE)
  }
  valid_types <- pra_dist_types
  required_params <- list(
    normal = c("mean", "sd"),
    triangular = c("a", "b", "c"),
    uniform = c("min", "max"),
    pert = c("a", "b", "c"),
    lognormal = c("meanlog", "sdlog")
  )
  for (i in seq_along(task_dists)) {
    d <- task_dists[[i]]
    dtype <- d$type
    if (is.null(dtype) || !dtype %in% valid_types) {
      stop(
        sprintf(
          "%s: Task %d has invalid type '%s'. Must be one of: %s",
          tool_name, i, as.character(dtype), paste(valid_types, collapse = ", ")
        ),
        call. = FALSE
      )
    }
    missing <- setdiff(required_params[[dtype]], names(d))
    if (length(missing) > 0) {
      stop(
        sprintf(
          "%s: Task %d (%s) is missing required parameters: %s",
          tool_name, i, dtype, paste(missing, collapse = ", ")
        ),
        call. = FALSE
      )
    }
  }
  invisible(TRUE)
}

#' @noRd
format_result_table <- function(...) {
  pairs <- list(...)
  nms <- names(pairs)
  vals <- vapply(pairs, function(v) {
    if (is.numeric(v)) format(round(v, 4), big.mark = ",", scientific = FALSE) else as.character(v)
  }, character(1))
  max_n <- max(nchar(nms))
  lines <- paste0("  ", formatC(nms, width = -max_n), "  ", vals)
  paste(lines, collapse = "\n")
}

#' @keywords internal
summarize_distribution <- function(x) {
  pcts <- stats::quantile(x, c(0.05, 0.10, 0.25, 0.50, 0.75, 0.90, 0.95))
  list(
    mean = mean(x),
    sd = stats::sd(x),
    min = min(x),
    max = max(x),
    percentiles = list(
      P5  = unname(pcts[1]),
      P10 = unname(pcts[2]),
      P25 = unname(pcts[3]),
      P50 = unname(pcts[4]),
      P75 = unname(pcts[5]),
      P90 = unname(pcts[6]),
      P95 = unname(pcts[7])
    )
  )
}

#' @noRd
format_distribution <- function(x) {
  s <- summarize_distribution(x)
  paste0(
    "Summary Statistics:\n",
    format_result_table(
      Mean = s$mean, SD = s$sd, Min = s$min, Max = s$max
    ),
    "\n\nPercentiles:\n",
    format_result_table(
      P5 = s$percentiles$P5, P10 = s$percentiles$P10,
      P25 = s$percentiles$P25, P50 = s$percentiles$P50,
      P75 = s$percentiles$P75, P90 = s$percentiles$P90,
      P95 = s$percentiles$P95
    )
  )
}

#' @keywords internal
parse_task_dists <- function(x) {
  if (is.list(x) && !is.data.frame(x) && length(x) > 0 && is.list(x[[1]])) {
    return(x) # Already a list-of-lists from direct R call
  }
  raw <- as_r_input(x)
  if (is.data.frame(raw)) {
    lapply(seq_len(nrow(raw)), function(i) as.list(raw[i, , drop = FALSE]))
  } else {
    raw
  }
}

#' Save a plot to a temp file and return path
#' @keywords internal
save_pra_plot <- function(plot_fn, name, width = 700, height = 450) {
  plot_path <- file.path(tempdir(), paste0(
    "pra_plot_", name, "_",
    format(Sys.time(), "%H%M%S"), ".png"
  ))
  grDevices::png(plot_path, width = width, height = height, res = 100)
  tryCatch(plot_fn(), finally = grDevices::dev.off())
  plot_path
}

#' Generate a base64-encoded HTML img tag from a plot function
#' @keywords internal
plot_to_html <- function(plot_fn, width = 700, height = 450) {
  check_package("base64enc")
  tmp <- tempfile(fileext = ".png")
  on.exit(unlink(tmp), add = TRUE)
  grDevices::png(tmp, width = width, height = height, res = 100)
  tryCatch(plot_fn(), finally = grDevices::dev.off())
  raw_bytes <- readBin(tmp, "raw", file.info(tmp)$size)
  b64 <- base64enc::dataURI(raw_bytes, mime = "image/png")
  paste0('<img src="', b64, '" style="max-width:100%;border-radius:8px;margin-top:8px;">')
}

#' Build an HTML table from name-value pairs
#' @keywords internal
html_result_table <- function(...) {
  pairs <- list(...)
  nms <- names(pairs)
  vals <- vapply(pairs, function(v) {
    if (is.numeric(v)) format(round(v, 4), big.mark = ",", scientific = FALSE) else as.character(v)
  }, character(1))
  rows <- paste0(
    "<tr><td style='padding:4px 12px;font-weight:600;'>", nms,
    "</td><td style='padding:4px 12px;'>", vals, "</td></tr>"
  )
  paste0(
    "<table style='border-collapse:collapse;margin:8px 0;font-size:0.9em;'>",
    paste(rows, collapse = ""), "</table>"
  )
}

#' Build a ContentToolResult or fall back to plain text
#' @keywords internal
tool_result <- function(text, title = NULL, html = NULL) {
  # Try to return rich ContentToolResult for MCP clients that render HTML
  if (!is.null(html)) {
    tryCatch(
      {
        display <- list(html = html)
        if (!is.null(title)) display$title <- title
        ellmer::ContentToolResult(value = text, extra = list(display = display))
      },
      error = function(e) {
        # Fall back to plain text if ContentToolResult not available
        text
      }
    )
  } else {
    text
  }
}

# ---- MCS ----
#' @keywords internal
mcs_tool <- function(num_sims, task_dists_json, cor_mat_json = "null") {
  num_sims <- as.integer(unlist(num_sims))[1]
  if (is.na(num_sims) || num_sims < 1) {
    stop("mcs_tool: num_sims must be a positive integer.", call. = FALSE)
  }
  task_dists <- parse_task_dists(task_dists_json)
  validate_task_dists(task_dists, "mcs_tool")
  cor_mat <- as_r_input(cor_mat_json)
  if (!is.null(cor_mat)) cor_mat <- as.matrix(as.data.frame(cor_mat))
  result <- mcs(num_sims, task_dists, cor_mat)
  .pra_agent_env$last_mcs <- result

  s <- summarize_distribution(result$total_distribution)

  # Plain text for LLM
  text <- paste0(
    "Monte Carlo Simulation Results (n = ", format(num_sims, big.mark = ",", scientific = FALSE), "):\n\n",
    format_distribution(result$total_distribution)
  )

  # Rich HTML display
  html <- tryCatch(
    {
      stats_html <- html_result_table(
        Mean = s$mean, `Std Dev` = s$sd, Min = s$min, Max = s$max,
        P5 = s$percentiles$P5, P25 = s$percentiles$P25,
        P50 = s$percentiles$P50, P75 = s$percentiles$P75,
        P90 = s$percentiles$P90, P95 = s$percentiles$P95
      )
      plot_img <- plot_to_html(function() {
        pra_plot_distribution(result$total_distribution,
          mean = result$total_mean, sd = result$total_sd,
          main = "Monte Carlo Simulation Results",
          xlab = "Total Project Duration/Cost"
        )
      })
      paste0(stats_html, plot_img)
    },
    error = function(e) NULL
  )

  tool_result(text, title = "Monte Carlo Simulation", html = html)
}

# ---- SMM ----
#' @keywords internal
smm_tool <- function(mean_json, var_json, cor_mat_json = "null") {
  means <- as_numeric_input(mean_json)
  vars <- as_numeric_input(var_json)
  cor_mat <- as_r_input(cor_mat_json)
  if (!is.null(cor_mat)) cor_mat <- as.matrix(as.data.frame(cor_mat))
  result <- smm(means, vars, cor_mat)

  text <- paste0(
    "Second Moment Method Results:\n\n",
    format_result_table(
      `Total Mean` = result$total_mean,
      `Total Variance` = result$total_var,
      `Total Std Dev` = result$total_std
    )
  )

  html <- tryCatch(
    {
      html_result_table(
        `Total Mean` = result$total_mean,
        `Total Variance` = result$total_var,
        `Total Std Dev` = result$total_std
      )
    },
    error = function(e) NULL
  )

  tool_result(text, title = "Second Moment Method", html = html)
}

# ---- Contingency ----
#' @keywords internal
contingency_tool <- function(phigh = 0.95, pbase = 0.50) {
  phigh <- as.numeric(phigh)
  pbase <- as.numeric(pbase)
  if (is.null(.pra_agent_env$last_mcs)) {
    return("Error: Run mcs_tool or sra_tool first. Contingency requires Monte Carlo simulation results.")
  }
  result <- contingency(.pra_agent_env$last_mcs, phigh, pbase)

  text <- paste0(
    "Contingency Analysis:\n\n",
    format_result_table(
      `Base Percentile` = paste0("P", pbase * 100),
      `High Percentile` = paste0("P", phigh * 100),
      `Contingency Reserve` = result
    )
  )

  html <- tryCatch(
    {
      html_result_table(
        `Base Percentile` = paste0("P", pbase * 100),
        `High Percentile` = paste0("P", phigh * 100),
        `Contingency Reserve` = result
      )
    },
    error = function(e) NULL
  )

  tool_result(text, title = "Contingency Analysis", html = html)
}

# ---- Sensitivity ----
#' @keywords internal
sensitivity_tool <- function(task_dists_json, cor_mat_json = "null") {
  task_dists <- parse_task_dists(task_dists_json)
  validate_task_dists(task_dists, "sensitivity_tool")
  cor_mat <- as_r_input(cor_mat_json)
  if (!is.null(cor_mat)) cor_mat <- as.matrix(as.data.frame(cor_mat))
  result <- sensitivity(task_dists, cor_mat)
  names(result) <- paste("Task", seq_along(result))

  vals <- vapply(result, function(v) {
    format(round(v, 4), big.mark = ",", scientific = FALSE)
  }, character(1))
  lines <- paste0("  ", formatC(names(result), width = -10), vals)
  text <- paste0(
    "Sensitivity Analysis (variance contribution per task):\n\n",
    paste(lines, collapse = "\n")
  )

  html <- tryCatch(
    {
      # Table
      tbl_args <- as.list(result)
      names(tbl_args) <- names(result)
      tbl_html <- do.call(html_result_table, tbl_args)

      # Tornado chart
      plot_img <- plot_to_html(function() {
        pra_plot_tornado(result,
          main = "Sensitivity Analysis",
          xlab = "Variance Contribution"
        )
      })
      paste0(tbl_html, plot_img)
    },
    error = function(e) NULL
  )

  tool_result(text, title = "Sensitivity Analysis", html = html)
}

# ---- EVM: Composite analysis ----
#' @keywords internal
evm_analysis_tool <- function(bac, schedule_json, time_period, actual_per_complete,
                              actual_costs_json, cumulative = "true") {
  # Coerce scalar params - LLMs may send strings, arrays, or JSON fragments
  bac <- as.numeric(unlist(bac))[1]
  time_period <- as.integer(unlist(time_period))[1]
  actual_per_complete <- as.numeric(unlist(actual_per_complete))[1]
  # Auto-convert integer-like percentages to decimals (e.g. 35 -> 0.35)
  if (!is.na(actual_per_complete) && actual_per_complete > 1 &&
    actual_per_complete <= 100 && actual_per_complete == round(actual_per_complete)) {
    actual_per_complete <- actual_per_complete / 100
  }
  if (is.na(bac) || bac <= 0) {
    stop("evm_analysis_tool: bac must be a positive number.", call. = FALSE)
  }
  if (is.na(time_period) || time_period < 1) {
    stop("evm_analysis_tool: time_period must be a positive integer.", call. = FALSE)
  }
  if (is.na(actual_per_complete) || actual_per_complete < 0 || actual_per_complete > 1) {
    stop("evm_analysis_tool: actual_per_complete must be between 0 and 1.", call. = FALSE)
  }
  schedule <- as_numeric_input(schedule_json)
  if (time_period > length(schedule)) {
    stop(sprintf(
      "evm_analysis_tool: time_period (%d) exceeds schedule length (%d).",
      time_period, length(schedule)
    ), call. = FALSE)
  }
  actual_costs <- as_numeric_input(actual_costs_json)
  cum <- if (is.logical(cumulative)) cumulative else cumulative == "true"

  # Core metrics
  pv_val <- pv(bac, schedule, time_period)
  ev_val <- ev(bac, actual_per_complete)
  ac_val <- ac(actual_costs, time_period, cum)

  # Variances and indices
  sv_val <- sv(ev_val, pv_val)
  cv_val <- cv(ev_val, ac_val)
  spi_val <- spi(ev_val, pv_val)
  cpi_val <- cpi(ev_val, ac_val)

  # Forecasts
  eac_typical <- eac(bac, "typical", cpi = cpi_val)
  eac_atypical <- eac(bac, "atypical", ac = ac_val, ev = ev_val)
  eac_combined <- eac(bac, "combined", cpi = cpi_val, ac = ac_val, ev = ev_val, spi = spi_val)
  etc_val <- etc(bac, ev_val, cpi_val)
  vac_val <- vac(bac, eac_typical)
  tcpi_val <- tcpi(bac, ev_val, ac_val, "bac")
  # Schedule performance in time needs a complete, cumulative plan.
  es_rows <- if (!is.unsorted(schedule) && abs(schedule[length(schedule)] - 1) < 1e-6) {
    es <- earned_schedule(schedule, actual_per_complete, time_period)
    es_pairs(es, "periods")
  }
  es_text <- if (!is.null(es_rows)) {
    paste0("\n\nEarned Schedule:\n", do.call(format_result_table, es_rows))
  }

  text <- paste0(
    "Earned Value Management Analysis:\n\n",
    "Core Metrics:\n",
    format_result_table(`Planned Value (PV)` = pv_val, `Earned Value (EV)` = ev_val, `Actual Cost (AC)` = ac_val),
    "\n\nVariances:\n",
    format_result_table(`Schedule Variance (SV)` = sv_val, `Cost Variance (CV)` = cv_val),
    "\n\nPerformance Indices:\n",
    format_result_table(`Schedule Performance Index (SPI)` = spi_val, `Cost Performance Index (CPI)` = cpi_val),
    "\n\nForecasts:\n",
    format_result_table(
      `EAC (Typical)` = eac_typical, `EAC (Atypical)` = eac_atypical,
      `EAC (Combined)` = eac_combined, `Estimate to Complete (ETC)` = etc_val,
      `Variance at Completion (VAC)` = vac_val, `TCPI (to meet BAC)` = tcpi_val
    ),
    es_text
  )

  html <- tryCatch(
    {
      core_tbl <- html_result_table(
        `Planned Value (PV)` = pv_val, `Earned Value (EV)` = ev_val, `Actual Cost (AC)` = ac_val
      )
      perf_tbl <- html_result_table(
        `Schedule Variance (SV)` = sv_val, `Cost Variance (CV)` = cv_val,
        `SPI` = spi_val, `CPI` = cpi_val
      )
      forecast_tbl <- html_result_table(
        `EAC (Typical)` = eac_typical, `EAC (Atypical)` = eac_atypical,
        `EAC (Combined)` = eac_combined, `ETC` = etc_val,
        `VAC` = vac_val, `TCPI` = tcpi_val
      )

      # Bar chart comparing PV, EV, AC
      plot_img <- plot_to_html(function() {
        vals <- c(pv_val, ev_val, ac_val)
        nms <- c("PV", "EV", "AC")
        cols <- c("#3498db", "#18bc9c", "#e74c3c")
        graphics::barplot(vals,
          names.arg = nms, col = cols, border = "white",
          main = "EVM Core Metrics", ylab = "Value",
          ylim = c(0, max(vals) * 1.15)
        )
        graphics::text(seq(0.7, by = 1.2, length.out = 3), vals,
          labels = format(round(vals), big.mark = ",", scientific = FALSE),
          pos = 3, cex = 0.85, font = 2
        )
      })

      paste0(
        "<h5>Core Metrics</h5>", core_tbl,
        "<h5>Performance</h5>", perf_tbl,
        "<h5>Forecasts</h5>", forecast_tbl,
        if (!is.null(es_rows)) {
          paste0("<h5>Earned Schedule</h5>", do.call(html_result_table, es_rows))
        },
        plot_img
      )
    },
    error = function(e) NULL
  )

  tool_result(text, title = "Earned Value Management", html = html)
}

# ---- EVM: Individual tools ----
#' @keywords internal
pv_tool <- function(bac, schedule_json, time_period) {
  schedule <- as_numeric_input(schedule_json)
  val <- pv(bac, schedule, time_period)
  format_result_table(`Planned Value (PV)` = val)
}

#' @keywords internal
ev_tool <- function(bac, actual_per_complete) {
  val <- ev(bac, actual_per_complete)
  format_result_table(`Earned Value (EV)` = val)
}

#' @keywords internal
ac_tool <- function(actual_costs_json, time_period, cumulative = "true") {
  actual_costs <- as_numeric_input(actual_costs_json)
  cum <- if (is.logical(cumulative)) cumulative else cumulative == "true"
  val <- ac(actual_costs, time_period, cum)
  format_result_table(`Actual Cost (AC)` = val)
}

#' @keywords internal
sv_tool <- function(ev, pv) {
  val <- sv(ev, pv)
  format_result_table(`Schedule Variance (SV)` = val)
}

#' @keywords internal
cv_tool <- function(ev, ac) {
  val <- cv(ev, ac)
  format_result_table(`Cost Variance (CV)` = val)
}

#' @keywords internal
spi_tool <- function(ev, pv) {
  val <- spi(ev, pv)
  format_result_table(`Schedule Performance Index (SPI)` = val)
}

#' @keywords internal
cpi_tool <- function(ev, ac) {
  val <- cpi(ev, ac)
  format_result_table(`Cost Performance Index (CPI)` = val)
}

#' @keywords internal
eac_tool <- function(bac, method = "typical", cpi = NULL, ac = NULL, ev = NULL, spi = NULL) {
  val <- eac(bac, method, cpi, ac, ev, spi)
  paste0(
    format_result_table(`Estimate at Completion (EAC)` = val),
    "\n  Method                          ", method
  )
}

#' @keywords internal
etc_tool <- function(bac, ev, cpi = NULL) {
  val <- etc(bac, ev, cpi)
  format_result_table(`Estimate to Complete (ETC)` = val)
}

#' @keywords internal
vac_tool <- function(bac, eac) {
  val <- vac(bac, eac)
  format_result_table(`Variance at Completion (VAC)` = val)
}

#' @keywords internal
tcpi_tool <- function(bac, ev, ac, target = "bac", eac = NULL) {
  val <- tcpi(bac, ev, ac, target, eac)
  paste0(
    format_result_table(`To-Complete Performance Index (TCPI)` = val),
    "\n  Target                                     ", target
  )
}

# ---- Bayesian tools ----
#' @keywords internal
risk_prob_tool <- function(cause_probs_json, risks_given_causes_json, risks_given_not_causes_json) {
  cause_probs <- as_numeric_input(cause_probs_json)
  rgc <- as_numeric_input(risks_given_causes_json)
  rgnc <- as_numeric_input(risks_given_not_causes_json)
  val <- risk_prob(cause_probs, rgc, rgnc)

  text <- paste0(
    "Bayesian Risk Analysis (Prior):\n\n",
    format_result_table(
      `Risk Probability` = val,
      `Risk Percentage` = paste0(round(val * 100, 2), "%"),
      `Number of Causes` = length(cause_probs)
    )
  )

  html <- tryCatch(
    {
      html_result_table(
        `Risk Probability` = val,
        `Risk Percentage` = paste0(round(val * 100, 2), "%"),
        `Number of Causes` = length(cause_probs)
      )
    },
    error = function(e) NULL
  )

  tool_result(text, title = "Bayesian Risk (Prior)", html = html)
}

#' @keywords internal
risk_post_prob_tool <- function(cause_probs_json, risks_given_causes_json,
                                risks_given_not_causes_json, observed_causes_json) {
  cause_probs <- as_numeric_input(cause_probs_json)
  rgc <- as_numeric_input(risks_given_causes_json)
  rgnc <- as_numeric_input(risks_given_not_causes_json)
  observed <- as_r_input(observed_causes_json)
  observed <- ifelse(is.na(observed), NA, as.logical(observed))
  val <- risk_post_prob(cause_probs, rgc, rgnc, observed)
  obs_labels <- ifelse(is.na(observed), "Unknown", ifelse(observed, "Occurred", "Did not occur"))
  obs_lines <- paste0("  Cause ", seq_along(observed), ": ", obs_labels)

  text <- paste0(
    "Bayesian Risk Analysis (Posterior):\n\n",
    format_result_table(
      `Posterior Risk Probability` = val,
      `Posterior Risk Percentage` = paste0(round(val * 100, 2), "%")
    ),
    "\n\nObservations:\n", paste(obs_lines, collapse = "\n")
  )

  html <- tryCatch(
    {
      obs_args <- as.list(stats::setNames(obs_labels, paste("Cause", seq_along(observed))))
      paste0(
        html_result_table(
          `Posterior Probability` = val,
          `Posterior Percentage` = paste0(round(val * 100, 2), "%")
        ),
        "<h5>Observations</h5>",
        do.call(html_result_table, obs_args)
      )
    },
    error = function(e) NULL
  )

  tool_result(text, title = "Bayesian Risk (Posterior)", html = html)
}

#' @keywords internal
cost_pdf_tool <- function(num_sims, risk_probs_json, means_given_risks_json,
                          sds_given_risks_json, base_cost = 0) {
  num_sims <- as.integer(unlist(num_sims))[1]
  base_cost <- as.numeric(unlist(base_cost))[1]
  risk_probs <- as_numeric_input(risk_probs_json)
  means <- as_numeric_input(means_given_risks_json)
  sds <- as_numeric_input(sds_given_risks_json)
  result <- cost_pdf(num_sims, risk_probs, means, sds, base_cost)
  .pra_agent_env$last_cost_pdf <- result

  text <- paste0(
    "Prior Cost Distribution (n = ", format(num_sims, big.mark = ",", scientific = FALSE),
    ", base cost = ", format(base_cost, big.mark = ",", scientific = FALSE), "):\n\n",
    format_distribution(result)
  )

  html <- tryCatch(
    {
      s <- summarize_distribution(result)
      tbl <- html_result_table(
        Mean = s$mean, `Std Dev` = s$sd, P50 = s$percentiles$P50,
        P90 = s$percentiles$P90, P95 = s$percentiles$P95
      )
      tbl
    },
    error = function(e) NULL
  )

  tool_result(text, title = "Prior Cost Distribution", html = html)
}

#' @keywords internal
cost_post_pdf_tool <- function(num_sims, observed_risks_json, means_given_risks_json,
                               sds_given_risks_json, base_cost = 0,
                               risk_probs_json = NULL) {
  num_sims <- as.integer(unlist(num_sims))[1]
  base_cost <- as.numeric(unlist(base_cost))[1]
  observed <- as_r_input(observed_risks_json)
  observed <- ifelse(is.na(observed), NA, as.logical(observed))
  means <- as_numeric_input(means_given_risks_json)
  sds <- as_numeric_input(sds_given_risks_json)
  risk_probs <- if (is.null(risk_probs_json)) {
    NULL
  } else {
    as_numeric_input(risk_probs_json)
  }
  result <- cost_post_pdf(num_sims, observed, means, sds, base_cost, risk_probs)
  .pra_agent_env$last_cost_post_pdf <- result

  text <- paste0(
    "Posterior Cost Distribution (n = ", format(num_sims, big.mark = ",", scientific = FALSE),
    ", base cost = ", format(base_cost, big.mark = ",", scientific = FALSE), "):\n\n",
    format_distribution(result)
  )

  html <- tryCatch(
    {
      s <- summarize_distribution(result)
      html_result_table(
        Mean = s$mean, `Std Dev` = s$sd, P50 = s$percentiles$P50,
        P90 = s$percentiles$P90, P95 = s$percentiles$P95
      )
    },
    error = function(e) NULL
  )

  tool_result(text, title = "Posterior Cost Distribution", html = html)
}

# ---- Sigmoidal (composite) ----
#' @keywords internal
fit_and_predict_sigmoidal_tool <- function(x_json, y_json, model_type,
                                           predict_x_json = NULL, conf_level = NULL) {
  x <- as_numeric_input(x_json)
  y <- as_numeric_input(y_json)
  data <- data.frame(x = x, y = y)

  fit <- fit_sigmoidal(data, "x", "y", model_type)
  coefficients <- stats::coef(fit)

  predict_x <- as_numeric_input(predict_x_json)
  if (is.null(predict_x)) predict_x <- x

  if (is.null(conf_level) || is.na(conf_level)) {
    preds <- predict_sigmoidal(fit, predict_x, model_type)
  } else {
    preds <- predict_sigmoidal(fit, predict_x, model_type, conf_level)
  }

  # Format coefficients
  coef_lines <- paste0(
    "  ", formatC(names(coefficients), width = -10),
    format(round(unname(coefficients), 6), big.mark = ",", scientific = FALSE)
  )

  # Format predictions table
  pred_df <- data.frame(x = predict_x, predicted = round(preds, 4))
  pred_lines <- paste(capture_wide(print(pred_df, row.names = FALSE)), collapse = "\n")

  text <- paste0(
    "Learning Curve Fit (", model_type, " model):\n\n",
    "Coefficients:\n", paste(coef_lines, collapse = "\n"),
    "\n\nPredictions:\n", pred_lines
  )

  html <- tryCatch(
    {
      # Coefficients table
      coef_args <- as.list(unname(coefficients))
      names(coef_args) <- names(coefficients)
      coef_tbl <- do.call(html_result_table, coef_args)

      # Learning curve plot with data + fitted curve
      plot_img <- plot_to_html(function() {
        graphics::plot(x, y,
          pch = 19, col = "#2c3e50",
          main = paste0("Learning Curve (", model_type, ")"),
          xlab = "x", ylab = "y"
        )
        fine_x <- seq(min(x), max(x), length.out = 200)
        fine_y <- predict_sigmoidal(fit, fine_x, model_type)
        graphics::lines(fine_x, fine_y, col = "#18bc9c", lwd = 2)
        if (length(predict_x) > 0) {
          graphics::points(predict_x, preds, pch = 4, col = "#e74c3c", cex = 1.2, lwd = 2)
        }
        graphics::legend("bottomright",
          legend = c("Data", "Fitted curve", "Predictions"),
          col = c("#2c3e50", "#18bc9c", "#e74c3c"),
          pch = c(19, NA, 4), lty = c(NA, 1, NA), lwd = c(NA, 2, 2),
          cex = 0.8, bg = "white"
        )
      })

      paste0("<h5>Coefficients</h5>", coef_tbl, plot_img)
    },
    error = function(e) NULL
  )

  tool_result(text, title = paste0("Learning Curve (", model_type, ")"), html = html)
}

# ---- DSM tools ----
#' @keywords internal
parent_dsm_tool <- function(matrix_json) {
  mat <- as_r_input(matrix_json)
  if (!is.matrix(mat)) mat <- as.matrix(as.data.frame(mat))
  result <- parent_dsm(mat)
  result_mat <- result$matrix
  lines <- paste(capture_wide(print(result_mat)), collapse = "\n")

  text <- paste0("Parent DSM (Resource-Task Dependencies):\n\n", lines)

  html <- tryCatch(
    {
      paste0(
        "<pre style='font-size:0.85em;background:#f8f9fa;padding:10px;border-radius:6px;'>",
        lines, "</pre>"
      )
    },
    error = function(e) NULL
  )

  tool_result(text, title = "Parent DSM", html = html)
}

#' @keywords internal
grandparent_dsm_tool <- function(s_matrix_json, r_matrix_json) {
  s_mat <- as_r_input(s_matrix_json)
  if (!is.matrix(s_mat)) s_mat <- as.matrix(as.data.frame(s_mat))
  r_mat <- as_r_input(r_matrix_json)
  if (!is.matrix(r_mat)) r_mat <- as.matrix(as.data.frame(r_mat))
  result <- grandparent_dsm(s_mat, r_mat)
  result_mat <- result$matrix
  lines <- paste(capture_wide(print(result_mat)), collapse = "\n")

  text <- paste0("Grandparent DSM (Risk-Resource-Task Dependencies):\n\n", lines)

  html <- tryCatch(
    {
      paste0(
        "<pre style='font-size:0.85em;background:#f8f9fa;padding:10px;border-radius:6px;'>",
        lines, "</pre>"
      )
    },
    error = function(e) NULL
  )

  tool_result(text, title = "Grandparent DSM", html = html)
}


# ---- Schedule tools ----

# Internal: parse a JSON array of objects (or accept an R list or data frame)
# into a list of named lists, keeping nested objects such as distributions.
parse_json_records <- function(x, param_name, tool_name) {
  if (is.null(x)) return(NULL)
  if (is.data.frame(x)) {
    return(lapply(seq_len(nrow(x)), function(i) as.list(x[i, , drop = FALSE])))
  }
  if (is.list(x)) return(x)
  if (!is.character(x) || length(x) != 1) {
    stop(sprintf("%s: %s must be a JSON array of objects.", tool_name, param_name), call. = FALSE)
  }
  txt <- trimws(gsub("\u201c|\u201d", "\"", x))
  if (txt %in% c("", "null", "[]")) return(NULL)
  check_package("jsonlite")
  out <- tryCatch(
    jsonlite::fromJSON(txt, simplifyVector = FALSE),
    error = function(e) {
      stop(sprintf("%s: invalid JSON for %s: %s", tool_name, param_name, e$message),
           call. = FALSE)
    }
  )
  if (!is.list(out) || (length(out) > 0 && !is.list(out[[1]]))) {
    stop(sprintf("%s: %s must be a JSON array of objects.", tool_name, param_name), call. = FALSE)
  }
  out
}

# Internal: one column of a record list, with `default` where a field is
# missing or null.
record_field <- function(records, field, default = NA) {
  vapply(records, function(r) {
    v <- r[[field]]
    if (is.null(v) || length(v) == 0) return(default)
    if (is.character(default)) as.character(v[[1]]) else as.numeric(v[[1]])
  }, FUN.VALUE = if (is.character(default)) character(1) else numeric(1))
}

# Internal: build a project_schedule() from the JSON arguments of the schedule
# tools.
schedule_from_json <- function(activities_json, links_json, resources_json,
                               assignments_json, risks_json = "null",
                               cor_mat_json = "null", time_unit = "periods",
                               tool_name = "cpm_tool", calendar_json = "null",
                               progress_json = "null", risk_net_json = "null") {
  acts <- parse_json_records(activities_json, "activities_json", tool_name)
  if (length(acts) == 0) {
    stop(tool_name, ": activities_json must list at least one activity.", call. = FALSE)
  }
  activities <- data.frame(
    id = record_field(acts, "id", NA_character_),
    name = record_field(acts, "name", NA_character_),
    duration = record_field(acts, "duration", NA_real_),
    fixed_cost = record_field(acts, "fixed_cost", 0),
    start_no_earlier = record_field(acts, "start_no_earlier", NA_character_),
    deadline = record_field(acts, "deadline", NA_character_),
    stringsAsFactors = FALSE
  )
  dists <- lapply(acts, `[[`, "dist")
  has_dist <- !vapply(dists, is.null, logical(1))
  duration_dists <- if (any(has_dist)) {
    stats::setNames(dists[has_dist], activities$id[has_dist])
  }

  lks <- parse_json_records(links_json, "links_json", tool_name)
  links <- if (length(lks) > 0) {
    data.frame(
      source = record_field(lks, "source", NA_character_),
      target = record_field(lks, "target", NA_character_),
      type = record_field(lks, "type", "FS"),
      lag = record_field(lks, "lag", 0),
      stringsAsFactors = FALSE
    )
  }

  res <- parse_json_records(resources_json, "resources_json", tool_name)
  resources <- NULL
  productivity_dists <- NULL
  if (length(res) > 0) {
    resources <- data.frame(
      id = record_field(res, "id", NA_character_),
      capacity = record_field(res, "capacity", NA_real_),
      rate = record_field(res, "rate", 0),
      stringsAsFactors = FALSE
    )
    prod <- lapply(res, `[[`, "productivity")
    has_prod <- !vapply(prod, is.null, logical(1))
    if (any(has_prod)) {
      productivity_dists <- stats::setNames(prod[has_prod], resources$id[has_prod])
    }
  }

  asg <- parse_json_records(assignments_json, "assignments_json", tool_name)
  assignments <- if (length(asg) > 0) {
    data.frame(
      activity = record_field(asg, "activity", NA_character_),
      resource = record_field(asg, "resource", NA_character_),
      units = record_field(asg, "units", 1),
      work = record_field(asg, "work", NA_real_),
      stringsAsFactors = FALSE
    )
  }

  rks <- parse_json_records(risks_json, "risks_json", tool_name)
  risks <- if (length(rks) > 0) {
    lapply(rks, function(r) {
      r$activities <- as.character(unlist(r$activities))
      r
    })
  }

  cor_mat <- as_r_input(cor_mat_json)
  if (!is.null(cor_mat)) cor_mat <- as.matrix(as.data.frame(cor_mat))
  if (!is.null(cor_mat)) dimnames(cor_mat) <- NULL

  calendar <- parse_json_object(calendar_json, "calendar_json", tool_name)
  rnet <- parse_json_object(risk_net_json, "risk_net_json", tool_name)
  proj <- project_schedule(activities, links,
    duration_dists = duration_dists, resources = resources,
    productivity_dists = productivity_dists, assignments = assignments,
    risks = risks, cor_mat = cor_mat,
    time_unit = if (is.null(time_unit) || identical(time_unit, "")) "periods" else time_unit,
    start_date = unlist(calendar$start_date), workdays = unlist(calendar$workdays),
    holidays = unlist(calendar$holidays),
    risk_net = if (!is.null(rnet)) net_from_json(rnet$nodes, tool_name),
    risk_effects = if (length(rnet$effects) > 0) {
      lapply(rnet$effects, function(e) {
        e$resources <- as.character(unlist(e$resources))
        e
      })
    }
  )

  prog <- parse_json_object(progress_json, "progress_json", tool_name)
  if (!is.null(prog)) {
    if (is.null(prog$status)) {
      stop(tool_name, ": progress_json must have a 'status' time or date.", call. = FALSE)
    }
    begun <- prog$activities
    proj <- schedule_update(proj, tool_time(prog$status), if (length(begun) > 0) {
      data.frame(
        activity = record_field(begun, "activity", NA_character_),
        actual_start = record_field(begun, "actual_start", NA_character_),
        actual_finish = record_field(begun, "actual_finish", NA_character_),
        remaining = record_field(begun, "remaining", NA_real_),
        stringsAsFactors = FALSE
      )
    })
  }
  proj
}

# Internal: captured output with room for wide tables, which would otherwise
# wrap and separate a row's columns.
capture_wide <- function(expr) {
  op <- options(width = 200)
  on.exit(options(op))
  utils::capture.output(expr)
}

# Internal: parse a JSON object (or accept a named R list) into a named list.
parse_json_object <- function(x, param_name, tool_name) {
  if (is.null(x) || (is.list(x) && length(x) == 0)) return(NULL)
  if (!is.list(x) && !is.null(names(x))) x <- as.list(x)
  if (!is.list(x)) {
    txt <- trimws(gsub("\u201c|\u201d", "\"", paste(x, collapse = "")))
    if (txt %in% c("", "null", "{}")) return(NULL)
    check_package("jsonlite")
    x <- tryCatch(
      jsonlite::fromJSON(txt, simplifyVector = FALSE),
      error = function(e) {
        stop(sprintf("%s: invalid JSON for %s: %s", tool_name, param_name, e$message),
             call. = FALSE)
      }
    )
  }
  if (!is.list(x) || is.null(names(x))) {
    stop(sprintf("%s: %s must be a JSON object.", tool_name, param_name), call. = FALSE)
  }
  x
}

# Internal: a time argument that may be a number or a date.
tool_time <- function(v) {
  v <- unlist(v)
  if (is.null(v) || identical(v, "") || identical(v, "null")) return(NULL)
  num <- suppressWarnings(as.numeric(v[1]))
  if (!is.na(num)) return(num)
  d <- as.Date(as.character(v[1]), format = "%Y-%m-%d")
  if (is.na(d)) {
    stop("'", v[1], "' is neither a number nor a date like 2027-03-01.", call. = FALSE)
  }
  d
}

# Internal: build a prob_net() from JSON nodes {id, dist}. The links follow from
# the distributions, and nodes are put in an order that respects them.
net_from_json <- function(nodes, tool_name) {
  if (length(nodes) == 0) {
    stop(tool_name, ": the risk network must list at least one node.", call. = FALSE)
  }
  flatten <- function(d) {
    for (f in c("values", "probs", "nodes")) if (!is.null(d[[f]])) d[[f]] <- unlist(d[[f]])
    for (f in c("true_dist", "false_dist")) if (!is.null(d[[f]])) d[[f]] <- flatten(d[[f]])
    d
  }
  ids <- record_field(nodes, "id", NA_character_)
  dists <- lapply(nodes, function(n) flatten(n$dist))
  if (anyNA(ids) || any(vapply(dists, is.null, logical(1)))) {
    stop(tool_name, ": every network node needs an 'id' and a 'dist'.", call. = FALSE)
  }
  names(dists) <- ids
  parents <- declared_parents(dists)
  links <- data.frame(
    source = as.character(unlist(parents)), target = rep(names(parents), lengths(parents)),
    stringsAsFactors = FALSE
  )
  if (all(links$source %in% ids)) {
    ord <- sched_topo_order(ids, match(links$source, ids), match(links$target, ids))
    ids <- ids[ord]
  }
  prob_net(data.frame(id = ids, stringsAsFactors = FALSE), links, dists[ids])
}

# Internal: interpret a "true"/"false" tool flag.
tool_flag <- function(x) {
  isTRUE(as.logical(unlist(x))[1])
}

#' @keywords internal
cpm_tool <- function(activities_json, links_json = "null", resources_json = "null",
                     assignments_json = "null", level = "false",
                     time_unit = "periods", calendar_json = "null",
                     progress_json = "null") {
  proj <- schedule_from_json(activities_json, links_json, resources_json,
    assignments_json, time_unit = time_unit, tool_name = "cpm_tool",
    calendar_json = calendar_json, progress_json = progress_json
  )
  result <- cpm(proj, level = tool_flag(level))
  .pra_agent_env$last_plan <- result
  tab <- result$activities
  tab$name <- NULL
  num <- vapply(tab, is.numeric, logical(1))
  tab[num] <- lapply(tab[num], function(v) round(v, 3))
  if (result$leveled) tab[c("LS", "LF", "total_float", "free_float")] <- NULL
  lines <- paste(capture_wide(print(tab, row.names = FALSE)), collapse = "\n")

  finish_text <- paste(c(format(round(result$finish, 3)), proj$time_unit,
                         sched_date_note(result$finish, proj)), collapse = " ")
  text <- paste0(
    "Critical Path Method", if (result$leveled) " (resource-leveled)", ":\n\n",
    format_result_table(
      `Project Finish` = finish_text,
      `Critical Path` = paste(result$critical_path, collapse = " -> "),
      `Deterministic Cost` = result$cost
    ),
    "\n\nActivity Schedule:\n", lines
  )

  html <- tryCatch(
    {
      paste0(
        html_result_table(
          `Project Finish` = finish_text,
          `Critical Path` = paste(result$critical_path, collapse = " &rarr; "),
          `Deterministic Cost` = result$cost
        ),
        plot_to_html(function() plot(result))
      )
    },
    error = function(e) NULL
  )

  tool_result(text, title = "Critical Path Method", html = html)
}

#' @keywords internal
sra_tool <- function(num_sims, activities_json, links_json = "null",
                     resources_json = "null", assignments_json = "null",
                     risks_json = "null", cor_mat_json = "null",
                     level = "false", time_unit = "periods",
                     calendar_json = "null", progress_json = "null",
                     risk_net_json = "null") {
  num_sims <- as.integer(unlist(num_sims))[1]
  if (is.na(num_sims) || num_sims < 2) {
    stop("sra_tool: num_sims must be an integer of at least 2.", call. = FALSE)
  }
  proj <- schedule_from_json(activities_json, links_json, resources_json,
    assignments_json, risks_json, cor_mat_json,
    time_unit = time_unit, tool_name = "sra_tool", calendar_json = calendar_json,
    progress_json = progress_json, risk_net_json = risk_net_json
  )
  result <- sra(proj, num_sims = num_sims, level = tool_flag(level))
  # Stored where contingency_tool looks for the latest simulation.
  .pra_agent_env$last_mcs <- result
  .pra_agent_env$last_plan <- result$deterministic

  tu <- proj$time_unit
  pc <- result$percentiles
  act <- result$activity_stats
  act <- act[order(-ifelse(is.na(act$cruciality), -Inf, act$cruciality), -act$criticality), ]
  act_tab <- data.frame(
    id = act$id,
    criticality = round(act$criticality, 3),
    cruciality = round(act$cruciality, 3),
    finish_p50 = round(act$finish_p50, 2),
    finish_p90 = round(act$finish_p90, 2)
  )
  if ("prob_deadline" %in% names(act)) act_tab$prob_deadline <- round(act$prob_deadline, 3)
  act_lines <- paste(capture_wide(print(act_tab, row.names = FALSE)), collapse = "\n")
  risk_table <- function(rk, title) {
    if (is.null(rk) || nrow(rk) == 0) return("")
    rk <- rk[order(rk$rank), ]
    # Leveled runs have no effects, so drop the empty columns.
    rk <- rk[, !vapply(rk, function(v) all(is.na(v)), logical(1)), drop = FALSE]
    money <- grepl("^(cost_effect|conditional_cost)", names(rk))
    num <- vapply(rk, is.numeric, logical(1))
    rk[num & money] <- lapply(rk[num & money], round, 0)
    rk[num & !money] <- lapply(rk[num & !money], round, 3)
    paste0("\n\n", title, ":\n",
           paste(capture_wide(print(rk, row.names = FALSE)), collapse = "\n"))
  }
  risk_lines <- paste0(
    risk_table(result$risk_stats, "Risk Events"),
    risk_table(result$risk_net_stats, "Risk Network Nodes")
  )
  if (nzchar(risk_lines)) {
    risk_lines <- paste0(
      risk_lines, "\n\nfinish_effect and cost_effect are the P80 saved by preventing ",
      "the risk; conditional impacts are the mean when it occurs minus the mean when ",
      "it does not, and overstate risks that share a cause."
    )
  }
  has_cost <- any(result$cost_distribution != 0)
  summary_pairs <- list(
    Iterations = format(num_sims, big.mark = ",", scientific = FALSE),
    `Deterministic Finish` = paste(format(round(result$deterministic$finish, 3)), tu),
    `P(meet deterministic)` = sprintf("%.1f%%", 100 * result$prob_deterministic),
    `Mean Finish` = result$total_mean,
    `Finish SD` = result$total_sd,
    `P10 Finish` = pc[["10%"]], `P50 Finish` = pc[["50%"]],
    `P80 Finish` = pc[["80%"]], `P90 Finish` = pc[["90%"]]
  )
  if (sched_is_dated(proj)) {
    summary_pairs <- c(summary_pairs, list(
      `Deterministic Finish Date` = sched_date_label(result$deterministic$finish, proj),
      `P50 Finish Date` = sched_date_label(pc[["50%"]], proj),
      `P80 Finish Date` = sched_date_label(pc[["80%"]], proj)
    ))
  }
  if (has_cost) {
    cp <- result$cost_percentiles
    summary_pairs <- c(summary_pairs, list(
      `Deterministic Cost` = result$deterministic$cost,
      `P50 Cost` = cp[["50%"]], `P80 Cost` = cp[["80%"]], `P90 Cost` = cp[["90%"]]
    ))
  }

  text <- paste0(
    "Schedule Risk Analysis", if (result$leveled) " (resource-leveled)", ":\n\n",
    do.call(format_result_table, summary_pairs),
    "\n\nActivities (by cruciality):\n", act_lines, risk_lines
  )

  html <- tryCatch(
    {
      paste0(
        do.call(html_result_table, summary_pairs),
        plot_to_html(function() plot(result, type = "cdf")),
        plot_to_html(function() plot(result, type = "gantt"))
      )
    },
    error = function(e) NULL
  )

  tool_result(text, title = "Schedule Risk Analysis", html = html)
}

# ---- Joint cost and schedule confidence ----
#' @keywords internal
joint_confidence_tool <- function(finish = NULL, cost = NULL, confidence = 0.70) {
  last <- .pra_agent_env$last_mcs
  if (!inherits(last, "sra")) {
    return("Error: Run sra_tool first. Joint confidence requires schedule risk analysis results.")
  }
  if (all(last$cost_distribution == 0)) {
    return(paste(
      "Error: The last schedule carries no cost. Re-run sra_tool with resource",
      "rates, fixed costs or risk cost impacts."
    ))
  }
  num <- function(v) if (is.null(v)) NULL else as.numeric(unlist(v))
  if (is.null(confidence)) confidence <- 0.70
  result <- joint_confidence(last, finish = tool_time(finish), cost = num(cost),
                             confidence = num(confidence))

  tu <- result$time_unit
  lvl <- sprintf("%g%%", 100 * result$confidence)
  pairs <- list(
    `Target Finish` = paste(format(round(result$finish_target, 3)), tu),
    `Target Cost` = result$cost_target,
    `P(meet finish)` = sprintf("%.1f%%", 100 * result$prob_finish),
    `P(meet cost)` = sprintf("%.1f%%", 100 * result$prob_cost),
    `P(meet both)` = sprintf("%.1f%%", 100 * result$prob_joint)
  )
  pairs[[paste("Finish for", lvl, "joint confidence")]] <-
    paste(format(round(result$pair$finish, 3)), tu)
  pairs[[paste("Cost for", lvl, "joint confidence")]] <- result$pair$cost

  text <- paste0("Joint Cost and Schedule Confidence:\n\n",
                 do.call(format_result_table, pairs))
  html <- tryCatch(
    paste0(do.call(html_result_table, pairs), plot_to_html(function() plot(result))),
    error = function(e) NULL
  )
  tool_result(text, title = "Joint Cost and Schedule Confidence", html = html)
}


# ---- Risk response comparison ----
#' @keywords internal
sra_intervene_tool <- function(responses_json, response_costs_json = "null", num_sims = NULL) {
  last <- .pra_agent_env$last_mcs
  if (!inherits(last, "sra")) {
    return("Error: Run sra_tool first. Comparing responses requires a schedule with risks.")
  }
  do <- parse_json_object(responses_json, "responses_json", "sra_intervene_tool")
  if (is.null(do)) {
    stop("sra_intervene_tool: responses_json must give at least one response.", call. = FALSE)
  }
  # A single response given without a name of its own.
  if (!any(vapply(do, is.list, logical(1)))) do <- list(Response = do)
  costs <- parse_json_object(response_costs_json, "response_costs_json", "sra_intervene_tool")
  num_sims <- as.integer(unlist(num_sims))
  result <- sra_intervene(last$project,
    do = do, level = last$leveled,
    num_sims = if (length(num_sims) == 0 || is.na(num_sims[1])) last$num_sims else num_sims[1],
    response_cost = if (is.null(costs)) 0 else unlist(costs)
  )

  text <- paste(capture_wide(print(result)), collapse = "\n")
  html <- tryCatch(
    paste0("<pre>", text, "</pre>", plot_to_html(function() plot(result))),
    error = function(e) NULL
  )
  tool_result(text, title = "Risk Response Comparison", html = html)
}

# ---- Earned value against a schedule ----
# Internal: earned schedule measures as labelled table rows.
es_pairs <- function(es, unit, project = NULL) {
  num <- function(v) paste(format(round(v, 2)), unit)
  rows <- list(
    `Earned Schedule (ES)` = num(es$es),
    `Schedule Variance, time (SV(t))` = num(es$sv_t),
    `Schedule Performance, time (SPI(t))` = es$spi_t,
    `Planned Duration` = num(es$planned_duration)
  )
  rows$`Forecast Duration (EAC(t))` <- if (is.na(es$eac_t)) "undefined" else num(es$eac_t)
  if (!is.null(project) && !is.na(es$eac_t) && sched_is_dated(project)) {
    rows$`Forecast Finish Date` <- sched_date_label(es$eac_t, project)
  }
  rows
}

#' @keywords internal
earned_value_tool <- function(at, percent_complete_json, actual_cost_json) {
  plan <- .pra_agent_env$last_plan
  if (is.null(plan)) {
    return("Error: Run cpm_tool or sra_tool first. Earned value is measured against that plan.")
  }
  pct <- unlist(parse_json_object(percent_complete_json, "percent_complete_json",
                                  "earned_value_tool"))
  if (is.null(pct)) {
    stop("earned_value_tool: percent_complete_json must name at least one activity.",
         call. = FALSE)
  }
  cost <- suppressWarnings(as.numeric(actual_cost_json))
  if (length(cost) != 1 || is.na(cost) || !is.null(names(actual_cost_json))) {
    cost <- unlist(parse_json_object(actual_cost_json, "actual_cost_json", "earned_value_tool"))
  }
  r <- earned_value(plan, at = tool_time(at), percent_complete = pct, actual_cost = cost)

  show <- function(v) if (is.na(v)) "undefined" else v
  pairs <- list(
    `Budget at Completion (BAC)` = r$bac, `Planned Value (PV)` = r$pv,
    `Earned Value (EV)` = r$ev, `Actual Cost (AC)` = r$ac,
    `Cost Variance (CV)` = r$cv, `Cost Performance Index (CPI)` = show(r$cpi),
    `Estimate at Completion (EAC)` = show(r$eac), `Schedule Variance (SV)` = r$sv,
    `Schedule Performance Index (SPI)` = show(r$spi)
  )
  pairs <- c(pairs, es_pairs(r$schedule, r$project$time_unit, r$project))
  behind <- summary(r)$behind
  text <- paste0(
    "Earned Value Management Against the Schedule:\n\n", do.call(format_result_table, pairs),
    if (nrow(behind) > 0) {
      paste0("\n\nActivities behind plan: ", paste(behind$id, collapse = ", "))
    }
  )
  html <- tryCatch(
    paste0(do.call(html_result_table, pairs), plot_to_html(function() plot(r))),
    error = function(e) NULL
  )
  tool_result(text, title = "Earned Value Against a Schedule", html = html)
}

# ---- Probabilistic risk network ----
#' @keywords internal
prob_net_tool <- function(nodes_json, observe_json = "null", do_json = "null",
                          num_sims = 10000) {
  name <- "prob_net_tool"
  net <- net_from_json(parse_json_records(nodes_json, "nodes_json", name), name)
  n <- as.integer(unlist(num_sims))[1]
  if (is.na(n) || n < 1 || n > 1e6) {
    stop(name, ": num_sims must be between 1 and 1000000.", call. = FALSE)
  }
  see <- parse_json_object(observe_json, "observe_json", name)
  do <- parse_json_object(do_json, "do_json", name)
  if (!is.null(see) && !is.null(do)) {
    stop(name, ": give observe_json or do_json, not both.", call. = FALSE)
  }
  ids <- as.character(net$nodes$id)
  unknown <- setdiff(names(c(see, do)), ids)
  if (length(unknown) > 0) {
    stop(name, ": unknown node(s): ", paste(unknown, collapse = ", "), call. = FALSE)
  }

  noise <- prob_net_noise(net, n)
  cases <- list(Baseline = prob_net_eval(net, noise))
  if (!is.null(see)) {
    cases$Observed <- stats::setNames(
      as.list(prob_net_learn(net, lapply(see, as.numeric), num_samples = n)), ids)
  }
  if (!is.null(do)) cases$Intervention <- prob_net_eval(net, noise, lapply(do, as.numeric))

  stats_for <- function(v) {
    if (all(v %in% c(0, 1))) return(sprintf("P(=1) %.1f%%", 100 * mean(v)))
    q <- stats::quantile(v, c(0.1, 0.5, 0.9), names = FALSE)
    sprintf("mean %s (P10 %s, P50 %s, P90 %s)", format(signif(mean(v), 4)),
            format(signif(q[1], 4)), format(signif(q[2], 4)), format(signif(q[3], 4)))
  }
  tab <- data.frame(node = ids, stringsAsFactors = FALSE)
  for (k in names(cases)) tab[[k]] <- vapply(ids, function(i) stats_for(cases[[k]][[i]]), "")
  given <- function(v) paste(names(v), unlist(v), sep = " = ", collapse = ", ")
  text <- paste0(
    "Probabilistic Risk Network (", format(n, big.mark = ",", scientific = FALSE), " samples)",
    if (!is.null(see)) paste0("\nObserved: ", given(see)),
    if (!is.null(do)) paste0("\nIntervention: do(", given(do), ")"),
    "\n\n", paste(capture_wide(print(tab, row.names = FALSE, right = FALSE)),
                  collapse = "\n")
  )
  html <- tryCatch(
    paste0("<pre>", text, "</pre>", plot_to_html(function() plot(net))),
    error = function(e) NULL
  )
  tool_result(text, title = "Probabilistic Risk Network", html = html)
}
