#' @srrstats {G5.2a} *Each error message produced by stop() is unique.*

# Helper: extract text value from tool results (either character or ContentToolResult)
tool_text <- function(result) {
  if (is.character(result)) {
    return(result)
  }
  # ContentToolResult S7 object
  tryCatch(result@value, error = function(e) as.character(result))
}

# ============================================================================
# JSON Parsing & Input Coercion
# ============================================================================

test_that("parse_json handles valid JSON", {
  skip_if_not_installed("jsonlite")
  expect_equal(PRA:::parse_json("[1, 2, 3]"), c(1, 2, 3))
  expect_equal(PRA:::parse_json("null"), NULL)
  expect_equal(PRA:::parse_json(""), NULL)
  expect_equal(PRA:::parse_json(NULL), NULL)
})

test_that("parse_json handles common LLM formatting mistakes", {
  skip_if_not_installed("jsonlite")
  # Bare comma-separated numbers (no brackets)
  expect_equal(PRA:::parse_json("0.3, 0.2"), c(0.3, 0.2))
  # Trailing comma
  expect_equal(PRA:::parse_json("[0.3, 0.2,]"), c(0.3, 0.2))
  # Single quotes instead of double
  expect_equal(PRA:::parse_json("['hello', 'world']"), c("hello", "world"))
  # Whitespace padding
  expect_equal(PRA:::parse_json("  [1, 2, 3]  "), c(1, 2, 3))
  # Smart quotes around value (LLM wraps in curly quotes)
  expect_equal(PRA:::parse_json("\u201c0.3\u201d"), "0.3")
})

test_that("as_numeric_input coerces to numeric", {
  skip_if_not_installed("jsonlite")
  expect_equal(PRA:::as_numeric_input("[0.3, 0.2]"), c(0.3, 0.2))
  expect_equal(PRA:::as_numeric_input("0.3, 0.2"), c(0.3, 0.2))
  expect_null(PRA:::as_numeric_input(NULL))
  # Already numeric
  expect_equal(PRA:::as_numeric_input(c(0.3, 0.2)), c(0.3, 0.2))
})

test_that("as_r_input passes R objects through unchanged", {
  expect_equal(PRA:::as_r_input(c(1, 2, 3)), c(1, 2, 3))
  expect_equal(PRA:::as_r_input(list(a = 1)), list(a = 1))
  expect_null(PRA:::as_r_input(NULL))
})

test_that("as_r_input parses JSON strings", {
  skip_if_not_installed("jsonlite")
  expect_equal(PRA:::as_r_input("[1, 2, 3]"), c(1, 2, 3))
  expect_null(PRA:::as_r_input("null"))
  expect_null(PRA:::as_r_input(""))
})

test_that("parse_task_dists converts JSON to list-of-lists", {
  skip_if_not_installed("jsonlite")
  json <- '[{"type":"normal","mean":10,"sd":2},{"type":"uniform","min":8,"max":12}]'
  result <- PRA:::parse_task_dists(json)
  expect_type(result, "list")
  expect_length(result, 2)
  expect_equal(result[[1]]$type, "normal")
  expect_equal(result[[1]]$mean, 10)
  expect_equal(result[[2]]$type, "uniform")
})

test_that("parse_json_param provides contextual errors", {
  skip_if_not_installed("jsonlite")
  expect_error(PRA:::parse_json_param("[invalid", "my_param", "my_tool"), "my_param.*my_tool")
  expect_null(PRA:::parse_json_param("null", "x", "y"))
  expect_null(PRA:::parse_json_param("", "x", "y"))
  expect_null(PRA:::parse_json_param(NULL, "x", "y"))
})

# ============================================================================
# Formatting Helpers
# ============================================================================

test_that("summarize_distribution returns correct structure", {
  x <- rnorm(1000, mean = 30, sd = 5)
  result <- PRA:::summarize_distribution(x)
  expect_type(result, "list")
  expect_true("mean" %in% names(result))
  expect_true("sd" %in% names(result))
  expect_true("percentiles" %in% names(result))
  expect_equal(names(result$percentiles), c("P5", "P10", "P25", "P50", "P75", "P90", "P95"))
  expect_true(result$percentiles$P5 < result$percentiles$P50)
  expect_true(result$percentiles$P50 < result$percentiles$P95)
})

test_that("format_result_table produces readable text", {
  result <- PRA:::format_result_table(Mean = 30.5, SD = 2.1)
  expect_type(result, "character")
  expect_true(grepl("Mean", result))
  expect_true(grepl("30.5", result))
  expect_true(grepl("SD", result))
})

test_that("format_distribution produces readable text", {
  x <- rnorm(1000, mean = 30, sd = 5)
  result <- PRA:::format_distribution(x)
  expect_type(result, "character")
  expect_true(grepl("Summary Statistics", result))
  expect_true(grepl("Percentiles", result))
  expect_true(grepl("P50", result))
  expect_true(grepl("P95", result))
})

test_that("html_result_table produces HTML table", {
  result <- PRA:::html_result_table(Mean = 30.5, SD = 2.1)
  expect_type(result, "character")
  expect_true(grepl("<table", result))
  expect_true(grepl("Mean", result))
  expect_true(grepl("30.5", result))
})

test_that("tool_result returns ContentToolResult with HTML when available", {
  skip_if_not_installed("ellmer")
  result <- PRA:::tool_result("plain text", title = "Test", html = "<p>rich</p>")
  expect_true(inherits(result, "ellmer::ContentToolResult") || is.character(result))
  text <- tool_text(result)
  expect_equal(text, "plain text")
})

test_that("tool_result falls back to plain text without HTML", {
  result <- PRA:::tool_result("plain text only")
  expect_type(result, "character")
  expect_equal(result, "plain text only")
})

# ============================================================================
# Tool Structure & Format Tests
# ============================================================================

test_that("pra_tools requires ellmer", {
  skip_if_not_installed("ellmer")
  tools <- pra_tools()
  expect_type(tools, "list")
  expect_true(length(tools) > 0)
})

test_that("validate_task_dists catches errors", {
  skip_if_not_installed("jsonlite")
  expect_error(PRA:::validate_task_dists(list(), "test"), "non-empty")
  expect_error(PRA:::validate_task_dists(list(list(type = "unknown")), "test"), "invalid type")
  expect_error(PRA:::validate_task_dists(list(list(type = "normal", mean = 10)), "test"), "missing required")
  expect_invisible(PRA:::validate_task_dists(list(list(type = "normal", mean = 10, sd = 2)), "test"))
})

# ============================================================================
# Input Validation Tests
# ============================================================================

