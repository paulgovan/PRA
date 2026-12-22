---
name: pra-overview
description: >
  Route a project risk analysis request to the right PRA tool. Use this as the
  entry point whenever a user asks about project cost/schedule uncertainty,
  earned value, risk probabilities, learning curves, schedule networks and
  critical paths, or task dependencies and
  you are unsure which PRA capability applies. Points to the method-specific
  skills and the underlying MCP tools served by pra_mcp_server().
---

# What PRA offers

The PRA R package exposes its analytical methods as tools over the Model
Context Protocol via `pra_mcp_server()`. Once the server is registered, an
agent can call these tools directly. Each analytical area also has a dedicated
skill with fuller guidance.

# Choosing the right tool

| The user has... | Use MCP tool | Skill |
|---|---|---|
| Task distributions (normal, lognormal, triangular, PERT, uniform), wants total cost/duration | `mcs_tool` | `pra-monte-carlo` |
| Activities with precedence links, wants the critical path / float | `cpm_tool` | `pra-schedule-risk` |
| A schedule network with uncertainty, resources or a risk register, wants finish-date probabilities and criticality | `sra_tool` | `pra-schedule-risk` |
| Schedule risk results with costs, wants the chance of being on time and on budget | `joint_confidence_tool` | `pra-schedule-risk` |
| A schedule with risks, wants to know which mitigation is worth doing | `sra_intervene_tool` | `pra-schedule-risk` |
| An activity schedule + percent complete + actual cost | `earned_value_tool` | `pra-earned-value` |
| Risks that share causes, wants to update on evidence or test an action | `prob_net_tool` | `pra-bayesian-risk` |
| Only task means + variances, wants a fast estimate | `smm_tool` | `pra-monte-carlo` |
| Monte Carlo results, wants a reserve buffer | `contingency_tool` | `pra-sensitivity-contingency` |
| Task distributions, wants the biggest risk drivers | `sensitivity_tool` | `pra-sensitivity-contingency` |
| BAC + schedule + actual costs, wants performance/forecasts | `evm_analysis_tool` | `pra-earned-value` |
| Root-cause probabilities, wants risk probability | `risk_prob_tool` / `risk_post_prob_tool` | `pra-bayesian-risk` |
| Risk cost impacts, wants a cost distribution | `cost_pdf_tool` / `cost_post_pdf_tool` | `pra-bayesian-risk` |
| Historical time/completion data, wants a forecast curve | `fit_and_predict_sigmoidal_tool` | `pra-learning-curves` |
| A resource–task (and optional risk–resource) matrix | `parent_dsm_tool` / `grandparent_dsm_tool` | `pra-dsm` |

# Common multi-step workflows

1. **Schedule/cost risk**: `mcs_tool` → `contingency_tool` + `sensitivity_tool`
   (or, for a schedule with precedence logic, `cpm_tool` → `sra_tool` →
   `contingency_tool` + `joint_confidence_tool` + `sra_intervene_tool`)
2. **EVM analysis**: `evm_analysis_tool` (computes PV, EV, AC, SV, CV, SPI, CPI,
   EAC, ETC, VAC, TCPI in one call)
3. **Bayesian prior → posterior**: `risk_prob_tool` → `cost_pdf_tool` →
   [observe causes] → `risk_post_prob_tool` → `cost_post_pdf_tool`
4. **Learning curve**: `fit_and_predict_sigmoidal_tool`

# Conventions

- All array/matrix arguments are passed as JSON strings (e.g.
  `task_dists_json`, `cor_mat_json`). Pass `"null"` (or omit) an optional
  correlation matrix to treat tasks as independent.
- Never fabricate numerical results — call the tool.
- Observing is not intervening. "We learned that X happened" is `observe_json` in
  `prob_net_tool`; "we will prevent X" is `do_json`, or `sra_intervene_tool` for a
  schedule.
