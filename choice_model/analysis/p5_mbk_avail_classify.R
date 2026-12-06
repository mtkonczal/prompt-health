# Availability of the six nongroup columns, scenario (Medicaid variant) versus BASE A0, for the MediKids Stage 1 modifier: (a) does the gain appear with mk_family_alt OFF, (b) cause by
# cell and HIU, (c) persons by class. COUNTS ONLY: no coverage outcome, no score_policy.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p5_mbk_avail_classify.R
data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
bf <- list.files("data/processed/base_file", pattern = "^asec2026_persons_v4[.]rds$", full.names = TRUE); stopifnot(length(bf) == 1L)
p <- readRDS(bf); prm <- cm_params(); cl <- applicable_pct_schedules()$current_law_2026
bc <- calibrate_baseline(p, prm, cl, p_file = bf); prm <- bc$prm; sched <- bc$sched_base
mod <- p5_medikids(credit = "enrolled_only"); cols <- FM_ALTS_K
pn <- { pc <- mod(data.table::copy(p)); pc$pid[pc$mk_new %in% TRUE] }
# the scenario state with mk_family_alt OFF (the default) and ON
ss_off <- build_scenario_state(bc, mod); ss_on <- build_scenario_state(bc, mod, mk_family_alt = TRUE)
stopifnot(is.null(ss_off$F$k), !is.null(ss_on$F$k))
avail_final <- function(F) {      # the availability eval_both uses, for the six columns (forcing and off-dominance re-applied after forcing)
  fp <- fm_premiums(F$fam, prm, sched, factor = 1); fA <- fm_availability(F$fam, prm, fp); fA[fm_force_index(F, nrow(fA))] <- TRUE
  if (isTRUE(prm$off_dominance)) fA[fp$ptc > 0 & F$fam$hiu$n_on == F$fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
  fA }
A_off <- avail_final(ss_off$F)[, cols]; A_on <- avail_final(ss_on$F)[, cols]; A0 <- bc$F$A0[, cols]
cat("(a) scenario M-variant availability does not depend on mk_family_alt: identical OFF vs ON:", identical(A_off, A_on), "\n")
kk <- sort(unique(ss_off$F$fam$mem$h[ss_off$F$fam$mem$pid %in% pn]))
gain <- A_off & !A0; loss <- A0 & !A_off
H <- nrow(A0); iskk <- seq_len(H) %in% kk
cat(sprintf("(a) with mk_family_alt OFF, scenario vs BASE A0 on the six nongroup columns: HIUs (all %d) with a GAIN %d, with a LOSS %d; among the %d k-eligible HIUs: gain %d, loss %d; among the %d non-k-eligible HIUs: gain %d, loss %d\n",
            H, sum(rowSums(gain) > 0), sum(rowSums(loss) > 0), length(kk), sum(rowSums(gain[kk, , drop = FALSE]) > 0), sum(rowSums(loss[kk, , drop = FALSE]) > 0),
            H - length(kk), sum(rowSums(gain[!iskk, , drop = FALSE]) > 0), sum(rowSums(loss[!iskk, , drop = FALSE]) > 0)))
# (b) components
comp <- function(F) { hu <- F$fam$hiu; fp <- fm_premiums(F$fam, prm, sched, factor = 1)
  struct <- cbind(mB = hu$n_on > 0, mS = hu$n_on > 0, mG = hu$n_on > 0, oB = hu$n_off > 0, oS = hu$n_off > 0, oG = hu$n_off > 0)
  over <- sapply(cols, function(a) fp$C[, a] >= prm$budget_frac * hu$income & fp$C[, a] > 0)
  od <- matrix(FALSE, nrow(hu), 6, dimnames = list(NULL, cols)); if (isTRUE(prm$off_dominance)) od[, c("oB", "oS", "oG")] <- (fp$ptc > 0 & hu$n_on == hu$n_off)
  list(struct = struct, over = over, od = od, raw = struct & !over & !od) }
cb <- comp(bc$F); cs <- comp(ss_off$F)
forced_b <- sapply(cols, function(a) fm_alts[bc$F$oa$idx] == a)
cat("check: base components reproduce A0 (raw availability OR the observed alternative forced), strict equality:", identical(unname(cb$raw | forced_b), unname(A0)), "; cells that differ:", sum((cb$raw | forced_b) != A0), "\n")
classify <- function(chg, cb, cs, dir) {   # chg: logical H x 6; returns a character matrix of classes ("" where no change)
  out <- matrix("", H, 6, dimnames = dimnames(chg))
  s_b <- cb$struct; s_s <- cs$struct; o_b <- cb$over; o_s <- cs$over; d_b <- cb$od; d_s <- cs$od
  for (j in seq_along(cols)) { i <- which(chg[, j])
    if (dir == "gain") cls <- ifelse(!s_b[i, j] & s_s[i, j], "alternative-set (n_on/n_off 0 in base)", ifelse(o_b[i, j] & !o_s[i, j], "budget test", ifelse(d_b[i, j] & !d_s[i, j], "off-exchange dominance", "other (forcing / not explained)")))
    else cls <- ifelse(s_b[i, j] & !s_s[i, j], "alternative-set (n_on/n_off 0 in scenario)", ifelse(!o_b[i, j] & o_s[i, j], "budget test", ifelse(!d_b[i, j] & d_s[i, j], "off-exchange dominance", "other (forcing / not explained)")))
    out[i, j] <- cls }
  out }
for (dir in c("gain", "loss")) {
  chg <- if (dir == "gain") gain else loss
  cm <- classify(chg, cb, cs, dir); cat(sprintf("\n(b) %s vs base, cell classes (HIU x column), all HIUs:\n", toupper(dir))); print(table(cm[cm != ""]))
  cat("    by column:\n"); print(table(column = rep(cols, each = H)[cm != ""], class = cm[cm != ""]))
  hc <- apply(cm, 1, function(r) { r <- r[r != ""]; if (!length(r)) "" else paste(sort(unique(r)), collapse = " + ") })
  hw <- ss_off$F$fam$hiu$W; mem <- ss_off$F$fam$mem; nk <- mem$h %in% kk & mem$pid %in% pn
  nkh <- as.numeric(rowsum(mem$wgt * nk, mem$h, reorder = TRUE)[, 1])
  cat(sprintf("(c) %s, by HIU class: HIUs, persons in the HIUs (M), newly eligible children in them (M):\n", toupper(dir)))
  tb <- data.frame(class = sort(unique(hc[hc != ""])), stringsAsFactors = FALSE)
  tb$hius <- sapply(tb$class, function(k) sum(hc == k)); tb$persons_m <- sapply(tb$class, function(k) sum(hw[hc == k]) / 1e6); tb$new_children_m <- sapply(tb$class, function(k) sum(nkh[hc == k]) / 1e6)
  tb <- rbind(tb, data.frame(class = "TOTAL (any change)", hius = sum(hc != ""), persons_m = sum(hw[hc != ""]) / 1e6, new_children_m = sum(nkh[hc != ""]) / 1e6)); print(tb, row.names = FALSE)
}
# ---- Added (reviewer, pre-registration): adults versus children among the persons in the gain and loss HIUs, and the overlap of the 271 loss HIUs with X (counts only) ----
mem <- ss_off$F$fam$mem; hu <- bc$F$fam$hiu
gain_h <- rowSums(gain) > 0; loss_h <- rowSums(loss) > 0
child <- mem$A_AGE <= 18; newk <- mem$pid %in% pn
split <- function(sel_h, lab) cat(sprintf("%s: %d HIUs; persons %.3fM = children 0-18 %.3fM (of which newly eligible %.3fM) + adults 19+ %.3fM\n", lab, sum(sel_h), sum(mem$wgt[sel_h[mem$h]]) / 1e6,
  sum(mem$wgt[sel_h[mem$h] & child]) / 1e6, sum(mem$wgt[sel_h[mem$h] & newk]) / 1e6, sum(mem$wgt[sel_h[mem$h] & !child]) / 1e6))
split(gain_h, "GAIN HIUs"); split(loss_h, "LOSS HIUs"); split(gain_h | loss_h, "GAIN or LOSS HIUs")
# X (design v7): observed-nongroup newly eligible children in HIUs where an SM* alternative is AVAILABLE (a2) or whose newly eligible children are in MIXED observed coverage (b)
ngf <- function(nm) if (nm %in% names(mem)) mem[[nm]] %in% 1 else rep(FALSE, nrow(mem))
mem_ng <- newk & (ngf("cov_marketplace_adj") | ngf("cov_offmarket_adj") | ngf("cov_nongroup_adj"))
nn <- as.numeric(rowsum(as.numeric(newk), mem$h, reorder = TRUE)[, 1]); ngn <- as.numeric(rowsum(as.numeric(mem_ng), mem$h, reorder = TRUE)[, 1])
mixed_h <- ngn >= 1 & ngn < nn
sm_av <- ((hu$offer1 & hu$n_mod >= 2 & hu$n_on_x1 > 0) | (hu$offer2 & hu$n_mod >= 2 & hu$n_on_x2 > 0)) %in% TRUE
x_kid <- mem_ng & (sm_av[mem$h] | mixed_h[mem$h])
cat(sprintf("X (availability-based, a2 + b): %.3fM observed nongroup newly eligible children\n", sum(mem$wgt[x_kid]) / 1e6))
cat(sprintf("overlap of X children with the 271 LOSS HIUs: %.3fM of X; with the LOSS HIUs' newly eligible children (%.3fM): %.1f%%; X children in GAIN HIUs: %.3fM\n",
            sum(mem$wgt[x_kid & loss_h[mem$h]]) / 1e6, sum(mem$wgt[newk & loss_h[mem$h]]) / 1e6, 100 * sum(mem$wgt[x_kid & loss_h[mem$h]]) / sum(mem$wgt[newk & loss_h[mem$h]]), sum(mem$wgt[x_kid & gain_h[mem$h]]) / 1e6))
# the 1,209 / 271 split of the earlier count gate: the ON path (k variant = base) against the M variant, for the same HIUs
cat(sprintf("\nreference (earlier count gate): M available while the k variant is not = the GAIN cells vs base; HIUs with a gain among k-eligible: %d\n", sum(rowSums(gain[kk, , drop = FALSE]) > 0)))
