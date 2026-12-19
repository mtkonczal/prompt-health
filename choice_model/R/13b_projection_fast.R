# =============================================================================
# 13b_projection_fast.R
# Phase 1 task 4 (NewPath.md s. 3): 1-homogeneous projection scaling.
# Audit and derivation: choice_model/output/p1_homog_audit.md.
#
# WHY. proj_build() (13_projection.R) re-runs fm_all_moments() and
# fm_claims_all() for every projection year: 32 + 18 coverage-by-plan
# combinations over a 73,005 x 100 spending matrix, ~13 of ~17 seconds a year
# and the memory peak. Under the 2019 linear-CARA form every dollar input of
# year t is r_t times its 2026 value (spending draws, deductibles, OOP maxima,
# ESI designs; 13_projection.R units note), and oop(s, D, c0 = 1, c1, M) is
# positively homogeneous of degree 1 in (s, D, M) at fixed c1. So
#   plan / self-only / Medicaid OOP:  O_t = r_t O_2026  (mean r, variance r^2)
#   insurer claims:                   r_t x 2026 claims.
#
# THE ONE PIECE THAT IS NOT r_t x 2026: the uninsured cost (uninsured_cost()).
# Its kappa(fpl) and c(fpl) depend on the FPL ratio, which moves by k_t. With
# the default un_cap = Inf it is exactly linear in spending HIU by HIU,
#   cost_h = g_h x S,   g = kappa + theta c (1 - kappa),
# so a family alternative's OOP is O = A + g_h U (A: r-homogeneous part;
# U: spending of the HIU's uninsured members, before the g factor). Storing the
# five 2026 draw moments E[A], E[U], E[A^2], E[A U], E[U^2] per HIU and
# alternative reproduces the year-t mean and variance exactly:
#   e = r (E[A] + g E[U]),   m2 = r^2 (E[A^2] + 2 g E[A U] + g^2 E[U^2]),
#   v = max(m2 - e^2, 0) R / (R - 1)       (R = number of draws).
# Treating the uninsured moments as r_t x 2026 would be wrong by up to ~1% and
# change empirical meaning; that is deliberately NOT done.
#
# GUARDS. proj_hom_static_ok() / proj_hom_data_ok() check every precondition
# programmatically; any failure gives a warning naming the reason and
# proj_build() falls back to the full rebuild for that part.
# =============================================================================

.proj_hom_cache <- new.env(parent = emptyenv())

# ---- Family: decomposed OOP moments for one coverage assignment -----------------------------------
# Mirrors fm_oop_moments() (08_family_utility.R) term by term but keeps the
# uninsured spending U separate from the r-homogeneous part A. The log
# form keeps the state draws as well as their first two moments.
fm_oop_parts <- function(fam, cover, plan, prm, esi_single = NULL) {
  mem <- fam$mem; Sp <- fam$Sp; h <- mem$h
  isF <- cover == "F"; isS <- cover == "S"; isMD <- cover %in% c("M", "D"); isU <- cover == "U"
  H <- nrow(fam$hiu)
  A <- matrix(0, H, ncol(Sp))
  if (any(isF)) {
    nF <- c(rowsum(as.numeric(isF), h, reorder = TRUE))
    mult <- ifelse(nF >= 2, prm$family_multiplier, 1)
    A <- A + oop(rowsum(Sp * isF, h, reorder = TRUE), D = plan$D * mult, c0 = 1, c1 = plan$c1, M = plan$M * mult)
  }
  if (any(isS)) A <- A + rowsum(oop(Sp, D = esi_single$D, c0 = 1, c1 = esi_single$c1, M = esi_single$M) * isS, h, reorder = TRUE)
  A <- A + prm$mcd_oop_share * rowsum(Sp * isMD, h, reorder = TRUE)
  out <- list(eA = rowMeans(A), aa = rowMeans(A^2), R = ncol(A), hasU = FALSE)
  if (identical(prm$utility_form, "2021")) out$A <- A
  if (any(isU)) {
    U <- rowsum(Sp * isU, h, reorder = TRUE)
    out[c("eU", "au", "uu")] <- list(rowMeans(U), rowMeans(A * U), rowMeans(U^2))
    if (identical(prm$utility_form, "2021")) out$U <- U
    out$hasU <- TRUE
  }
  out
}