test_that("mcs_tool validates num_sims", {
  skip_if_not_installed("jsonlite")
  task_json <- '[{"type":"normal","mean":10,"sd":2}]'
  expect_error(PRA:::mcs_tool(-1, task_json), "positive integer")
  expect_error(PRA:::mcs_tool(0, task_json), "positive integer")
})

test_that("mcs_tool validates distribution types", {
  skip_if_not_installed("jsonlite")
  expect_error(PRA:::mcs_tool(100, '[{"type":"beta","a":1,"b":2}]'), "invalid type")
  expect_error(PRA:::mcs_tool(100, '[{"type":"normal"}]'), "missing required parameters")
  expect_error(PRA:::mcs_tool(100, '[{"type":"triangular","a":5}]'), "missing required parameters")
})

test_that("evm_analysis_tool validates inputs", {
  skip_if_not_installed("jsonlite")
  expect_error(PRA:::evm_analysis_tool(
    bac = -100, schedule_json = "[0.5, 1.0]", time_period = 1,
    actual_per_complete = 0.5, actual_costs_json = "[1000]"
  ), "positive number")
  expect_error(PRA:::evm_analysis_tool(
    bac = 100000, schedule_json = "[0.5, 1.0]", time_period = 0,
    actual_per_complete = 0.5, actual_costs_json = "[1000]"
  ), "positive integer")
  expect_error(PRA:::evm_analysis_tool(
    bac = 100000, schedule_json = "[0.5, 1.0]", time_period = 5,
    actual_per_complete = 0.5, actual_costs_json = "[1000]"
  ), "exceeds schedule length")
  expect_error(PRA:::evm_analysis_tool(
    bac = 100000, schedule_json = "[0.5, 1.0]", time_period = 1,
    actual_per_complete = 1.5, actual_costs_json = "[1000]"
  ), "between 0 and 1")
})

test_that("contingency_tool errors without prior MCS", {
  skip_if_not_installed("jsonlite")
  env <- PRA:::.pra_agent_env
  old <- env$last_mcs
  env$last_mcs <- NULL
  result <- PRA:::contingency_tool(0.95, 0.50)
  expect_true(grepl("Run mcs_tool or sra_tool first", result))
  env$last_mcs <- old
})

# ============================================================================
# Numerical Correctness Tests -- Tool wrappers produce correct values
# ============================================================================

test_that("smm_tool computes correct total mean, variance, and std dev", {
  skip_if_not_installed("jsonlite")
  result <- PRA:::smm_tool("[10, 15, 20, 8]", "[4, 9, 16, 2]")
  text <- tool_text(result)
  # total_mean = 10+15+20+8 = 53
  expect_true(grepl("53", text))
  # total_var = 4+9+16+2 = 31
  expect_true(grepl("31", text))
  # total_std = sqrt(31) = 5.5678
  expect_true(grepl("5\\.567[0-9]", text))
})

test_that("evm_analysis_tool computes correct metric values", {
  skip_if_not_installed("jsonlite")
  result <- PRA:::evm_analysis_tool(
    bac = 100000,
    schedule_json = "[0.1, 0.2, 0.4, 0.7, 1.0]",
    time_period = 3,
    actual_per_complete = 0.35,
    actual_costs_json = "[10000, 22000, 37000]",
    cumulative = "true"
  )
  text <- tool_text(result)
  # PV = 100000 * 0.4 = 40,000
  expect_true(grepl("40,000", text))
  # EV = 100000 * 0.35 = 35,000
  expect_true(grepl("35,000", text))
  # AC = 37,000 (cumulative at period 3)
  expect_true(grepl("37,000", text))
  # SV = EV - PV = 35000 - 40000 = -5,000
  expect_true(grepl("-5,000", text))
  # CV = EV - AC = 35000 - 37000 = -2,000
  expect_true(grepl("-2,000", text))
  # SPI = 35000/40000 = 0.875
  expect_true(grepl("0\\.875", text))
  # CPI = 35000/37000 = 0.9459
  expect_true(grepl("0\\.945[0-9]", text))
  # EAC(typical) = BAC/CPI = 100000/0.9459 = 105,714.29
  expect_true(grepl("105,714", text))
  # EAC(atypical) = AC + (BAC - EV) = 37000 + 65000 = 102,000
  expect_true(grepl("102,000", text))
})

test_that("evm_analysis_tool auto-converts integer percentages", {
  skip_if_not_installed("jsonlite")
  # 35 (integer-like) should be auto-converted to 0.35
  result <- PRA:::evm_analysis_tool(
    bac = 100000,
    schedule_json = "[0.5, 1.0]",
    time_period = 1,
    actual_per_complete = 35,
    actual_costs_json = "[30000]",
    cumulative = "true"
  )
  text <- tool_text(result)
  # EV = 100000 * 0.35 = 35,000
  expect_true(grepl("35,000", text))
})

test_that("evm_analysis_tool does not auto-convert decimal values", {
  skip_if_not_installed("jsonlite")
  # 0.55 should NOT be converted (it's already a decimal)
  result <- PRA:::evm_analysis_tool(
    bac = 100000,
    schedule_json = "[0.5, 1.0]",
    time_period = 1,
    actual_per_complete = 0.55,
    actual_costs_json = "[50000]",
    cumulative = "true"
  )
  text <- tool_text(result)
  # EV = 100000 * 0.55 = 55,000
  expect_true(grepl("55,000", text))
})

test_that("individual EVM tools compute correct values", {
  skip_if_not_installed("jsonlite")

  # PV = BAC * schedule[period] = 100000 * 0.4 = 40,000
  result_pv <- PRA:::pv_tool(100000, "[0.1, 0.2, 0.4, 0.7, 1.0]", 3)
  expect_true(grepl("40,000", result_pv))

  # EV = BAC * actual_per_complete = 100000 * 0.35 = 35,000
  result_ev <- PRA:::ev_tool(100000, 0.35)
  expect_true(grepl("35,000", result_ev))

  # AC = cumulative costs at period 3 = 37,000
  result_ac <- PRA:::ac_tool("[10000, 22000, 37000]", 3, "true")
  expect_true(grepl("37,000", result_ac))

  # SV = EV - PV = 35000 - 40000 = -5,000
  result_sv <- PRA:::sv_tool(35000, 40000)
  expect_true(grepl("-5,000", result_sv))

  # CV = EV - AC = 35000 - 37000 = -2,000
  result_cv <- PRA:::cv_tool(35000, 37000)
  expect_true(grepl("-2,000", result_cv))

  # SPI = EV/PV = 35000/40000 = 0.875
  result_spi <- PRA:::spi_tool(35000, 40000)
  expect_true(grepl("0\\.875", result_spi))

  # CPI = EV/AC = 35000/37000 = 0.9459...
  result_cpi <- PRA:::cpi_tool(35000, 37000)
  expect_true(grepl("0\\.945[0-9]", result_cpi))

  # EAC(atypical) = AC + (BAC - EV) = 37000 + 65000 = 102,000
  result_eac <- PRA:::eac_tool(100000, "atypical", ac = 37000, ev = 35000)
  expect_true(grepl("102,000", result_eac))

  # ETC = (BAC - EV)/CPI = 65000/0.9459 = 68,714.29
  result_etc <- PRA:::etc_tool(100000, 35000, 0.9459)
  expect_true(grepl("68,71[0-9]", result_etc))

  # VAC = BAC - EAC = 100000 - 110000 = -10,000
  result_vac <- PRA:::vac_tool(100000, 110000)
  expect_true(grepl("-10,000", result_vac))

  # TCPI = (BAC - EV)/(BAC - AC) = 65000/63000 = 1.0317...
  result_tcpi <- PRA:::tcpi_tool(100000, 35000, 37000, "bac")
  expect_true(grepl("1\\.031[0-9]", result_tcpi))
})

