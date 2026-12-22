---
name: pra-schedule-risk
description: >
  Run critical path (CPM) and Monte Carlo schedule risk analysis on a project
  network with the PRA package. Use when a user has activities with
  precedence logic (finish-to-start, start-to-start, finish-to-finish,
  start-to-finish, lags), parallel paths, resources with limited capacity or
  cost rates, uncertain durations or productivity, or a risk register, and
  wants the finish-date range, the probability of meeting a date or of
  meeting a date and a budget together (joint confidence level, JCL), the
  critical path, criticality indices, a cost S-curve, the best risk response, or
  a new forecast for a project already under way.
---

# When to use

- The schedule has **logic between activities** (not just a list of tasks to
  add up). Use `sra_tool` instead of `mcs_tool`: summing durations ignores
  parallel paths and understates the finish (merge bias).
- The user asks "what's the critical path?", "how likely are we to finish by
  X?", "which activities drive the finish?", or "what does the crane
  shortage do to the schedule?".
- Resources are shared and limited (set `level` to `"true"`), or carry cost
  (give them a `rate`).
- A risk register lists discrete events with a probability and an impact on
  specific activities.

# MCP tools

- `cpm_tool(activities_json, links_json, resources_json, assignments_json,
  level, time_unit, calendar_json, progress_json)`: the deterministic plan. Call it first to show the
  baseline finish and critical path.
- `sra_tool(num_sims, activities_json, links_json, resources_json,
  assignments_json, risks_json, cor_mat_json, level, time_unit, calendar_json,
  progress_json, risk_net_json)`: the Monte Carlo analysis. Use `num_sims = 10000` (about 2000 when leveling a
  large network).
- `contingency_tool(phigh, pbase)` after `sra_tool` gives the schedule
  reserve, for example P80 minus P50.
- `joint_confidence_tool(finish, cost, confidence)` after `sra_tool` gives the
  probability of meeting a finish date and a budget together, and the finish
  and cost needed for a joint confidence level (default 0.70). The schedule
  must carry cost. Omit `finish` and `cost` to test the deterministic plan.
- `sra_intervene_tool(responses_json, response_costs_json, num_sims)` after
  `sra_tool` compares risk responses. Use it for "what is mitigating X worth?".
- `earned_value_tool(at, percent_complete_json, actual_cost_json)` after either
  schedule tool measures progress and cost against that plan.

## Argument formats

Activities, with an optional duration distribution `dist`:

```json
[{"id":"A","name":"Design","duration":10,
  "dist":{"type":"triangular","a":8,"b":10,"c":15}},
 {"id":"B","duration":5},
 {"id":"C","duration":null,"fixed_cost":20000}]
```

Distribution types: `normal` {mean, sd}, `triangular` {a = min, b = most
likely, c = max}, `uniform` {min, max}, `pert` {a, b, c}, `lognormal` {meanlog, sdlog}. Without a
`dist` an activity's duration is fixed. An activity may also have
`start_no_earlier` and `deadline`, as numbers or, with a calendar, dates.

Links (`type` defaults to FS and `lag` to 0; negative lags are leads):

```json
[{"source":"A","target":"B"},
 {"source":"A","target":"C","type":"SS","lag":3},
 {"source":"B","target":"C","type":"FF","lag":1}]
```

Resources (`capacity: null` means unlimited; `rate` is cost per unit per time
unit; `productivity` is an optional multiplier distribution with a positive
minimum, triangular, uniform or pert):

```json
[{"id":"crew","capacity":2,"rate":1500,
  "productivity":{"type":"pert","a":0.8,"b":1,"c":1.1}}]
```

Assignments. Adding `work` makes the activity's duration
`work / (units * productivity)`, so its duration then comes from the resource
and the activity must not also have a `dist`:

```json
[{"activity":"C","resource":"crew","units":2,"work":24}]
```

Risks (one draw per iteration; the impact is added to every listed activity):

