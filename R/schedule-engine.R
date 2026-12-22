# Internal scheduling engine shared by cpm() and sra().
#
# Activities are indexed 1..n in the order of the `activities` data frame.
# Durations are held as a matrix with one row per iteration and one column per
# activity, so the critical path method passes run across every Monte Carlo
# iteration at once: each activity is visited once, in topological order, and
# its dates are computed as length-`num_sims` vectors. Only resource leveling,
# which is inherently sequential, loops over iterations.


# Internal: numerical tolerance for date comparisons on a schedule whose dates
# reach `horizon`.
sched_tol <- function(horizon) {
  sqrt(.Machine$double.eps) * max(1, abs(horizon), na.rm = TRUE)
}


# Internal: topological order by Kahn's algorithm, preferring the original
# activity order among ready activities so that the order is stable. When the
# links contain a cycle, stop and name the activities on it: nodes that cannot
# reach a cycle are pruned so that only the cyclic core is reported.
sched_topo_order <- function(ids, from, to) {
  n <- length(ids)
  a <- matrix(FALSE, n, n)
  a[cbind(from, to)] <- TRUE
  indeg <- colSums(a)
  done <- logical(n)
  ord <- integer(0)
  for (step in seq_len(n)) {
    ready <- which(!done & indeg == 0)
    if (length(ready) == 0) break
    k <- ready[1]
    done[k] <- TRUE
    ord <- c(ord, k)
    indeg <- indeg - a[k, ]
  }
  if (length(ord) < n) {
    left <- which(!done)
    repeat {
      sub <- a[left, left, drop = FALSE]
      keep <- rowSums(sub) > 0 & colSums(sub) > 0
      if (all(keep)) break
      left <- left[keep]
    }
    stop(paste(
      "The links contain a cycle among activities:",
      paste(ids[left], collapse = ", ")
    ))
  }
  ord
}


# Internal: one link's constraint on its target's early start, given the
# source's early dates and the target's duration (all vectors).
sched_link_es <- function(type, lag, es_i, ef_i, d_j) {
  switch(type,
    FS = ef_i + lag,
    SS = es_i + lag,
    FF = ef_i + lag - d_j,
    SF = es_i + lag - d_j
  )
}


# Internal: forward pass. `D` is an iterations x activities duration matrix.
# Every activity starts no earlier than its floor: time 0, its constraint date
# or the status time. An activity that has started keeps its actual start.
sched_forward <- function(D, x) {
  m <- nrow(D)
  n <- ncol(D)
  ES <- matrix(0, m, n)
  EF <- matrix(0, m, n)
  lk <- x$links
  e <- x$engine
  for (j in x$order) {
    es <- rep(if (e$started[j]) e$actual_start[j] else e$floor[j], m)
    for (l in e$pred[[j]]) {
      i <- lk$from_idx[l]
      es <- pmax(es, sched_link_es(lk$type[l], lk$lag[l], ES[, i], EF[, i], D[, j]))
    }
    ES[, j] <- es
    EF[, j] <- es + D[, j]
  }
  list(ES = ES, EF = EF, finish = if (n > 0) apply_rowmax(EF) else numeric(m))
}


# Internal: row maxima without apply() overhead.
apply_rowmax <- function(M) {
  out <- M[, 1]
  if (ncol(M) > 1) {
    for (k in 2:ncol(M)) out <- pmax(out, M[, k])
  }
  out
}


# Internal: backward pass from the project finish `finish` (a vector, one value
# per iteration). Activities with no successors finish no later than the
# project finish.
sched_backward <- function(D, x, finish) {
  m <- nrow(D)
  n <- ncol(D)
  LS <- matrix(0, m, n)
  LF <- matrix(0, m, n)
  lk <- x$links
  for (i in rev(x$order)) {
    lf <- finish
    for (l in x$engine$succ[[i]]) {
      j <- lk$to_idx[l]
      lag <- lk$lag[l]
      cand <- switch(lk$type[l],
        FS = LS[, j] - lag,
        SS = LS[, j] - lag + D[, i],
        FF = LF[, j] - lag,
        SF = LF[, j] - lag + D[, i]
      )
      lf <- pmin(lf, cand)
    }
    LF[, i] <- lf
    LS[, i] <- lf - D[, i]
  }
  list(LS = LS, LF = LF)
}