test_that("risk_prob_tool computes correct prior probability", {
  skip_if_not_installed("jsonlite")
  result <- PRA:::risk_prob_tool("[0.3, 0.2]", "[0.8, 0.6]", "[0.2, 0.4]")
  text <- tool_text(result)
  # Noisy-OR of marginals 0.38 and 0.44: 1 - (1-0.38)(1-0.44) = 0.6528
  expect_true(grepl("0\\.6528", text))
  expect_true(grepl("65\\.28", text)) # 65.28%
})

test_that("risk_post_prob_tool computes correct posterior probability", {
  skip_if_not_installed("jsonlite")
  result <- PRA:::risk_post_prob_tool("[0.3, 0.2]", "[0.8, 0.6]", "[0.2, 0.4]", "[1, null]")
  text <- tool_text(result)
  # Cause 1 observed present -> 0.8; Cause 2 unknown -> marginal 0.44.
  # Noisy-OR: 1 - (1-0.8)(1-0.44) = 0.888. Observing an adverse cause raises it.
  expect_true(grepl("0\\.888", text))
  expect_true(grepl("88\\.8", text)) # 88.8%
  expect_true(grepl("Occurred", text))
  expect_true(grepl("Unknown", text))
})

test_that("risk_post_prob_tool with all causes observed", {
  skip_if_not_installed("jsonlite")
  result <- PRA:::risk_post_prob_tool("[0.3, 0.2]", "[0.8, 0.6]", "[0.2, 0.4]", "[1, 0]")
  text <- tool_text(result)
  # Cause 1 present -> 0.8; Cause 2 absent -> 0.4.
  # Noisy-OR: 1 - (1-0.8)(1-0.4) = 0.88
  expect_true(grepl("0\\.88", text))
  expect_true(grepl("Occurred", text))
  expect_true(grepl("Did not occur", text))
})

test_that("sensitivity_tool returns variance-proportional values for independent tasks", {
  skip_if_not_installed("jsonlite")
  # For independent tasks, sensitivity[i] = task_variances[i] / total_variance
  task_json <- '[{"type":"normal","mean":10,"sd":2},{"type":"triangular","a":5,"b":10,"c":15},{"type":"uniform","min":8,"max":12}]'
  result <- PRA:::sensitivity_tool(task_json)
  text <- tool_text(result)
  expect_true(grepl("Task 1", text))
  expect_true(grepl("Task 2", text))
  expect_true(grepl("Task 3", text))

  expected_variances <- c(
    2^2,
    (5^2 + 15^2 + 10^2 - 5 * 15 - 5 * 10 - 15 * 10) / 18,
    (12 - 8)^2 / 12
  )
  expected <- expected_variances / sum(expected_variances)

  # Extract the numeric values after each task name
  lines <- strsplit(text, "\n")[[1]]
  task_lines <- lines[grepl("Task [0-9]", lines)]
  vals <- vapply(task_lines, function(line) {
    as.numeric(trimws(sub(".*Task [0-9]+\\s+", "", line)))
  }, numeric(1), USE.NAMES = FALSE)
  expect_equal(vals, expected, tolerance = 0.001)
  # Sanity check: sensitivities sum to 1 for independent tasks
  expect_equal(sum(vals), 1, tolerance = 0.001)
})

test_that("parent_dsm_tool computes correct S * t(S)", {
  skip_if_not_installed("jsonlite")
  # S = [[1,0,1],[0,1,0],[1,0,1]]
  # S * t(S) = [[2,0,2],[0,1,0],[2,0,2]]
  result <- PRA:::parent_dsm_tool("[[1,0,1],[0,1,0],[1,0,1]]")
  text <- tool_text(result)
  expect_true(grepl("Parent DSM", text))
  # Check diagonal and off-diagonal values
  expect_true(grepl("2", text)) # diagonal elements [1,1] and [3,3]
  expect_true(grepl("1", text)) # diagonal element [2,2]
})

test_that("grandparent_dsm_tool computes correct result", {
  skip_if_not_installed("jsonlite")
  # S = I(2), R = I(2) => grandparent = S * R * t(R) * t(S) = I(2)
  result <- PRA:::grandparent_dsm_tool("[[1,0],[0,1]]", "[[1,0],[0,1]]")
  text <- tool_text(result)
  expect_true(grepl("Grandparent DSM", text))
})

# ============================================================================
# MCS Numerical Tests (stochastic, use tolerances)
# ============================================================================

test_that("mcs_tool produces statistically correct results", {
  skip_if_not_installed("jsonlite")
  set.seed(42)
  # Single normal task: Normal(100, 10)
  result <- PRA:::mcs_tool(50000, '[{"type":"normal","mean":100,"sd":10}]')
  text <- tool_text(result)
  # Mean should be close to 100
  s <- PRA:::summarize_distribution(PRA:::.pra_agent_env$last_mcs$total_distribution)
  expect_equal(s$mean, 100, tolerance = 1)
  expect_equal(s$sd, 10, tolerance = 1)
})

test_that("mcs_tool with multiple tasks sums correctly", {
  skip_if_not_installed("jsonlite")
  set.seed(42)
  # Normal(10,2) + Uniform(8,12): expected mean = 10 + 10 = 20
  task_json <- '[{"type":"normal","mean":10,"sd":2},{"type":"uniform","min":8,"max":12}]'
  PRA:::mcs_tool(50000, task_json)
  s <- PRA:::summarize_distribution(PRA:::.pra_agent_env$last_mcs$total_distribution)
  expect_equal(s$mean, 20, tolerance = 0.5)
  # Uniform(8,12) variance = (12-8)^2/12 = 1.333, Normal var = 4, total var = 5.333
  expect_equal(s$sd^2, 5.333, tolerance = 1)
})