```json
[{"id":"Permit delay","prob":0.3,"activities":["A"],
  "impact":{"type":"triangular","a":2,"b":4,"c":8},
  "cost_impact":{"type":"uniform","min":10000,"max":30000}}]
```

`cor_mat_json` correlates the activities that have a `dist`, in the order
they appear in `activities_json`.

Calendar (needs `time_unit` of days or weeks). With `workdays` or `holidays`,
durations are working time, so convert the user's calendar-day durations first:

```json
{"start_date":"2027-01-04","workdays":["Mon","Tue","Wed","Thu","Fri"],
 "holidays":["2027-01-18"]}
```

Progress. List only activities that have started. Give `actual_finish` for
completed ones and `remaining` duration for those in progress:

```json
{"status":"2027-02-26","activities":[
 {"activity":"A","actual_start":"2027-01-04","actual_finish":"2027-02-05"},
 {"activity":"B","actual_start":"2027-02-08","remaining":12}]}
```

Risk network, for risks that share causes and slow or raise the cost of
resources (`nodes` as in `prob_net_tool`):

```json
{"nodes":[
  {"id":"Boom","dist":{"type":"discrete","values":[1,0],"probs":[0.4,0.6]}},
  {"id":"Labor","dist":{"type":"conditional","condition":"Boom",
    "true_dist":{"type":"discrete","values":[1,0],"probs":[0.8,0.2]},
    "false_dist":{"type":"discrete","values":[1,0],"probs":[0.15,0.85]}}}],
 "effects":[{"node":"Labor","resources":["crew"],"effect":"productivity",
   "magnitude":{"type":"pert","a":0.7,"b":0.85,"c":0.95}}]}
```

Responses for `sra_intervene_tool`, where 0 means prevented:

```json
{"Expedite permit":{"Permit delay":0},"Secure labor":{"Labor":0}}
```

# Interpreting results

- **Deterministic finish and P(meet deterministic)**: how optimistic the plan
  is. A plan at P10 to P30 is common, and that is the point of the analysis.
- **P50 and P80 finish**: typical target and commitment dates. The gap is the
  schedule contingency.
- **Joint confidence**: use it whenever the user cares about being on time *and*
  on budget. It is never higher than the lower of the two separate
  probabilities, so do not quote a P70 finish and a P70 cost as a 70% plan.
- **Criticality index**: the share of iterations in which the activity is on
  the critical path.
- **Cruciality** (criticality × rank correlation with finish): how much the
  activity actually moves the finish. Rank mitigation by cruciality, not by
  criticality alone: an always-critical activity with a fixed duration has
  zero cruciality.
- **Risk `finish_effect`**: the P80 finish saved by preventing the risk. Rank risk
  responses by it. The conditional impacts compare iterations where the risk did
  and did not occur, so they overstate risks that share a cause.
- **Response comparison**: changes are from the baseline, so negative is better.
  Cost changes already include the cost of the response.
- **`prob_deadline`**: the probability that the activity meets its deadline.
- **Leveled results** move activities to respect capacity. Compare leveled and
  unleveled finishes to show the cost of a resource constraint. Float is not
  reported when leveled.

# Caveats

- One working calendar applies to the whole project, not to single activities or
  resources.
- Leveling uses one priority rule (smallest late start). It is a realistic
  heuristic, not an optimum.

# References

- AACE International Recommended Practice 57R-09, Integrated Cost and
  Schedule Risk Analysis Using Risk Drivers and Monte Carlo Simulation of a CPM
  Model.
- NASA Cost Estimating Handbook, Version 4.0, Appendix J: Joint Cost and
  Schedule Confidence Level (JCL) Analysis.
- Williams, T. (1992). Criticality in stochastic networks. JORS 43(4).
- Kolisch, R. (1996). Serial and parallel resource-constrained project
  scheduling methods revisited. EJOR 90(2).