# Same alternative / plan enumeration as fm_all_moments().
fm_all_parts <- function(fam, plans, prm) {
  pl <- function(x) plans[plan == x]
  esi <- pl("ESI")
  out <- list()
  for (a in c("UN", "PUB", "EF1", "EPO1", "ECD1", "S1", "S2", "S12", "SPO1", "SPO2", "SPO12"))
    out[[a]] <- fm_oop_parts(fam, fm_member_cover(fam$mem, a), esi, prm, esi)
  cvm <- fm_member_cover(fam$mem, "mB"); cvo <- fm_member_cover(fam$mem, "oB")
  for (t in c("B", "S", "G", "S73", "S87", "S94")) out[[paste0("m", t)]] <- fm_oop_parts(fam, cvm, pl(t), prm)
  for (t in c("B", "S", "G")) out[[paste0("o", t)]] <- fm_oop_parts(fam, cvo, pl(t), prm)
  for (k in 1:2) {
    cvk <- fm_member_cover(fam$mem, paste0("SM", k, "S"))
    for (t in c("B", "S", "G", "S73", "S87", "S94")) out[[paste0("SM", k, t)]] <- fm_oop_parts(fam, cvk, pl(t), prm, esi)
  }
  out
}

# Year-t family moments (list(e, v), as fm_oop_moments returns for the 2019 form).
# g: per-HIU uninsured cost multiplier of year t; r: r_t.
fm_parts_moments <- function(parts, g, r) {
  lapply(parts, function(x) {
    if (x$hasU) {
      e <- r * (x$eA + g * x$eU)
      m2 <- r^2 * (x$aa + 2 * g * x$au + g^2 * x$uu)
    } else {
      e <- r * x$eA; m2 <- r^2 * x$aa
    }
    out <- list(e = e, v = pmax(m2 - e^2, 0) * x$R / (x$R - 1))
    if (!is.null(x$A)) out$O <- if (x$hasU) r * (x$A + g * x$U) else r * x$A
    out
  })
}

# Per-row uninsured cost multiplier g(fpl): cost = g * S when the cap is Inf and
# there is no wealth switch. Evaluated with the model's own uninsured_cost() on a
# unit spending column so the formula is never duplicated.
proj_unins_g <- function(fpl, income, prm) {
  c(uninsured_cost(matrix(1, length(fpl), 1), fpl, income, prm))
}

# Minimal plan table of a parameter set (D, c1, M by plan, ESI last): all that
# fm_all_moments() / fm_oop_moments() read when generosity is off.
proj_plan_table <- function(prm) {
  e <- prm$esi_plan
  data.table::data.table(plan = c(names(prm$tier_ded), "ESI"), D = c(unname(prm$tier_ded), e$D),
                         c1 = c(unname(prm$tier_c1), e$c1), M = c(unname(prm$tier_moop), e$M))
}

# ---- Preconditions ------------------------------------------------------------------------------
# Returns a character vector of failed conditions (empty = homogeneity holds).
proj_hom_static_ok <- function(inp) {
  prm <- inp$prm; p26 <- inp$prm26; r <- inp$ix$r; bad <- character(0)
  if (is.null(p26)) return("inp$prm26 missing (build inputs with proj_inputs())")
  if (!is.null(inp$po)) bad <- c(bad, "public option run (inp$po set): the fast path is not validated with the public plan, full rebuild")
  if (isTRUE(prm$generosity)) bad <- c(bad, "generosity on (induced spending depends on weighted AV)")
  if (isTRUE(prm$un_wealth)) bad <- c(bad, "un_wealth on (liquid-asset cap is a fixed dollar amount)")
  if (!cm_esi_is_flat(prm)) bad <- c(bad, "esi_contrib_mode is not flat (per-offer contributions use the full rebuild)")
  if (isTRUE(prm$sg_par)) bad <- c(bad, "sg_par is on (Stage 2 Route S is a base-year switch)")
  if (!is.infinite(prm$un_cap[["c0"]])) bad <- c(bad, "finite uninsured cap (fixed dollars)")
  if (!is.finite(r) || r <= 0) bad <- c(bad, "r_t not positive and finite")
  rel <- function(a, b) max(abs(a - b) / pmax(abs(b), 1e-300))
  if (rel(prm$tier_ded, p26$tier_ded * r) > 1e-12) bad <- c(bad, "tier_ded is not r x 2026")
  if (rel(prm$tier_moop, p26$tier_moop * r) > 1e-12) bad <- c(bad, "tier_moop is not r x 2026")
  if (rel(prm$esi_plan$D, p26$esi_plan$D * r) > 1e-12) bad <- c(bad, "ESI deductible is not r x 2026")
  if (rel(prm$esi_plan$M, p26$esi_plan$M * r) > 1e-12) bad <- c(bad, "ESI OOP max is not r x 2026")
  if (isTRUE(prm$esi_passthrough) && rel(prm$esi_prem_growth_2026, p26$esi_prem_growth_2026 * r) > 1e-12)
    bad <- c(bad, "esi_prem_growth_2026 is not r x 2026")
  if (!is.null(prm$esi_contrib_growth_2026) && (is.null(p26$esi_contrib_growth_2026) || rel(prm$esi_contrib_growth_2026, p26$esi_contrib_growth_2026 * r) > 1e-12))
    bad <- c(bad, "esi_contrib_growth_2026 is not r x 2026")
  # FAIL CLOSED: every leaf of prm that differs from the 2026 prm must be on the whitelist below, i.e. one that
  # proj_inputs() / proj_build() move by r / k / a and that cannot enter the OOP moments except through the r-scaled
  # plan dollars checked above. A field added by a future module (copays, buy-in, public-option designs, ...) that
  # differs from 2026 is not on the list and switches the fast path off.
  moved <- c("year", "pov_scale", "tier_ded", "tier_moop", "esi_plan$D", "esi_plan$M",
             "esi_ee_contrib_single", "esi_ee_contrib_family", "esi_prem_growth_2026", "esi_contrib_growth_2026", "affordability_pct")
  unk <- setdiff(proj_prm_diff(prm, p26), moved)
  if (length(unk)) bad <- c(bad, paste0("prm field(s) differ from 2026 and are not whitelisted: ", paste(unk, collapse = ", ")))
  bad
}

