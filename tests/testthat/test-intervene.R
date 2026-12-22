#' @srrstats {G5.2} *Error behaviour is tested for all inputs.*
#' @srrstats {G5.4} *Results are checked against values worked out by hand.*

serial_project <- function(...) {
  project_schedule(
    data.frame(id = c("A", "B"), duration = c(5, 5), fixed_cost = c(100, 0)),
    data.frame(source = "A", target = "B"),
    duration_dists = list(B = list(type = "uniform", min = 4, max = 6)),
    ...
  )
}
fixed <- function(v) list(type = "uniform", min = v, max = v)
risky_project <- function() {
  serial_project(risks = list(
    list(id = "R1", prob = 0.5, activities = "A", impact = fixed(3)),
    list(id = "R2", prob = 0.25, activities = "B", impact = fixed(1), cost_impact = fixed(40))
  ))
}
bern <- function(p) list(type = "discrete", values = c(1, 0), probs = c(p, 1 - p))
# Cause drives both children; only Slow delays work, Rate only raises cost.
net_project <- function() {
  project_schedule(
    data.frame(id = "A", duration = 10),
    resources = data.frame(id = "crew", rate = 10),
    assignments = data.frame(activity = "A", resource = "crew", units = 1),
    risk_net = prob_net(
      data.frame(id = c("Cause", "Slow", "Pricey")),
      data.frame(source = "Cause", target = c("Slow", "Pricey")),
      list(
        Cause = bern(0.5),
        Slow = list(type = "conditional", condition = "Cause",
                    true_dist = bern(0.9), false_dist = bern(0.1)),
        Pricey = list(type = "conditional", condition = "Cause",
                      true_dist = bern(0.9), false_dist = bern(0.1))
      )
    ),
    risk_effects = list(
      list(node = "Slow", resources = "crew", effect = "productivity", magnitude = fixed(0.5)),
      list(node = "Pricey", resources = "crew", effect = "rate", magnitude = fixed(1.2))
    )
  )
}

test_that("a prevented risk is removed exactly, iteration by iteration", {
  set.seed(1)
  r <- sra_intervene(risky_project(), do = list(R1 = 0), num_sims = 400)
  d <- r$finish[, 1] - r$finish[, 2]
  expect_true(all(abs(d) < 1e-9 | abs(d - 3) < 1e-9))
  expect_equal(r$effects$mean_finish_change, -mean(d))
  expect_equal(mean(d) / 3, 0.5, tolerance = 0.15)
  expect_equal(r$cost[, 1], r$cost[, 2])

  # Forcing the risk on delays exactly the other iterations.
  set.seed(1)
  on <- sra_intervene(risky_project(), do = c(R1 = 1), num_sims = 400)
  expect_equal(on$finish[, 2] - r$finish[, 2], rep(3, 400))
})

test_that("the baseline matches sra() for the same seed", {
  p <- risky_project()
  set.seed(8)
  s <- sra(p, num_sims = 300)
  set.seed(8)
  r <- sra_intervene(p, do = list(R1 = 0), num_sims = 300)
  expect_equal(r$finish[, "baseline"], s$total_distribution)
  expect_equal(r$cost[, "baseline"], s$cost_distribution)
  # sra() ranks risks by the same comparison.
  expect_equal(s$risk_stats$finish_effect[1], -r$effects$p80_finish_change)
  expect_equal(s$risk_stats$rank, c(1, 2))
})

test_that("several responses are compared net of their cost", {
  set.seed(2)
  r <- sra_intervene(risky_project(),
    do = list(one = list(R1 = 0), two = c(R2 = 0), all = list(R1 = 0, R2 = 0)),
    response_cost = c(two = 5), num_sims = 500
  )
  expect_equal(r$scenarios$scenario, c("baseline", "one", "two", "all"))
  expect_equal(r$effects$response_cost, c(0, 5, 0))
  e <- r$effects
  expect_equal(e$mean_finish_change[3], sum(e$mean_finish_change[1:2]))
  expect_equal(e$mean_cost_change[2] - 5, e$mean_cost_change[3])
  s <- summary(r)
  expect_equal(s$odds$prob_earlier[1], mean(r$finish[, 1] > r$finish[, 2] + 1))
  expect_output(print(r), "include the cost of each response")
  expect_output(print(s), "Chance of beating the baseline")
})

