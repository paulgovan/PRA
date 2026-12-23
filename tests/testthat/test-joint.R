#' @srrstats {G5.2} *Error behaviour is explicitly demonstrated through tests.*
#' @srrstats {G5.2b} *Tests trigger every error message and compare with expected values.*
#' @srrstats {G5.3} *Return objects tested for absence of NA, NaN, Inf.*
#' @srrstats {G5.5} *Stochastic tests use fixed seeds.*
#' @srrstats {G5.6} *Parameter recovery: independent and perfectly dependent cost and finish reproduce known joint probabilities.*
#' @srrstats {G5.8} *Edge conditions: constant results, ties, certain and impossible targets.*

# An sra object whose finish and cost are replaced by known values, so that
# expected joint probabilities can be counted by hand.
known_sra <- function(finish, cost) {
  p <- project_schedule(
    data.frame(id = "A", duration = 1),
    resources = data.frame(id = "r", rate = 1),
    assignments = data.frame(activity = "A", resource = "r", units = 1)
  )
  x <- sra(p, num_sims = 2)
  x$total_distribution <- finish
  x$cost_distribution <- cost
  x$num_sims <- length(finish)
  x
}

costed_project <- function() {
  project_schedule(
    data.frame(id = c("A", "B", "C"), duration = c(3, 5, 4), fixed_cost = c(1000, 0, 500)),
    data.frame(source = c("A", "A"), target = c("B", "C")),
    duration_dists = list(
      B = list(type = "triangular", a = 4, b = 5, c = 9),
      C = list(type = "triangular", a = 3, b = 4, c = 8)
    ),
    resources = data.frame(id = "crew", rate = 200),
    assignments = data.frame(activity = c("B", "C"), resource = "crew", units = 1)
  )
}

test_that("joint probabilities match a hand count", {
  x <- known_sra(finish = 1:10, cost = c(1, 2, 9, 4, 5, 6, 3, 8, 7, 10))
  j <- joint_confidence(x, finish = 5, cost = 5, confidence = 0.5)
  expect_equal(j$prob_finish, 0.5)
  expect_equal(j$prob_cost, 0.5)
  # Iterations 1, 2, 4 and 5 meet both; 3 is late on cost, 7 on finish.
  expect_equal(j$prob_joint, 0.4)
  expect_equal(j$outcomes, c(both = 0.4, finish_only = 0.1, cost_only = 0.1, neither = 0.4))
  # Rank 6 is the first at which five iterations meet both.
  expect_equal(j$pair$finish, 6)
  expect_equal(j$pair$cost, 6)
  expect_equal(j$pair$percentile, 0.6)
  expect_equal(j$pair$achieved, 0.5)
})

test_that("known dependence gives known joint confidence (G5.6)", {
  n <- 20000
  set.seed(1)
  u <- runif(n)
  v <- runif(n)
  # Independent: joint = product, so the balanced percentile is sqrt(p).
  ind <- joint_confidence(known_sra(u, v), finish = 0.5, cost = 0.8, confidence = 0.7)
  expect_equal(ind$prob_joint, 0.4, tolerance = 0.03)
  expect_equal(ind$pair$percentile, sqrt(0.7), tolerance = 0.02)
  # Perfectly dependent: joint = the smaller, and the percentile is p itself.
  dep <- joint_confidence(known_sra(u, 100 * u), finish = 0.5, cost = 80, confidence = 0.7)
  expect_equal(dep$prob_joint, min(dep$prob_finish, dep$prob_cost))
  expect_equal(dep$pair$percentile, 0.7)
  expect_equal(dep$correlation, 1)
})

test_that("pairs and frontier reach the level and no lower rank does", {
  set.seed(3)
  res <- sra(costed_project(), num_sims = 1500)
  f <- res$total_distribution
  k <- res$cost_distribution
  for (p in c(0.05, 0.5, 0.7, 0.95)) {
    j <- joint_confidence(res, confidence = p)
    expect_gte(j$pair$achieved, p)
    expect_equal(j$pair$achieved, mean(f <= j$pair$finish & k <= j$pair$cost))
    r <- round(j$pair$percentile * 1500)
    if (r > 1) expect_lt(mean(f <= sort(f)[r - 1] & k <= sort(k)[r - 1]), p)
    reached <- mapply(function(a, b) mean(f <= a & k <= b), j$frontier$finish, j$frontier$cost)
    expect_true(all(reached >= p))
    expect_false(is.unsorted(j$frontier$finish))
    expect_false(is.unsorted(-j$frontier$cost))
  }
})

test_that("joint_confidence defaults to the deterministic plan", {
  set.seed(3)
  res <- sra(costed_project(), num_sims = 1500)
  before <- .Random.seed
  j <- joint_confidence(res)
  expect_identical(.Random.seed, before)
  expect_s3_class(j, "joint_confidence")
  expect_equal(j$finish_target, res$deterministic$finish)
  expect_equal(j$cost_target, res$deterministic$cost)
  expect_equal(j$prob_finish, res$prob_deterministic)
  expect_equal(j$confidence, 0.7)
  expect_lte(j$prob_joint, min(j$prob_finish, j$prob_cost))
  expect_equal(sum(j$outcomes), 1)
  expect_false(anyNA(unlist(j[c("prob_joint", "pair", "frontier", "correlation")])))
  s <- summary(res)
  expect_equal(s$prob_deterministic_joint, j$prob_joint)
  expect_output(print(s), "Probability of meeting both deterministic finish and cost")
})