# Names of the leaves (path "a$b") at which two nested parameter lists differ.
proj_prm_diff <- function(a, b, path = "") {
  if (is.list(a) && is.list(b) && !is.data.frame(a) && !is.data.frame(b)) {
    out <- unlist(lapply(union(names(a), names(b)), function(n)
      proj_prm_diff(a[[n]], b[[n]], if (nzchar(path)) paste0(path, "$", n) else n)))
    return(if (is.null(out)) character(0) else out)
  }
  if (identical(a, b)) character(0) else path
}

# FAIL CLOSED check of the whole year-t plan table (build_plan_designs()) against the 2026 table built from prm26:
# same plans in the same order; dollar columns D and M exactly r_t x 2026; c1 (a rate) identical; av_our_pop is a
# reported statistic that moves with the reweighted population and enters moments only through gen_m (generosity,
# guarded separately), so it is allowed to differ. ANY other column (gen_m, gen_m_oop, copays, buy-in or
# public-option designs, ...) fits no rule and switches the fast path off. c1 must be identical, not r-scaled:
# a coinsurance rate that scaled with r would not be homogeneous.
proj_hom_plans_ok <- function(plans, prm26, r, tol = 1e-12) {
  p26 <- proj_plan_table(prm26); bad <- character(0)
  extra <- setdiff(names(plans), c(names(p26), "av_our_pop"))
  if (length(extra)) bad <- c(bad, paste0("unrecognised plan-table columns: ", paste(extra, collapse = ", ")))
  if (!identical(plans$plan, p26$plan)) bad <- c(bad, "plan names or order differ from 2026")
  else {
    rel <- function(a, b) max(abs(a - b) / pmax(abs(b), 1e-300))
    for (cn in c("D", "M")) if (is.null(plans[[cn]]) || rel(plans[[cn]], p26[[cn]] * r) > tol) bad <- c(bad, paste0("plan ", cn, " is not r x 2026"))
    if (!identical(plans$c1, p26$c1)) bad <- c(bad, "plan c1 differs from 2026")
  }
  bad
}

# Data-level conditions on the rebuilt singles (sg) or families (fam).
proj_hom_data_ok <- function(inp, S26 = NULL, F26 = NULL, sg = NULL, fam = NULL) {
  r <- inp$ix$r; bad <- character(0)
  rel <- function(a, b) max(abs(a - b) / pmax(abs(b), 1e-300))
  if (!is.null(sg)) {
    if (!identical(sg$P, S26$sg$P)) bad <- c(bad, "singles state probabilities differ from 2026")
    if (rel(sg$S, S26$sg$S * r) > 1e-12) bad <- c(bad, "singles spending is not r x 2026")
    if (!isTRUE(all.equal(sg$d$income, S26$d$income, tolerance = 1e-12))) bad <- c(bad, "singles income differs from 2026")
  }
  if (!is.null(fam)) {
    m <- fam$mem; m0 <- F26$fam$mem
    for (nm in c("pub", "lawful", "is_o1", "is_o2", "h", "pid")) if (!identical(m[[nm]], m0[[nm]])) bad <- c(bad, paste0("family member ", nm, " differs from 2026"))
    hs <- paste0("hs_spend_", 1:16); hp <- paste0("hs_prob_", 1:16)
    if (!identical(m[, hp, with = FALSE], m0[, hp, with = FALSE])) bad <- c(bad, "family state probabilities differ from 2026")
    if (rel(as.matrix(m[, hs, with = FALSE]), as.matrix(m0[, hs, with = FALSE]) * r) > 1e-12) bad <- c(bad, "family spending is not r x 2026")
    if (!isTRUE(all.equal(fam$hiu$income, F26$fam$hiu$income, tolerance = 1e-12))) bad <- c(bad, "family income differs from 2026")
    if (!identical(fam$hiu$hiu_id, F26$fam$hiu$hiu_id)) bad <- c(bad, "family HIU order differs from 2026")
  }
  bad
}