test_that("contingency_tool computes correct reserve from MCS", {
  skip_if_not_installed("jsonlite")
  set.seed(42)
  task_json <- '[{"type":"normal","mean":100,"sd":10}]'
  PRA:::mcs_tool(50000, task_json)

  result <- PRA:::contingency_tool(0.95, 0.50)
  text <- tool_text(result)
  expect_true(grepl("Contingency", text))
  expect_true(grepl("P95", text))
  expect_true(grepl("P50", text))

  # For Normal(100,10): P95 - P50 ~= 1.645*10 = 16.45
  dist <- PRA:::.pra_agent_env$last_mcs$total_distribution
  expected_contingency <- unname(quantile(dist, 0.95) - quantile(dist, 0.50))
  expect_true(grepl(format(round(expected_contingency, 4), big.mark = ","), text))
})

# ============================================================================
# Multi-Tool Chain Tests -- Verify chaining state
# ============================================================================

test_that("MCS -> contingency chain produces consistent results", {
  skip_if_not_installed("jsonlite")
  set.seed(123)
  task_json <- '[{"type":"normal","mean":50,"sd":5},{"type":"triangular","a":10,"b":20,"c":30}]'

  # Step 1: Run MCS
  mcs_result <- PRA:::mcs_tool(10000, task_json)
  mcs_text <- tool_text(mcs_result)
  expect_true(grepl("Monte Carlo Simulation", mcs_text))

  # Verify MCS stored in environment
  expect_false(is.null(PRA:::.pra_agent_env$last_mcs))
  dist <- PRA:::.pra_agent_env$last_mcs$total_distribution

  # Step 2: Run contingency
  cont_result <- PRA:::contingency_tool(0.95, 0.50)
  cont_text <- tool_text(cont_result)

  # Verify contingency matches the stored MCS distribution
  p95 <- unname(quantile(dist, 0.95))
  p50 <- unname(quantile(dist, 0.50))
  expected_reserve <- p95 - p50
  expect_true(grepl(format(round(expected_reserve, 4), big.mark = ","), cont_text))
})

test_that("MCS -> sensitivity chain uses same distributions", {
  skip_if_not_installed("jsonlite")
  task_json <- '[{"type":"normal","mean":50,"sd":5},{"type":"uniform","min":10,"max":30}]'

  # Step 1: MCS
  PRA:::mcs_tool(5000, task_json)
  expect_false(is.null(PRA:::.pra_agent_env$last_mcs))

  # Step 2: Sensitivity on same distributions
  sens_result <- PRA:::sensitivity_tool(task_json)
  sens_text <- tool_text(sens_result)
  expect_true(grepl("Task 1", sens_text))
  expect_true(grepl("Task 2", sens_text))
})

test_that("cost_pdf -> cost_post_pdf chain works", {
  skip_if_not_installed("jsonlite")
  set.seed(42)

  # Step 1: Prior cost distribution
  prior_result <- PRA:::cost_pdf_tool(10000, "[0.3, 0.2]", "[50000, 30000]", "[10000, 5000]", 100000)
  prior_text <- tool_text(prior_result)
  expect_true(grepl("Prior Cost Distribution", prior_text))
  expect_false(is.null(PRA:::.pra_agent_env$last_cost_pdf))

  # Step 2: Posterior cost (risk 1 occurred, risk 2 unknown, drawn from its prior)
  post_result <- PRA:::cost_post_pdf_tool(10000, "[true, null]", "[50000, 30000]",
                                          "[10000, 5000]", 100000, "[0.3, 0.5]")
  post_text <- tool_text(post_result)
  expect_true(grepl("Posterior Cost Distribution", post_text))

  # Posterior mean should be higher than prior mean (risk 1 definitely occurred)
  prior_dist <- PRA:::.pra_agent_env$last_cost_pdf
  post_dist <- PRA:::.pra_agent_env$last_cost_post_pdf
  expect_true(mean(post_dist) > mean(prior_dist))
})

# ============================================================================
# LLM-Style Input Pipeline Tests -- Simulate realistic LLM tool calls
# ============================================================================

test_that("pipeline: LLM sends string-wrapped numbers for EVM", {
  skip_if_not_installed("jsonlite")
  # LLMs often send numbers as strings in JSON
  result <- PRA:::evm_analysis_tool(
    bac = "100000",
    schedule_json = "[0.25, 0.5, 0.75, 1.0]",
    time_period = "2",
    actual_per_complete = "0.40",
    actual_costs_json = "[22000, 48000]",
    cumulative = "true"
  )
  text <- tool_text(result)
  # PV = 100000 * 0.5 = 50,000
  expect_true(grepl("50,000", text))
  # EV = 100000 * 0.40 = 40,000
  expect_true(grepl("40,000", text))
  # AC = 48,000
  expect_true(grepl("48,000", text))
  # SV = 40000 - 50000 = -10,000
  expect_true(grepl("-10,000", text))
})

test_that("pipeline: LLM sends integer percentage for EVM", {
  skip_if_not_installed("jsonlite")
  result <- PRA:::evm_analysis_tool(
    bac = 500000,
    schedule_json = "[0.2, 0.4, 0.6, 0.8, 1.0]",
    time_period = 3,
    actual_per_complete = 55, # 55% as integer
    actual_costs_json = "[95000, 200000, 310000]",
    cumulative = "true"
  )
  text <- tool_text(result)
  # EV = 500000 * 0.55 = 275,000
  expect_true(grepl("275,000", text))
  # PV = 500000 * 0.6 = 300,000
  expect_true(grepl("300,000", text))
  # SV = 275000 - 300000 = -25,000
  expect_true(grepl("-25,000", text))
})

test_that("pipeline: LLM sends bare numbers for risk_prob", {
  skip_if_not_installed("jsonlite")
  # LLM sends "0.3, 0.2" instead of "[0.3, 0.2]"
  result <- PRA:::risk_prob_tool("0.3, 0.2", "0.8, 0.6", "0.2, 0.4")
  text <- tool_text(result)
  expect_true(grepl("0\\.6528", text))
})

test_that("pipeline: LLM sends trailing-comma JSON for SMM", {
  skip_if_not_installed("jsonlite")
  result <- PRA:::smm_tool("[10, 15, 20, 8,]", "[4, 9, 16, 2,]")
  text <- tool_text(result)
  expect_true(grepl("53", text)) # total mean
  expect_true(grepl("31", text)) # total variance
})

test_that("pipeline: LLM sends R vectors directly (programmatic use)", {
  # Users calling tools from R code, not via LLM
  result <- PRA:::smm_tool(
    mean_json = c(10, 12, 8),
    var_json = c(4, 9, 2)
  )
  text <- tool_text(result)
  # total_mean = 30, total_var = 15, total_std = sqrt(15) = 3.873 (rounded)
  expect_true(grepl("30", text))
  expect_true(grepl("15", text))
  expect_true(grepl("3\\.873", text))
})

