# =============================================================================
# 03_align.R
# Align one MEPS-HC year to MEPS-consistent NHEA benchmarks, following the
# three steps in Bernard, Selden and Pylypchuk (2015), "Aligning the MEPS to
# Aggregate U.S. Benchmarks, 2010" (AHRQ WP 15002), pp. 5-7:
#
#   1. Upweight Medicaid/CHIP enrollees (MEPS undercounts them), raking to keep
#      the MEPS distribution of age x sex, poverty, Medicare and uninsurance.
#   2. Upweight the top 3 percent of spenders within four hierarchical coverage
#      groups (Medicare, Medicaid/CHIP, private, full-year uninsured) to close
#      40 percent of the remaining gaps in Medicare, Medicaid, private insurance
#      and out-of-pocket spending; rake to keep age x sex, race/ethnicity,
#      poverty and coverage. The literature BSP cite (Aizcorbe et al. 2012;
#      Zuvekas et al. 2005) attributes a third to a half of the MEPS-NHEA gap
#      to missing high-cost cases, which is why part of the gap is closed with
#      weights rather than by scaling everyone's dollars.
#   3. Scale dollars within each service x payer cell to close what is left.
#
# The output is the aligned weight w_al and aligned spending tot_al.
# =============================================================================

# Iterative proportional fitting. `margins` is a list of list(x = grouping
# vector, target = named vector of totals). Returns adjusted weights.
rake_weights <- function(w, margins, tol = 1e-9, max_iter = 500) {
  idx <- lapply(margins, function(m) {
    f <- as.character(m$x)
    if (!all(unique(f) %in% names(m$target))) stop("Raking target missing a category.", call. = FALSE)
    list(f = f, target = m$target)
  })
  for (it in seq_len(max_iter)) {
    worst <- 0
    for (m in idx) {
      cur <- tapply(w, m$f, sum)
      adj <- m$target[names(cur)] / cur
      w <- w * adj[m$f]
      worst <- max(worst, abs(adj - 1))
    }
    if (worst < tol) return(unname(w))
  }
  warning(sprintf("Raking did not converge (worst adjustment %.2e).", worst), call. = FALSE)
  unname(w)
}

meps_age_sex <- function(age, female) {
  paste0(cut(age, c(-Inf, 5, 17, 24, 34, 44, 54, 64, 74, Inf), right = TRUE), "_", female)
}

payer_totals <- function(d, w) {
  cells <- cell_names()
  tot <- colSums(d[, ..cells] * w) / 1e9
  payer <- sub("^.*__", "", names(tot))
  tapply(tot, payer, sum)
}

# Weighted top-share flag within groups: TRUE for the highest spenders who
# together carry `share` of the group's weight.
top_share_flag <- function(x, w, g, share = 0.03) {
  out <- logical(length(x))
  for (gg in unique(g)) {
    i <- which(g == gg)
    o <- i[order(-x[i])]
    cw <- cumsum(w[o]) / sum(w[o])
    out[o] <- cw <= share
  }
  out
}