test_that("intervening cuts a node off from its cause", {
  p <- net_project()
  set.seed(3)
  r <- sra_intervene(p, do = list(
    no_slow = list(Slow = 0), no_pricey = list(Pricey = 0), no_cause = list(Cause = 0)
  ), num_sims = 4000)
  e <- r$effects
  # Work takes 10, or 20 when slowed (P = 0.5); prices rise 20% (P = 0.5).
  expect_equal(e$mean_finish_change, c(-5, 0, -4), tolerance = 0.06)
  # Preventing the slowdown leaves price pressure at its original probability.
  expect_equal(mean(r$cost[, "no_slow"]), 100 * (1 + 0.2 * 0.5), tolerance = 0.01)

  # Seeing credits Pricey with a delay it cannot cause; its effect is zero.
  set.seed(3)
  st <- sra(p, num_sims = 4000)$risk_net_stats
  expect_equal(st$finish_effect[st$id == "Pricey"], 0)
  expect_gt(st$conditional_finish_impact[st$id == "Pricey"], 4)
  expect_equal(st$rank[st$id == "Pricey"], 3)
})

test_that("continuous nodes can be set and have no removal effect", {
  p <- project_schedule(
    data.frame(id = "A", duration = 10),
    resources = data.frame(id = "crew", rate = 10),
    assignments = data.frame(activity = "A", resource = "crew", units = 1),
    risk_net = prob_net(data.frame(id = "Sev"),
      data.frame(source = character(0), target = character(0)),
      list(Sev = list(type = "uniform", min = 0.5, max = 1))),
    risk_effects = list(list(node = "Sev", resources = "crew",
                             effect = "productivity", magnitude = "node"))
  )
  r <- sra_intervene(p, do = list(Sev = 0.8), num_sims = 50)
  expect_equal(r$finish[, 2], rep(12.5, 50))
  expect_error(sra_intervene(p, do = list(Sev = 0), num_sims = 50), "non-positive values")
  expect_true(is.na(sra(p, num_sims = 50)$risk_net_stats$finish_effect))
})

test_that("importance is optional and follows the leveling setting", {
  p <- risky_project()
  expect_true(all(is.na(sra(p, 50, importance = FALSE)$risk_stats$finish_effect)))
  expect_true(all(is.na(sra(p, 50, level = TRUE)$risk_stats$finish_effect)))
  expect_false(anyNA(sra(p, 50, level = TRUE, importance = TRUE)$risk_stats$finish_effect))
  expect_error(sra(p, 50, importance = NA), "importance must be a single TRUE or FALSE")
  expect_equal(sra_intervene(p, list(R1 = 0), 50, level = TRUE)$leveled, TRUE)
})

test_that("sra_intervene validates its inputs", {
  p <- risky_project()
  bad <- function(do, msg, x = p, ...) {
    expect_error(sra_intervene(x, do, num_sims = 10, ...), msg, fixed = TRUE)
  }
  bad(list(R1 = 0), "no risks to respond to", x = serial_project())
  bad(list(R1 = 0), "must be a pra_schedule object", x = 1)
  bad("R1", "do must be a named list")
  bad(list(), "do must name each risk")
  bad(list(0), "do must name each risk")
  bad(list(R1 = 0, R1 = 1), "same risk or node twice")
  bad(list(Nope = 0), "unknown risk(s): Nope. Available: R1, R2")
  bad(list(R1 = 0.5), "it can only be: 0, 1")
  bad(list(R1 = NA_real_), "single finite number")
  bad(list(R1 = "a"), "single finite number")
  bad(list(list(R1 = 0)), "every response its own name")
  bad(list(baseline = list(R1 = 0)), "'baseline' is reserved")
  bad(list(a = list(Nope = 0)), "do[['a']] names unknown")
  bad(list(a = list(R1 = 0)), "response_cost must be named", response_cost = 5)
  bad(list(a = list(R1 = 0)), "Unknown: b", response_cost = c(b = 5))
  bad(list(R1 = 0), "finite, non-negative", response_cost = -1)
  bad(list(Slow = 0.5), "can only be: 0, 1", x = net_project())

  clash <- net_project()
  clash$risks <- list(list(id = "Slow", prob = 0.1, activities = "A", act_idx = 1L,
                           impact = fixed(1)))
  bad(list(Slow = 0), "is ambiguous", x = clash)
})

test_that("intervention plots draw finish and cost", {
  pdf(NULL)
  on.exit(dev.off())
  r <- sra_intervene(risky_project(), do = list(R1 = 0), num_sims = 50)
  expect_invisible(plot(r))
  expect_invisible(plot(r, type = "cost"))
  free <- project_schedule(data.frame(id = "A", duration = 1),
    risks = list(list(id = "R", prob = 0.5, activities = "A", impact = fixed(1))))
  expect_message(plot(sra_intervene(free, list(R = 0), 20), type = "cost"), "carries no cost")
})