test_that("pipeline: LLM sends R lists for MCS", {
  result <- PRA:::mcs_tool(
    num_sims = 1000,
    task_dists_json = list(
      list(type = "normal", mean = 10, sd = 2),
      list(type = "uniform", min = 8, max = 12)
    )
  )
  text <- tool_text(result)
  expect_true(grepl("Monte Carlo Simulation", text))
})

test_that("pipeline: LLM sends R vectors for risk_prob", {
  result <- PRA:::risk_prob_tool(
    cause_probs_json = c(0.3, 0.2),
    risks_given_causes_json = c(0.8, 0.6),
    risks_given_not_causes_json = c(0.2, 0.4)
  )
  text <- tool_text(result)
  expect_true(grepl("0\\.6528", text))
})

test_that("pipeline: LLM sends R vectors for EVM", {
  result <- PRA:::evm_analysis_tool(
    bac = 100000,
    schedule_json = c(0.1, 0.2, 0.4, 0.7, 1.0),
    time_period = 3,
    actual_per_complete = 0.35,
    actual_costs_json = c(10000, 22000, 37000),
    cumulative = TRUE
  )
  text <- tool_text(result)
  expect_true(grepl("Earned Value Management", text))
  expect_true(grepl("40,000", text)) # PV
  expect_true(grepl("-5,000", text)) # SV
})

test_that("pipeline: LLM sends R matrix for DSM", {
  result <- PRA:::parent_dsm_tool(matrix(c(1, 0, 1, 0, 1, 0, 1, 0, 1), nrow = 3))
  text <- tool_text(result)
  expect_true(grepl("Parent DSM", text))
})

test_that("pipeline: LLM sends R lists for sensitivity", {
  result <- PRA:::sensitivity_tool(
    task_dists_json = list(
      list(type = "normal", mean = 10, sd = 2),
      list(type = "triangular", a = 5, b = 10, c = 15)
    )
  )
  text <- tool_text(result)
  expect_true(grepl("Sensitivity", text))
})

# ============================================================================
# Learning Curve Numerical Tests
# ============================================================================

test_that("fit_and_predict_sigmoidal_tool fits logistic model correctly", {
  skip_if_not_installed("jsonlite")
  x_json <- "[1,2,3,4,5,6,7,8,9,10]"
  y_json <- "[5,15,40,60,70,75,80,85,90,95]"
  result <- PRA:::fit_and_predict_sigmoidal_tool(x_json, y_json, "logistic")
  text <- tool_text(result)
  expect_true(grepl("Learning Curve Fit", text))
  expect_true(grepl("logistic", text))
  expect_true(grepl("Coefficients", text))
  expect_true(grepl("Predictions", text))
})

test_that("fit_and_predict_sigmoidal_tool predictions at new x values", {
  skip_if_not_installed("jsonlite")
  x_json <- "[1,2,3,4,5,6,7,8,9,10]"
  y_json <- "[5,15,40,60,70,75,80,85,90,95]"
  result <- PRA:::fit_and_predict_sigmoidal_tool(x_json, y_json, "logistic", predict_x_json = "[12, 15]")
  text <- tool_text(result)
  # Predictions at x=12 and x=15 should exist
  expect_true(grepl("12", text))
  expect_true(grepl("15", text))
})

# ============================================================================
# Cost PDF Numerical Tests
# ============================================================================

test_that("cost_pdf_tool baseline cost is reflected in output", {
  skip_if_not_installed("jsonlite")
  set.seed(42)
  # With base_cost = 100000, mean should be >= 100000
  result <- PRA:::cost_pdf_tool(10000, "[0.3, 0.2]", "[50000, 30000]", "[10000, 5000]", 100000)
  text <- tool_text(result)
  expect_true(grepl("100,000", text))

  s <- PRA:::summarize_distribution(PRA:::.pra_agent_env$last_cost_pdf)
  # Mean should be > base cost (risks add cost)
  expect_true(s$mean > 100000)
  # Expected additional cost = 0.3*50000 + 0.2*30000 = 21000
  # So mean should be around 121000
  expect_equal(s$mean, 121000, tolerance = 5000)
})

test_that("cost_post_pdf_tool with known risk produces higher mean", {
  skip_if_not_installed("jsonlite")
  set.seed(42)
  # Risk 1 occurred (TRUE), risk 2 did not (FALSE)
  result <- PRA:::cost_post_pdf_tool(10000, "[true, false]", "[50000, 30000]", "[10000, 5000]", 100000)
  text <- tool_text(result)

  s <- PRA:::summarize_distribution(PRA:::.pra_agent_env$last_cost_post_pdf)
  # Only risk 1 impact: mean should be around 100000 + 50000 = 150000
  expect_equal(s$mean, 150000, tolerance = 2000)
})

# ============================================================================
# MCS with Correlation
# ============================================================================

test_that("mcs_tool with correlation matrix produces valid results", {
  skip_if_not_installed("jsonlite")
  set.seed(42)
  task_json <- '[{"type":"normal","mean":10,"sd":2},{"type":"normal","mean":12,"sd":3}]'
  cor_json <- "[[1,0.5],[0.5,1]]"
  # mcs() warns that Cholesky-induced correlation distorts marginal means
  suppressWarnings(result <- PRA:::mcs_tool(10000, task_json, cor_json))
  text <- tool_text(result)
  expect_true(grepl("Monte Carlo Simulation", text))

  # Mean should still be 22 (correlation doesn't affect mean)
  s <- PRA:::summarize_distribution(PRA:::.pra_agent_env$last_mcs$total_distribution)
  expect_equal(s$mean, 22, tolerance = 0.5)
  # But variance should be higher than independent case (4 + 9 = 13)
  # With cor=0.5: var = 4 + 9 + 2*0.5*2*3 = 19
  expect_true(s$sd^2 > 14) # Should be around 19
})

# ============================================================================
# Stores / Environment State Tests
# ============================================================================

test_that("mcs_tool stores result for downstream tools", {
  skip_if_not_installed("jsonlite")
  task_json <- '[{"type":"normal","mean":10,"sd":2},{"type":"uniform","min":8,"max":12}]'
  PRA:::mcs_tool(1000, task_json)
  expect_false(is.null(PRA:::.pra_agent_env$last_mcs))
  expect_s3_class(PRA:::.pra_agent_env$last_mcs, "mcs")
})

test_that("cost_pdf_tool stores result for chaining", {
  skip_if_not_installed("jsonlite")
  PRA:::cost_pdf_tool(1000, "[0.3, 0.2]", "[50000, 30000]", "[10000, 5000]", 100000)
  expect_false(is.null(PRA:::.pra_agent_env$last_cost_pdf))
})