align_meps_year <- function(d, bench, medicaid_upweight = 0.11, top_share = 0.03, gap_close = 0.40,
                            max_top_upweight = 2) {
  d <- data.table::copy(d)
  w0 <- d$PERWT
  agesex <- meps_age_sex(d$age, d$female)
  cells <- cell_names()

  # Benchmarks by our payer groups and by cell.
  bench[, payer_group := names(bsp_payer_groups)[match(payer, sapply(bsp_payer_groups, function(z) z$bsp[1]))]]
  bench[payer %in% bsp_payer_groups$other$bsp, payer_group := "other"]
  bcell <- bench[, .(bench_b = sum(bench_b)), by = .(service, payer_group)]
  bcell[, cell := paste(service, payer_group, sep = "__")]
  bpay <- bcell[, .(bench_b = sum(bench_b)), by = payer_group]
  bpay <- stats::setNames(bpay$bench_b, bpay$payer_group)

  tab <- function(x, w) tapply(w, as.character(x), sum)
  m0 <- payer_totals(d, w0)   # public-use file, unadjusted

  # ---- Step 1: Medicaid/CHIP upweight ------------------------------------------
  # BSP used +11 percent for 2010; we keep their figure (a parameter) because we
  # have no current MEPS-consistent administrative count to recompute it.
  mcd <- d$MCDEV == 1
  tgt_mcd <- tab(mcd, w0); tgt_mcd["TRUE"] <- tgt_mcd["TRUE"] * (1 + medicaid_upweight)
  tgt_mcd["FALSE"] <- sum(w0) - tgt_mcd["TRUE"]
  w1 <- rake_weights(w0, list(
    list(x = agesex, target = tab(agesex, w0)),
    list(x = d$POVCAT, target = tab(d$POVCAT, w0)),
    list(x = d$MCREV == 1, target = tab(d$MCREV == 1, w0)),
    list(x = d$UNINS == 1, target = tab(d$UNINS == 1, w0)),
    list(x = mcd, target = tgt_mcd)))
  m1 <- payer_totals(d, w1)

  # ---- Step 2: high-cost upweight ----------------------------------------------
  top <- top_share_flag(d$TOTEXP, w1, d$cov_group, top_share)
  covtop <- paste(d$cov_group, top, sep = "_")
  base_cov <- tab(d$cov_group, w1); base_top <- tab(d$cov_group[top], w1[top])
  grp_payer <- c(medicare = "medicare", medicaid = "medicaid", private = "phi", uninsured = "oop")
  target_pay <- m1[grp_payer] + gap_close * pmax(0, bpay[grp_payer] - m1[grp_payer])
  names(target_pay) <- names(grp_payer)
  fixed <- list(list(x = agesex, target = tab(agesex, w1)), list(x = d$RACETHX, target = tab(d$RACETHX, w1)),
                list(x = d$POVCAT, target = tab(d$POVCAT, w1)))
  w_step2 <- function(a) {
    tg <- c(); for (g in names(grp_payer)) {
      tg[paste0(g, "_TRUE")] <- base_top[g] * (1 + a[g])
      tg[paste0(g, "_FALSE")] <- base_cov[g] - base_top[g] * (1 + a[g])
    }
    rake_weights(w1, c(fixed, list(list(x = covtop, target = tg))), tol = 1e-7)
  }
  obj <- function(a) {
    names(a) <- names(grp_payer)
    m <- payer_totals(d, w_step2(a))[grp_payer]
    sum(((m - target_pay) / target_pay)^2)
  }
  # Groups whose payer is already at or above its benchmark get no upweight.
  need <- bpay[grp_payer] > m1[grp_payer]
  a0 <- stats::setNames(rep(0, 4), names(grp_payer))
  if (any(need)) {
    free <- names(grp_payer)[need]
    f2 <- function(x) { a <- a0; a[free] <- x; obj(a) }
    opt <- stats::optim(rep(0.1, length(free)), f2, method = "L-BFGS-B", lower = 0, upper = max_top_upweight)
    a0[free] <- opt$par
  }
  w2 <- w_step2(a0)
  m2 <- payer_totals(d, w2)

  # ---- Step 3: scale dollars by service x payer cell ---------------------------
  mcell <- colSums(d[, ..cells] * w2) / 1e9
  fac <- bcell[match(cells, cell), bench_b] / mcell
  fac[!is.finite(fac)] <- 1
  for (k in seq_along(cells)) data.table::set(d, j = cells[k], value = d[[cells[k]]] * fac[k])
  d[, tot_al := rowSums(.SD), .SDcols = cells]
  d[, w_al := w2]
  m3 <- payer_totals(d, w2)

  list(d = d,
       payer = data.table::data.table(payer_group = names(bpay), meps_raw_b = as.numeric(m0[names(bpay)]), step1_b = as.numeric(m1[names(bpay)]),
                                      step2_b = as.numeric(m2[names(bpay)]), aligned_b = as.numeric(m3[names(bpay)]),
                                      benchmark_b = as.numeric(bpay)),
       cell_factors = data.table::data.table(cell = cells, meps_after_reweight_b = as.numeric(mcell),
                                             benchmark_b = bcell[match(cells, cell), bench_b], factor = as.numeric(fac)),
       top_upweight = a0,
       top_share_after = tapply(w2[top], d$cov_group[top], sum) / tapply(w2, d$cov_group, sum),
       medicaid_share = c(before = sum(w0[mcd]) / sum(w0), after = sum(w2[mcd]) / sum(w2)))
}
