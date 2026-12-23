# Measures Reported by a Schedule Risk Analysis.

Definitions of the columns in `activity_stats`, `risk_stats` and
`risk_net_stats`, returned by
[`sra()`](https://paulgovan.github.io/PRA/reference/sra.md).

## Details

**Activity measures.**

- *Criticality index*: the proportion of iterations in which the
  activity is critical (zero total float, or on the driving path when
  leveled).

- *Duration sensitivity*: Spearman rank correlation between the
  activity's sampled duration and the project finish.

- *Cruciality index*: criticality index times duration sensitivity
  (Williams, 1992), which ranks activities by how much they actually
  move the finish date.

- *Schedule sensitivity index (SSI)*: criticality index times the ratio
  of the activity's duration standard deviation to the project finish
  standard deviation (PMI, 2009).

Measures based on duration spread are `NA` for activities whose duration
never varies.

**Risk measures.** Each risk's *effect* is how far the P80 finish and
P80 cost fall when that risk is prevented and everything else is left as
drawn, which is what a response that eliminates the risk is worth (see
[`sra_intervene()`](https://paulgovan.github.io/PRA/reference/sra_intervene.md)).
Risks are ranked by it. The *conditional impact* is the mean finish (or
cost) in iterations where the risk occurred minus the mean where it did
not; it is `NA` when the risk always or never occurred. The two differ
for risks that share a cause: the conditional impact credits a risk with
the effects of others that tend to occur alongside it. Effects
reschedule the project once per risk, so with `level = TRUE` they are
computed only when `importance = TRUE`, and risks are otherwise ranked
by conditional impact.

**Risk networks.** When the schedule has a `risk_net` (see
[`project_schedule()`](https://paulgovan.github.io/PRA/reference/project_schedule.md)),
its nodes are sampled jointly with
[`prob_net_sim()`](https://paulgovan.github.io/PRA/reference/prob_net_sim.md)
in every iteration, so risks that share a root cause occur together, and
their `risk_effects` scale the productivity and cost rates of the
resources they name. A root cause's effect includes every risk it
drives. Only event nodes (0 or 1) have effects, since a severity has no
natural "prevented" value; use
[`sra_intervene()`](https://paulgovan.github.io/PRA/reference/sra_intervene.md)
to set one.

## References

Williams, Terry M. Criticality in stochastic networks. Journal of the
Operational Research Society 43.4 (1992): 353-357.

Project Management Institute. Practice Standard for Project Risk
Management. Newtown Square, PA: PMI, 2009.

Vanhoucke, Mario. Measuring time: Improving project performance using
earned value management. Springer, 2009.

## See also

[`sra()`](https://paulgovan.github.io/PRA/reference/sra.md), and
[`sra_intervene()`](https://paulgovan.github.io/PRA/reference/sra_intervene.md)
to test a response to a risk. The book chapter [Schedule Risk
Analysis](https://paulgovan.github.io/PRA/book/ch-schedule.html) works
through an example.