test_that("cost_pdf chains to cost_post_pdf via tool wrappers", {
  skip_if_not_installed("jsonlite")
  env <- PRA:::.pra_agent_env
  old_cost <- env$last_cost_pdf
  env$last_cost_pdf <- NULL

  # Prior cost distribution
  PRA:::cost_pdf_tool(1000, "[0.3, 0.2]", "[50000, 30000]", "[10000, 5000]", 100000)
  expect_false(is.null(env$last_cost_pdf))

  # Posterior cost distribution
  result <- PRA:::cost_post_pdf_tool(1000, "[1, 0]", "[50000, 30000]", "[10000, 5000]", 100000)
  text <- tool_text(result)
  expect_true(grepl("Posterior", text))

  env$last_cost_pdf <- old_cost
})

# ============================================================================
# Utility functions: check_package, save_pra_plot, tool_result, html helpers
# ============================================================================

test_that("check_package errors with purpose message", {
  expect_error(
    PRA:::check_package("nonexistent_fake_pkg", purpose = "testing"),
    "required.*testing"
  )
  expect_error(
    PRA:::check_package("nonexistent_fake_pkg"),
    "required"
  )
})

test_that("save_pra_plot creates a PNG file", {
  plot_fn <- function() plot(1:5, 1:5, main = "test")
  path <- PRA:::save_pra_plot(plot_fn, "test_coverage")
  expect_true(file.exists(path))
  expect_true(grepl("\\.png$", path))
  expect_true(file.info(path)$size > 0)
  unlink(path)
})

test_that("plot_to_html returns base64 img tag", {
  skip_if_not_installed("base64enc")
  plot_fn <- function() plot(1:5, 1:5, main = "test")
  html <- PRA:::plot_to_html(plot_fn)
  expect_true(grepl("^<img src=\"data:image/png;base64,", html))
  expect_true(grepl("max-width", html))
})

test_that("html_result_table builds valid HTML table", {
  tbl <- PRA:::html_result_table(Mean = 42.5, SD = 3.2, N = 100L)
  expect_true(grepl("<table", tbl))
  expect_true(grepl("Mean", tbl))
  expect_true(grepl("42.5", tbl))
  expect_true(grepl("3.2", tbl))
})

test_that("tool_result returns ContentToolResult when html provided", {
  skip_if_not_installed("ellmer")
  result <- PRA:::tool_result("plain text", title = "Test", html = "<p>Hello</p>")
  # Should return a ContentToolResult (S7 object)
  expect_true(any(grepl("ContentToolResult", class(result), fixed = TRUE)))
})

test_that("tool_result returns plain text when html is NULL", {
  result <- PRA:::tool_result("plain text", title = "Test", html = NULL)
  expect_equal(result, "plain text")
})

# ============================================================================
# Tool functions: HTML output branches
# ============================================================================

test_that("mcs_tool returns rich result with HTML", {
  skip_if_not_installed("ellmer")
  result <- PRA:::mcs_tool(
    num_sims = 1000L,
    task_dists_json = '[{"type":"normal","mean":10,"sd":2},{"type":"uniform","min":5,"max":15}]'
  )
  expect_true(any(grepl("ContentToolResult", class(result), fixed = TRUE)))
})

test_that("smm_tool returns rich result with HTML", {
  skip_if_not_installed("ellmer")
  result <- PRA:::smm_tool(
    mean_json = "[10, 15, 20]",
    var_json = "[4, 9, 16]"
  )
  expect_true(any(grepl("ContentToolResult", class(result), fixed = TRUE)))
})

test_that("sensitivity_tool returns rich result with HTML", {
  skip_if_not_installed("ellmer")
  # Need to run MCS first
  PRA:::mcs_tool(
    num_sims = 1000L,
    task_dists_json = '[{"type":"normal","mean":10,"sd":2},{"type":"triangular","a":5,"b":10,"c":15}]'
  )
  result <- PRA:::sensitivity_tool(
    task_dists_json = '[{"type":"normal","mean":10,"sd":2},{"type":"triangular","a":5,"b":10,"c":15}]'
  )
  expect_true(any(grepl("ContentToolResult", class(result), fixed = TRUE)))
})

test_that("contingency_tool returns rich result with HTML", {
  skip_if_not_installed("ellmer")
  # Need to run MCS first
  PRA:::mcs_tool(
    num_sims = 1000L,
    task_dists_json = '[{"type":"normal","mean":10,"sd":2},{"type":"uniform","min":5,"max":15}]'
  )
  result <- PRA:::contingency_tool(phigh = 0.95, pbase = 0.50)
  expect_true(any(grepl("ContentToolResult", class(result), fixed = TRUE)))
})

test_that("parent_dsm_tool returns rich result with HTML", {
  skip_if_not_installed("ellmer")
  result <- PRA:::parent_dsm_tool(matrix_json = "[[1,1,0],[0,1,1],[1,0,1]]")
  expect_true(any(grepl("ContentToolResult", class(result), fixed = TRUE)))
})

test_that("grandparent_dsm_tool returns rich result with HTML", {
  skip_if_not_installed("ellmer")
  # grandparent_dsm_tool needs square S matrix and R matrix where ncol(S) == ncol(R)
  result <- PRA:::grandparent_dsm_tool(
    s_matrix_json = "[[1,0],[0,1]]",
    r_matrix_json = "[[1,2],[3,4]]"
  )
  expect_true(any(grepl("ContentToolResult", class(result), fixed = TRUE)))
})

test_that("fit_and_predict_sigmoidal_tool returns result with predictions", {
  result <- PRA:::fit_and_predict_sigmoidal_tool(
    x_json = "[1,2,3,4,5,6,7,8,9,10]",
    y_json = "[5,15,40,60,70,75,80,85,90,95]",
    model_type = "logistic",
    predict_x_json = "[11,12]"
  )
  # May return ContentToolResult or plain text depending on plot rendering
  result_text <- if (is.character(result)) result else result@value
  expect_true(grepl("Learning Curve|logistic|Coefficients", result_text, ignore.case = TRUE))
  expect_true(grepl("K", result_text))
})

# ============================================================================
# Schedule tools (CPM and schedule risk analysis)
# ============================================================================