# Internal: free float of each activity on early dates: how far it can slip
# without delaying any successor's early dates or the project finish.
sched_free_float <- function(D, ES, EF, x, finish) {
  m <- nrow(D)
  n <- ncol(D)
  FF <- matrix(0, m, n)
  lk <- x$links
  for (i in seq_len(n)) {
    ff <- finish - EF[, i]
    for (l in x$engine$succ[[i]]) {
      j <- lk$to_idx[l]
      lag <- lk$lag[l]
      slack <- switch(lk$type[l],
        FS = ES[, j] - lag - EF[, i],
        SS = ES[, j] - lag - ES[, i],
        FF = EF[, j] - lag - EF[, i],
        SF = EF[, j] - lag - ES[, i]
      )
      ff <- pmin(ff, slack)
    }
    FF[, i] <- pmax(ff, 0)
  }
  FF[, x$engine$complete] <- NA
  FF
}


# Internal: the parts of the leveling problem that do not change between
# iterations, laid out as plain vectors so that the per-iteration loops do no
# data frame or matrix lookups.
sched_level_prep <- function(x) {
  n <- nrow(x$activities)
  cr <- which(!is.na(x$resources$capacity))
  U <- x$units[, cr, drop = FALSE]
  lk <- x$links
  uses <- U > 0
  e <- x$engine
  from <- lapply(e$pred, function(l) lk$from_idx[l])
  list(
    n = n,
    cap = x$resources$capacity[cr],
    need = lapply(seq_len(n), function(j) which(uses[j, ])),
    units = lapply(seq_len(n), function(j) as.numeric(U[j, uses[j, ]])),
    pred_from = from,
    pred_type = lapply(e$pred, function(l) lk$type[l]),
    pred_lag = lapply(e$pred, function(l) lk$lag[l]),
    succ_act = lapply(seq_len(n), function(i) which(vapply(from, function(f) i %in% f, logical(1)))),
    num_pred = vapply(from, function(f) length(unique(f)), integer(1)),
    started = e$started,
    complete = e$complete,
    actual_start = e$actual_start,
    floor = e$floor,
    # Activities that compete with each activity for a limited resource.
    share = lapply(seq_len(n), function(j) {
      setdiff(which(rowSums(uses[, uses[j, ], drop = FALSE]) > 0), j)
    }),
    total_lag = sum(abs(lk$lag))
  )
}