# ---- 2026 decomposition (computed once, cached) -----------------------------------------------------
# Needs the 2026 family object (with its draws) and the 2026 parameters. Fails
# (returns NULL with a warning) if recombining at 2026 does not reproduce F26$mom.
proj_hom_prepare <- function(S26, F26, prm26, tol = 1e-9) {
  fam <- F26$fam
  parts <- fm_all_parts(fam, proj_plan_table(prm26), prm26)
  g26 <- proj_unins_g(fam$hiu$fpl, fam$hiu$income, prm26)
  chk <- fm_parts_moments(parts, g26, 1)
  dev <- max(vapply(names(chk), function(a) max(abs(chk[[a]]$e - F26$mom[[a]]$e) / pmax(abs(F26$mom[[a]]$e), 1),
                                                abs(chk[[a]]$v - F26$mom[[a]]$v) / pmax(abs(F26$mom[[a]]$v), 1)), numeric(1)))
  if (identical(prm26$utility_form, "2021")) {
    dev <- max(dev, vapply(names(chk), function(a) {
      ref <- F26$mom[[a]]$O
      if (is.null(ref)) return(Inf)
      max(abs(chk[[a]]$O - ref) / pmax(abs(ref), 1))
    }, numeric(1)))
  }
  if (!all(names(chk) %in% names(F26$mom)) || dev > tol) {
    warning(sprintf("proj_hom_prepare: 2026 recombination deviates from F26$mom by %.3g; fast path disabled.", dev), call. = FALSE)
    return(NULL)
  }
  list(parts = parts, recomb_dev = dev)
}

# Cache key = a full fingerprint of everything proj_hom_prepare() reads: the WHOLE 2026 prm, the member columns that drive
# cover codes, plan membership and the draws' mapping to HIUs (pid, h, pub, lawful, is_o1, is_o2, A_AGE), the full draw
# matrix Sp, the HIU count and the 2026 moments it is checked against. (The previous key hashed only five sums, which two
# different 2026 states, e.g. a Phase 2 scenario state with different pub or offers, or a different mcd_oop_share, c1,
# family_multiplier or pub_exit_takeup, could share: the cache would then silently return the wrong parts.)
# Cost: one md5 over about 60 MB, a fraction of a second.
.proj_digest <- function(x) {
  if (requireNamespace("digest", quietly = TRUE)) return(digest::digest(x, algo = "md5"))
  f <- tempfile(); on.exit(unlink(f)); saveRDS(x, f, compress = FALSE)   # fallback: md5 of the serialized object
  unname(tools::md5sum(f))
}
proj_hom_key <- function(S26, F26, prm26) {
  mem <- F26$fam$mem
  cols <- c("pid", "h", "pub", "lawful", "is_o1", "is_o2", "A_AGE")
  stopifnot(all(cols %in% names(mem)))
  .proj_digest(list(prm = prm26, mem = as.list(mem[, cols, with = FALSE]), n_hiu = nrow(F26$fam$hiu), Sp = F26$fam$Sp, mom = F26$mom))
}

proj_hom_get <- function(inp, S26, F26, hom = NULL) {
  if (!is.null(hom)) return(hom)
  key <- proj_hom_key(S26, F26, inp$prm26)
  if (is.null(.proj_hom_cache[[key]])) .proj_hom_cache[[key]] <- proj_hom_prepare(S26, F26, inp$prm26)
  .proj_hom_cache[[key]]
}

# ---- Year-t objects from the 2026 ones ------------------------------------------------------------
# Singles: plan and Medicaid moments scale; the uninsured moments are recomputed
# from the year-t draws (n x 16, cheap) because kappa(fpl), c(fpl) move with k_t.
proj_hom_singles_mom <- function(S26, sg, plans, prm, r) {
  m0 <- S26$mom
  sc <- function(m) list(e = r * m$e, v = r^2 * m$v)
  O_un <- uninsured_cost(sg$S, sg$d$fpl, sg$d$income, prm, liq = sg$d$liq, nw = sg$d$networth)
  out <- list(plan = lapply(m0$plan[plans$plan], sc), un = oop_moments(sg$P, O_un), mcd = sc(m0$mcd))
  if (identical(prm$utility_form, "2021")) {
    out$O <- lapply(m0$O, function(z) z * r)
    out$O$UN <- O_un
    out$P <- sg$P
  }
  out
}