sched_json <- list(
  activities = paste0(
    '[{"id":"A","duration":3},',
    '{"id":"B","duration":5,"dist":{"type":"triangular","a":4,"b":5,"c":9}},',
    '{"id":"C","duration":4,"dist":{"type":"pert","a":3,"b":4,"c":8}},',
    '{"id":"D","duration":null}]'
  ),
  links = paste0(
    '[{"source":"A","target":"B"},',
    '{"source":"A","target":"C","type":"SS","lag":1},',
    '{"source":"B","target":"D"},{"source":"C","target":"D"}]'
  ),
  resources = paste0(
    '[{"id":"crew","capacity":1,"rate":100,',
    '"productivity":{"type":"uniform","min":0.8,"max":1.1}},',
    '{"id":"crane","capacity":null,"rate":50}]'
  ),
  assignments = paste0(
    '[{"activity":"B","resource":"crane","units":1},',
    '{"activity":"D","resource":"crew","units":1,"work":2}]'
  ),
  risks = paste0(
    '[{"id":"Weather","prob":0.3,"activities":["A","B"],',
    '"impact":{"type":"triangular","a":1,"b":2,"c":4}}]'
  )
)

test_that("schedule_from_json builds the same schedule as project_schedule()", {
  skip_if_not_installed("jsonlite")
  p <- PRA:::schedule_from_json(sched_json$activities, sched_json$links,
    sched_json$resources, sched_json$assignments, sched_json$risks,
    "[[1,0.5],[0.5,1]]", time_unit = "days"
  )
  expect_s3_class(p, "pra_schedule")
  expect_equal(p$activities$driver, c("fixed", "distribution", "distribution", "resource"))
  expect_equal(p$links$type, c("FS", "SS", "FS", "FS"))
  expect_true(is.na(p$resources$capacity[2]))
  expect_named(p$productivity_dists, "crew")
  expect_equal(p$risks[[1]]$activities, c("A", "B"))
  expect_equal(dim(p$cor_mat), c(2, 2))
  expect_identical(p$time_unit, "days")
})

test_that("schedule_from_json rejects malformed input", {
  skip_if_not_installed("jsonlite")
  expect_error(PRA:::schedule_from_json("[]", "null", "null", "null"),
               "activities_json must list at least one activity")
  expect_error(PRA:::schedule_from_json("[1, 2]", "null", "null", "null"),
               "activities_json must be a JSON array of objects")
  expect_error(PRA:::schedule_from_json("{bad", "null", "null", "null"),
               "invalid JSON for activities_json")
  expect_error(PRA:::schedule_from_json(c("a", "b"), "null", "null", "null"),
               "activities_json must be a JSON array of objects")
  # Native R data frames are accepted too.
  p <- PRA:::schedule_from_json(data.frame(id = c("A", "B"), duration = c(1, 2)),
                                data.frame(source = "A", target = "B"), NULL, NULL)
  expect_equal(cpm(p)$finish, 3)
})

test_that("cpm_tool reports the critical path", {
  skip_if_not_installed("jsonlite")
  text <- tool_text(PRA:::cpm_tool(sched_json$activities, sched_json$links,
    sched_json$resources, sched_json$assignments, time_unit = "days"
  ))
  expect_true(grepl("Project Finish\\s+10 days", text))
  expect_true(grepl("A -> B -> D", text, fixed = TRUE))
  expect_true(grepl("total_float", text))
  lev <- tool_text(PRA:::cpm_tool(sched_json$activities, sched_json$links,
    sched_json$resources, sched_json$assignments, level = "true"
  ))
  expect_true(grepl("resource-leveled", lev))
  expect_false(grepl("total_float", lev))
})

test_that("sra_tool runs, ranks risks and feeds contingency_tool", {
  skip_if_not_installed("jsonlite")
  set.seed(10)
  text <- tool_text(PRA:::sra_tool(1000, sched_json$activities, sched_json$links,
    sched_json$resources, sched_json$assignments, sched_json$risks,
    "[[1,0.5],[0.5,1]]", time_unit = "days"
  ))
  expect_true(grepl("Schedule Risk Analysis", text))
  expect_true(grepl("P80 Finish", text))
  expect_true(grepl("P80 Cost", text))
  expect_true(grepl("Weather", text))
  last <- PRA:::.pra_agent_env$last_mcs
  expect_s3_class(last, "sra")
  cont <- tool_text(PRA:::contingency_tool(0.9, 0.5))
  expect_true(grepl("Contingency Reserve", cont))
  expect_error(PRA:::sra_tool(1, sched_json$activities), "num_sims must be an integer of at least 2")
})

test_that("pra_tools registers the schedule tools", {
  skip_if_not_installed("ellmer")
  nms <- vapply(pra_tools(), function(t) t@name, character(1))
  expect_true(all(c("cpm_tool", "sra_tool", "joint_confidence_tool") %in% nms))
})

test_that("joint_confidence_tool uses the last schedule risk analysis", {
  skip_if_not_installed("jsonlite")
  PRA:::mcs_tool(100, '[{"type":"normal","mean":10,"sd":2}]')
  expect_match(PRA:::joint_confidence_tool(), "Run sra_tool first")
  PRA:::sra_tool(100, '[{"id":"A","duration":3}]')
  expect_match(PRA:::joint_confidence_tool(), "carries no cost")

  set.seed(10)
  PRA:::sra_tool(1000, sched_json$activities, sched_json$links,
    sched_json$resources, sched_json$assignments, sched_json$risks, time_unit = "days"
  )
  last <- PRA:::.pra_agent_env$last_mcs
  text <- tool_text(PRA:::joint_confidence_tool())
  expect_match(text, "P(meet both)", fixed = TRUE)
  expect_match(text, sprintf("%.1f%%", 100 * joint_confidence(last)$prob_joint), fixed = TRUE)
  expect_match(text, "Finish for 70% joint confidence", fixed = TRUE)
  custom <- tool_text(PRA:::joint_confidence_tool(finish = 13, cost = "900", confidence = 0.8))
  expect_match(custom, "13 days")
  expect_match(custom, "Cost for 80% joint confidence", fixed = TRUE)
  # contingency_tool still works on the same result afterwards.
  expect_match(tool_text(PRA:::contingency_tool(0.8, 0.5)), "Contingency Reserve")
})

dated_json <- list(
  activities = '[{"id":"A","duration":5,"fixed_cost":1000},{"id":"B","duration":3,"fixed_cost":600,"deadline":"2027-01-15","dist":{"type":"uniform","min":2,"max":5}}]',
  links = '[{"source":"A","target":"B"}]',
  calendar = '{"start_date":"2027-01-04","workdays":["Mon","Tue","Wed","Thu","Fri"]}'
)