# Internal: resource-constrained schedule for a single iteration by the serial
# schedule-generation scheme. Activities are taken one at a time from those
# whose predecessors are all scheduled, lowest priority value first (ties by
# early start, then activity order), and each is placed at the earliest time
# that satisfies its links and keeps every capacity-limited resource within
# capacity over the whole of its duration. Time is continuous.
#
# Usage is held as a step function: `used[[r]][k]` units of resource `r` are
# taken from time `from[k]` until `from[k + 1]`, the last step lasting forever.
# When an activity does not fit, the earliest start worth trying next is the end
# of a step that blocks it. Activities already under way are booked first, at
# their actual start, whether or not they fit.
#
# `prep` comes from sched_level_prep(). Returns early start and finish vectors
# plus, for each activity, its precedence-feasible start `t0`, used by the
# driving-path trace.
sched_level_one <- function(d, prep, prio, es0) {
  n <- prep$n
  es <- ef <- t0v <- rep(NA_real_, n)
  tol <- sched_tol(sum(d) + prep$total_lag + max(prep$floor))
  # Position of each activity in the order it would be taken if every activity
  # were eligible; the next one is then the eligible activity ranked lowest.
  taken <- order(!prep$started, prio, es0, seq_len(n))
  waiting <- prep$num_pred
  open <- rep(TRUE, n)
  from <- 0
  used <- rep(list(0), length(prep$cap))

  for (step in seq_len(n)) {
    at <- which(open & waiting[taken] == 0)[1]
    open[at] <- FALSE
    j <- taken[at]
    dj <- d[j]

    t0 <- if (prep$started[j]) prep$actual_start[j] else prep$floor[j]
    pf <- prep$pred_from[[j]]
    for (l in seq_along(pf)) {
      i <- pf[l]
      t0 <- max(t0, sched_link_es(prep$pred_type[[j]][l], prep$pred_lag[[j]][l],
                                  es[i], ef[i], dj))
    }

    t <- t0
    need <- prep$need[[j]]
    if (length(need) > 0 && dj > tol) {
      units <- prep$units[[j]]
      blocked <- used[[need[1]]] + units[1] > prep$cap[need[1]] + tol
      for (k in seq_along(need)[-1]) {
        blocked <- blocked | used[[need[k]]] + units[k] > prep$cap[need[k]] + tol
      }
      # The last step carries no usage, so it never blocks and has no end. Steps
      # shorter than the tolerance are rounding artifacts of adjoining work.
      b <- which(blocked)
      to <- from[b + 1L]
      real <- to - from[b] > tol
      b_from <- from[b][real]
      b_to <- to[real]
      if (prep$started[j]) b_from <- numeric(0)
      for (k in seq_along(b_from)) {
        if (b_from[k] >= t + dj - tol) break
        if (b_to[k] > t + tol) t <- b_to[k]
      }

      # Book the activity, splitting the steps it starts and ends in.
      for (cut in c(t, t + dj)) {
        k <- findInterval(cut, from)
        if (from[k] != cut) {
          from <- append(from, cut, k)
          used <- lapply(used, function(u) append(u, u[k], k))
        }
      }
      inside <- which(from >= t & from < t + dj)
      for (k in seq_along(need)) {
        used[[need[k]]][inside] <- used[[need[k]]][inside] + units[k]
      }
    }
    es[j] <- t
    ef[j] <- t + dj
    t0v[j] <- t0
    nxt <- prep$succ_act[[j]]
    waiting[nxt] <- waiting[nxt] - 1
  }
  list(es = es, ef = ef, t0 = t0v)
}


# Internal: driving-path criticality for a single resource-leveled iteration.
# Starting from the activities that finish the project, walk backward through
# whatever set each activity's start: a binding link, or (when the activity was
# held past its precedence-feasible start) a capacity-sharing activity whose
# finish released the resource at that moment. Float is not meaningful once
# resources move dates, so this trace replaces the zero-float test.
sched_driving <- function(d, es, ef, t0, prep) {
  finish <- max(ef)
  tol <- sched_tol(finish)
  crit <- ef >= finish - tol
  queue <- which(crit)
  while (length(queue) > 0) {
    j <- queue[1]
    queue <- queue[-1]
    drivers <- integer(0)
    if (es[j] <= t0[j] + tol) {
      pf <- prep$pred_from[[j]]
      for (l in seq_along(pf)) {
        i <- pf[l]
        # A start already made cannot be what is holding the project up.
        if (prep$started[i] && prep$pred_type[[j]][l] %in% c("SS", "SF")) next
        cand <- sched_link_es(prep$pred_type[[j]][l], prep$pred_lag[[j]][l],
                              es[i], ef[i], d[j])
        if (cand >= es[j] - tol) drivers <- c(drivers, i)
      }
    } else {
      share <- prep$share[[j]]
      drivers <- share[abs(ef[share] - es[j]) <= tol]
    }
    new <- unique(drivers[!crit[drivers]])
    crit[new] <- TRUE
    queue <- c(queue, new)
  }
  crit & !prep$complete
}