test_that("ties, constants and extreme targets behave (G5.8)", {
  tied <- joint_confidence(known_sra(rep(c(1, 2), each = 5), rep(c(10, 20), 5)),
                           confidence = 0.6)
  expect_equal(tied$pair$finish, 2)
  expect_equal(tied$pair$cost, 20)
  expect_equal(tied$pair$achieved, 1)

  const <- joint_confidence(known_sra(rep(5, 20), rep(100, 20)), finish = 5, cost = 100)
  expect_equal(const$prob_joint, 1)
  expect_true(is.na(const$correlation))
  expect_output(print(summary(const)), "Both together: 100.0%")

  x <- known_sra(1:10, 1:10)
  expect_equal(joint_confidence(x, finish = 1000, cost = 1000)$prob_joint, 1)
  expect_equal(joint_confidence(x, finish = 0, cost = 1000)$prob_joint, 0)
  # 0.07 * 100 is slightly above 7 in floating point.
  expect_equal(PRA:::jcl_count(0.07, 100), 7)
})

test_that("joint_confidence validates its arguments (G5.2b)", {
  x <- known_sra(1:10, 1:10)
  expect_error(joint_confidence(list()), "x must be an sra object returned by sra()", fixed = TRUE)
  expect_error(joint_confidence(known_sra(1:10, rep(0, 10))), "x carries no cost")
  for (arg in c("finish", "cost", "confidence")) {
    call_with <- function(v) do.call(joint_confidence, c(list(x), stats::setNames(list(v), arg)))
    expect_error(call_with("a"), paste(arg, "must be a single number"))
    expect_error(call_with(c(0.1, 0.2)), paste(arg, "must be a single number"))
    expect_error(call_with(NaN), paste(arg, "must not be NaN"))
    expect_error(call_with(NA_real_), paste(arg, "must not be NA"))
    expect_error(call_with(Inf), paste(arg, "must not be infinite"))
  }
  expect_error(joint_confidence(x, confidence = 0), "confidence must be between 0 and 1")
  expect_error(joint_confidence(x, confidence = 1), "confidence must be between 0 and 1")
  expect_error(joint_confidence(x, confidence = 70), "confidence must be between 0 and 1")
  expect_error(summary(joint_confidence(x), levels = 2), "levels must be numbers between 0 and 1")
  expect_error(plot(joint_confidence(x), max_points = 0), "max_points must be a single number")
})

test_that("joint_confidence methods report and draw", {
  set.seed(3)
  j <- joint_confidence(sra(costed_project(), num_sims = 500), confidence = 0.75)
  expect_output(expect_identical(print(j), j), "For 75% joint confidence")
  s <- summary(j)
  expect_s3_class(s, "summary.joint_confidence")
  expect_equal(s$pairs$confidence, c(0.5, 0.6, 0.7, 0.75, 0.8, 0.9))
  expect_false(is.unsorted(s$pairs$finish))
  expect_false(is.unsorted(s$pairs$cost))
  expect_output(print(s), "Rank correlation")
  withr::local_pdf(NULL)
  expect_invisible(plot(j))
  expect_identical(plot(j, max_points = 50, main = "x"), j)
})

test_that("finish targets can be dates and reported dates round-trip", {
  dated <- function(unit) {
    p <- costed_project()
    p$start_date <- as.Date("2027-01-04")
    p$time_unit <- unit
    set.seed(3)
    sra(p, num_sims = 500)
  }
  wk <- dated("weeks")
  by_date <- joint_confidence(wk, finish = as.Date("2027-03-15"))
  expect_equal(by_date$finish_target, 10)
  expect_equal(by_date$prob_joint, joint_confidence(wk, finish = 10)$prob_joint)
  expect_equal(joint_confidence(dated("days"), finish = as.Date("2027-01-14"))$finish_target, 10)
  expect_equal(joint_confidence(wk, finish = as.Date("2026-12-01"))$prob_joint, 0)

  # The plan finishes after exactly 8 weeks, so its date is not rounded on.
  expect_output(print(joint_confidence(wk)),
                paste0("8 weeks (", format(as.Date("2027-03-01"), "%d %b %Y"), ")"), fixed = TRUE)
  expect_output(print(summary(by_date)), "date")
  # A date read off the balanced pair still gives the requested confidence.
  pair <- joint_confidence(wk, confidence = 0.8)$pair
  d <- as.Date(PRA:::sched_date_label(pair$finish, wk$project), "%d %b %Y")
  expect_gte(joint_confidence(wk, finish = d, cost = pair$cost)$prob_joint, 0.8)

  expect_error(joint_confidence(wk, finish = as.Date(NA)), "one non-missing Date")
  expect_error(joint_confidence(wk, finish = as.Date("2027-03-15") + 0:1), "one non-missing Date")
  expect_error(joint_confidence(dated("months"), finish = as.Date("2027-03-15")),
               "finish can only be a Date when")
  undated <- sra(costed_project(), num_sims = 50)
  expect_error(joint_confidence(undated, finish = as.Date("2027-03-15")),
               "finish can only be a Date when")
  expect_false(any(grepl("(", capture.output(print(joint_confidence(undated)))[3:5], fixed = TRUE)))
})

test_that("round finishes and costs are not printed in scientific notation", {
  p <- project_schedule(data.frame(id = "A", duration = 100000, fixed_cost = 9e6))
  res <- sra(p, num_sims = 10)
  expect_output(print(cpm(p)), "Project finish: 100000 ", fixed = TRUE)
  expect_output(print(res), "Deterministic finish: 100000 ", fixed = TRUE)
  expect_output(print(summary(res)), "Deterministic: 9,000,000 ", fixed = TRUE)
  j <- capture.output(print(joint_confidence(res)), print(summary(joint_confidence(res))))
  expect_true(any(grepl("Cost within 9,000,000:", j, fixed = TRUE)))
  expect_false(any(grepl("9e+06", j, fixed = TRUE)))
})