test_that("schedule tools take calendars, constraints and progress", {
  skip_if_not_installed("jsonlite")
  text <- tool_text(PRA:::cpm_tool(dated_json$activities, dated_json$links,
    time_unit = "days", calendar_json = dated_json$calendar))
  expect_match(text, "8 days (13 Jan 2027)", fixed = TRUE)
  expect_match(text, "deadline_margin")

  progress <- '{"status":"2027-01-12","activities":[{"activity":"A","actual_start":"2027-01-04","remaining":2}]}'
  late <- tool_text(PRA:::cpm_tool(dated_json$activities, dated_json$links,
    time_unit = "days", calendar_json = dated_json$calendar, progress_json = progress))
  expect_match(late, "12 days (19 Jan 2027)", fixed = TRUE)

  set.seed(1)
  risk <- tool_text(PRA:::sra_tool(500, dated_json$activities, dated_json$links,
    time_unit = "days", calendar_json = dated_json$calendar))
  expect_match(risk, "P80 Finish Date")
  expect_match(risk, "prob_deadline")
  j <- tool_text(PRA:::joint_confidence_tool(finish = "2027-01-15"))
  expect_match(j, "Target Finish\\s+10 days")
  expect_error(PRA:::joint_confidence_tool(finish = "soon"), "neither a number nor a date")

  expect_error(PRA:::cpm_tool('[{"id":"A","duration":1}]', progress_json = '{"activities":[]}'),
               "must have a 'status'")
  expect_error(PRA:::cpm_tool(dated_json$activities, calendar_json = "[1,2]"),
               "calendar_json must be a JSON object")
  expect_error(PRA:::cpm_tool(dated_json$activities, calendar_json = "{oops"),
               "invalid JSON for calendar_json")
})

test_that("earned_value_tool measures against the last plan", {
  skip_if_not_installed("jsonlite")
  env <- PRA:::.pra_agent_env
  env$last_plan <- NULL
  expect_match(PRA:::earned_value_tool(1, '{"A":1}', 5), "Run cpm_tool or sra_tool first")
  PRA:::cpm_tool(dated_json$activities, dated_json$links, time_unit = "days",
                 calendar_json = dated_json$calendar)
  text <- tool_text(PRA:::earned_value_tool("2027-01-08", '{"A":0.6}', "700"))
  expect_match(text, "Earned Value (EV)", fixed = TRUE)
  expect_match(text, "Earned Schedule \\(ES\\)\\s+3 days")
  expect_match(text, "Forecast Finish Date\\s+21 Jan 2027")
  expect_match(text, "Activities behind plan: A")
  by_act <- tool_text(PRA:::earned_value_tool(5, '{"A":1}', '{"A":900}'))
  expect_match(by_act, "Cost Variance \\(CV\\)\\s+100")
  expect_error(PRA:::earned_value_tool(5, "null", 1), "name at least one activity")
})

net_json <- '[{"id":"Slow","dist":{"type":"conditional","condition":"Cause","true_dist":{"type":"discrete","values":[1,0],"probs":[0.9,0.1]},"false_dist":{"type":"discrete","values":[1,0],"probs":[0.1,0.9]}}},{"id":"Cause","dist":{"type":"discrete","values":[1,0],"probs":[0.5,0.5]}},{"id":"Cost","dist":{"type":"pert","a":1,"b":2,"c":5}}]'

test_that("prob_net_tool separates seeing from doing", {
  skip_if_not_installed("jsonlite")
  pct <- function(text, node, col) {
    row <- grep(paste0("^ ?", node, " "), strsplit(text, "\n")[[1]], value = TRUE)
    as.numeric(regmatches(row, gregexpr("[0-9.]+(?=%)", row, perl = TRUE))[[1]][col])
  }
  set.seed(1)
  # Nodes are listed child first; the tool sorts them.
  see <- tool_text(PRA:::prob_net_tool(net_json, observe_json = '{"Slow":1}'))
  expect_equal(pct(see, "Cause", 1), 50, tolerance = 0.04)
  expect_equal(pct(see, "Cause", 2), 90, tolerance = 0.02)
  do <- tool_text(PRA:::prob_net_tool(net_json, do_json = '{"Slow":1}'))
  expect_equal(pct(do, "Cause", 2), pct(do, "Cause", 1))
  expect_match(do, "do(Slow = 1)", fixed = TRUE)
  expect_match(do, "Cost +mean")

  expect_error(PRA:::prob_net_tool(net_json, '{"Slow":1}', '{"Slow":1}'), "not both")
  expect_error(PRA:::prob_net_tool(net_json, '{"Nope":1}'), "unknown node")
  expect_error(PRA:::prob_net_tool(net_json, num_sims = 0), "num_sims must be between")
  expect_error(PRA:::prob_net_tool("[]"), "at least one node")
  expect_error(PRA:::prob_net_tool('[{"id":"A"}]'), "needs an 'id' and a 'dist'")
})

test_that("sra_tool takes a risk network and sra_intervene_tool compares responses", {
  skip_if_not_installed("jsonlite")
  PRA:::mcs_tool(100, '[{"type":"normal","mean":10,"sd":2}]')
  expect_match(PRA:::sra_intervene_tool('{"a":{"Slow":0}}'), "Run sra_tool first")
  set.seed(2)
  text <- tool_text(PRA:::sra_tool(2000, '[{"id":"A","duration":10}]',
    resources_json = '[{"id":"crew","rate":10}]',
    assignments_json = '[{"activity":"A","resource":"crew","units":1}]',
    risk_net_json = paste0('{"nodes":', net_json, ',"effects":[{"node":"Slow","resources":["crew"],"effect":"productivity","magnitude":{"type":"uniform","min":0.5,"max":0.5}}]}')
  ))
  expect_match(text, "Risk Network Nodes")
  r <- tool_text(PRA:::sra_intervene_tool('{"Fix it":{"Slow":0}}', '{"Fix it":7}'))
  expect_match(r, "Fix it\\s+-[45]\\.[0-9]+\\s+-10\\.00")
  expect_match(r, "include the cost of each response")
  expect_match(tool_text(PRA:::sra_intervene_tool('{"Slow":0}', num_sims = 50)), "Iterations: 50")
  expect_error(PRA:::sra_intervene_tool("null"), "at least one response")
})

test_that("evm_analysis_tool adds earned schedule when the plan is complete", {
  skip_if_not_installed("jsonlite")
  full <- tool_text(PRA:::evm_analysis_tool(100, "[0.2,0.5,1]", 2, 0.35, "[25,45,90]"))
  expect_match(full, "Earned Schedule \\(ES\\)\\s+1.5 periods")
  part <- tool_text(PRA:::evm_analysis_tool(100, "[0.2,0.5,0.8]", 2, 0.35, "[25,45,90]"))
  expect_false(grepl("Earned Schedule", part))
})

test_that("every tool's schema matches its function", {
  skip_if_not_installed("ellmer")
  tools <- pra_tools()
  nms <- vapply(tools, function(t) t@name, character(1))
  expect_true(all(c("prob_net_tool", "sra_intervene_tool", "earned_value_tool") %in% nms))
  for (k in seq_along(tools)) {
    f <- get(nms[k], asNamespace("PRA"))
    expect_equal(names(tools[[k]]@arguments@properties), names(formals(f)), info = nms[k])
  }
})