# Internal: schedule every iteration. `D` is an iterations x activities duration
# matrix. Returns early dates, project finish and a logical criticality matrix.
# Without leveling the passes are fully vectorized and an activity is critical
# when its total float is within tolerance of zero. With leveling, each
# iteration is scheduled by the serial schedule-generation scheme, prioritized
# by that iteration's unconstrained late start, and criticality comes from the
# driving-path trace.
sched_run <- function(D, x, level = FALSE) {
  fw <- sched_forward(D, x)
  bw <- sched_backward(D, x, fw$finish)
  if (!level) {
    # Completed activities have no float and cannot be critical.
    done <- x$engine$complete
    bw$LS[, done] <- NA
    bw$LF[, done] <- NA
    TF <- bw$LS - fw$ES
    tol <- sched_tol(max(fw$finish, 0))
    return(list(
      ES = fw$ES, EF = fw$EF, LS = bw$LS, LF = bw$LF, TF = TF,
      finish = fw$finish, critical = !is.na(TF) & TF <= tol
    ))
  }
  m <- nrow(D)
  n <- ncol(D)
  ES <- matrix(0, m, n)
  EF <- matrix(0, m, n)
  crit <- matrix(FALSE, m, n)
  prep <- sched_level_prep(x)
  for (k in seq_len(m)) {
    lv <- sched_level_one(D[k, ], prep, prio = bw$LS[k, ], es0 = fw$ES[k, ])
    ES[k, ] <- lv$es
    EF[k, ] <- lv$ef
    crit[k, ] <- sched_driving(D[k, ], lv$es, lv$ef, lv$t0, prep)
  }
  list(
    ES = ES, EF = EF, LS = NULL, LF = NULL, TF = NULL,
    finish = apply_rowmax(EF), critical = crit
  )
}


# Internal: per-activity cost rate (resource cost per period of duration).
sched_cost_rate <- function(x) {
  if (ncol(x$units) == 0) return(numeric(nrow(x$activities)))
  as.numeric(x$units %*% x$resources$rate)
}


# Internal: cumulative time-phased quantity on a time grid. Each activity's
# amount `A[, j]` is spread linearly over [ES, EF]; a zero-duration activity
# books its whole amount at its start. Returns an iterations x grid matrix.
sched_cumulative <- function(A, ES, EF, grid) {
  m <- nrow(A)
  out <- matrix(0, m, length(grid))
  G <- matrix(grid, m, length(grid), byrow = TRUE)
  for (j in seq_len(ncol(A))) {
    if (all(A[, j] == 0)) next
    dur <- EF[, j] - ES[, j]
    frac <- (G - ES[, j]) / ifelse(dur > 0, dur, 1)
    frac <- pmin(pmax(frac, 0), 1)
    frac[dur <= 0, ] <- (G[dur <= 0, , drop = FALSE] >= ES[dur <= 0, j]) * 1
    out <- out + A[, j] * frac
  }
  out
}


# Internal: resource usage on a time grid for resource column `r`. An activity
# occupies [ES, EF). Returns an iterations x grid matrix.
sched_usage <- function(units_r, ES, EF, grid) {
  m <- nrow(ES)
  out <- matrix(0, m, length(grid))
  G <- matrix(grid, m, length(grid), byrow = TRUE)
  for (j in which(units_r > 0)) {
    out <- out + units_r[j] * ((G >= ES[, j]) & (G < EF[, j]))
  }
  out
}


# Internal: column quantiles of an iterations x grid matrix as a data frame.
sched_band <- function(M, grid, probs = c(0.10, 0.50, 0.90)) {
  q <- apply(M, 2, stats::quantile, probs = probs, names = FALSE)
  q <- matrix(q, nrow = length(probs))
  out <- data.frame(time = grid, mean = colMeans(M))
  for (k in seq_along(probs)) {
    out[[paste0("p", round(probs[k] * 100))]] <- q[k, ]
  }
  out
}
