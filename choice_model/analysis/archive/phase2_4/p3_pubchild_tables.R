# =============================================================================
# p3_pubchild_tables.R   (pub-child diagnostic; ANALYSIS ONLY). Expectations: output/p3_pubchild_diag_expectations.md (committed first).
#   Rscript choice_model/analysis/p3_pubchild_tables.R
# Part (b) reads choice_model/output/s15_t7c_decomp_fwd.rds (member table).
# Parts (a) and (c) read choice_model/output/p3_pubchild_probs_fwd.rds, written by analysis/p3_pubchild_probs.R (skipped if absent).
# Medicaid gain of the fix over the glitch baseline (t7c fwd, static, families only), persons:
#   dMCD = sum_h sum_j [Ps - Pb](h, j) x W_MCD(h, j),  W_MCD(h, j) = weight of members of type MCD in HIU h under alternative j.
# Source attribution: within an HIU the mass that leaves alternatives (dP < 0) is allocated pro rata to the alternatives that gain
# (dP > 0); a flow i -> j moves (W_MCD(j) - W_MCD(i)) persons to Medicaid. Sums exactly to dMCD.
# Type-count artifact: fm_member_type() counts cover D (child on the employer plan with Medicaid secondary, alternative ECD) as ESI
# (08:66), so a D child leaving ECD is counted ESI -> MCD although she is already enrolled in Medicaid. Variant 1 counts D as MCD,
# variant 2 splits it 50/50 (as fm_alpha does).
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath("."); out_dir <- file.path(root, "choice_model/output")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
stamp <- format(Sys.time(), "%Y-%m-%d")
M <- function(v) sum(v) / 1e6
show <- function(title, x) { cat("\n== ", title, " ==\n", sep = ""); print(x, digits = 3); invisible(x) }
write_tab <- function(x, nm) { fwrite(x, file.path(out_dir, sprintf("p3_pubchild_%s_%s.csv", nm, stamp))); x }
CBO_MCD <- 0.1       # CBO 58313: Medicaid/CHIP +0.1M (t7c, section 2b)

# ============================================================================================
# (b) duals inside the observed-ESI group, from the saved member table
# ============================================================================================
r <- readRDS(file.path(out_dir, "s15_t7c_decomp_fwd.rds")); m <- copy(r$mem)
m[, dMCD := (s_MCD - b_MCD) * wgt]
aff <- m[, any(new_elig), by = h]; m[aff, on = "h", affected := i.V1]      # HIUs with a newly credit-eligible member (t7c "newly affected")
m[, obs_grp := data.table::fcase(cov_esi_adj == 1 & cov_medicaid_adj == 1, "dual (ESI and Medicaid both reported)",
                                 obs_type == "MCD", "observed Medicaid, no ESI", obs_type == "ESI", "observed ESI only",
                                 obs_type == "UN", "observed uninsured", default = paste0("observed ", obs_type))]
cat(sprintf("\nTotal Medicaid change, all modeled members: %+.4fM (t7c +0.471M); pub members %+.4fM; non-pub %+.4fM\n", M(m$dMCD), M(m[pub == TRUE, dMCD]), M(m[pub == FALSE, dMCD])))
B1 <- m[pub == TRUE, .(members_M = M(wgt), dMCD_M = M(dMCD), base_MCD_M = M(b_MCD * wgt), scen_MCD_M = M(s_MCD * wgt), base_ESI_M = M(b_ESI * wgt), scen_ESI_M = M(s_ESI * wgt)), by = obs_grp][order(-members_M)]
B1[, `:=`(pct_of_dMCD = round(100 * dMCD_M / sum(dMCD_M), 1))]
show("(b) Pub members (Medicaid/CHIP-eligible) by observed coverage: members, Medicaid change, base and scenario predicted persons by type (M)", B1); write_tab(B1, "b_pub_by_observed")
B2 <- m[pub == TRUE & affected == TRUE, .(members_M = M(wgt), dMCD_M = M(dMCD)), by = obs_grp][order(-members_M)]
B2[, pct_of_dMCD := round(100 * dMCD_M / sum(dMCD_M), 1)]
show("(b) Same, in HIUs with a newly credit-eligible member (t7c 'newly affected' HIUs)", B2); write_tab(B2, "b_pub_by_observed_affected")
B3 <- m[pub == TRUE & obs_type == "ESI", .(members_M = M(wgt), dMCD_M = M(dMCD), kids_M = M(wgt * (A_AGE < 19)), dMCD_kids_M = M(dMCD * (A_AGE < 19))),
        by = .(dual = cov_medicaid_adj == 1 & cov_esi_adj == 1, affected)][order(-affected, -dual)]
show("(b) The observed-ESI pub group (obs_type ESI, employer priority): duals vs ESI-only, all HIUs and affected HIUs", B3); write_tab(B3, "b_observed_ESI_duals")
dual_share_members <- B3[, sum(members_M[dual])] / B3[, sum(members_M)]; dual_share_gain <- B3[, sum(dMCD_M[dual])] / B3[, sum(dMCD_M)]
cat(sprintf("\nDuals are %.1f%% of the observed-ESI pub members and carry %.1f%% of that group's Medicaid change\n", 100 * dual_share_members, 100 * dual_share_gain))

# ============================================================================================
# (a) by source alternative, and (c) base EF1 / EPO1 / ECD1, from the full probability matrices
# ============================================================================================
pf <- file.path(out_dir, "p3_pubchild_probs_fwd.rds")
if (!file.exists(pf)) { cat("\n", pf, " not found: parts (a) and (c) skipped (run analysis/p3_pubchild_probs.R first).\n"); quit(save = "no") }
P <- readRDS(pf); Pb <- P$fP_b; Ps <- P$fP_s; dP <- Ps - Pb; alts <- P$alts
grp <- c(UN = "UN", PUB = "PUB", EF1 = "EF1/EF2", EF2 = "EF1/EF2", EPO1 = "EPO1/EPO2", EPO2 = "EPO1/EPO2", ECD1 = "ECD1/ECD2", ECD2 = "ECD1/ECD2",
         S1 = "S1/S2/S12", S2 = "S1/S2/S12", S12 = "S1/S2/S12", SPO1 = "SPO1/SPO2/SPO12", SPO2 = "SPO1/SPO2/SPO12", SPO12 = "SPO1/SPO2/SPO12",
         mB = "mB/mS/mG", mS = "mB/mS/mG", mG = "mB/mS/mG", oB = "oB/oS/oG", oS = "oB/oS/oG", oG = "oB/oS/oG",
         SM1B = "SM1x", SM1S = "SM1x", SM1G = "SM1x", SM2B = "SM2x", SM2S = "SM2x", SM2G = "SM2x")[alts]
gl <- unique(grp)
gsum <- function(X) sapply(gl, function(g) rowSums(X[, grp == g, drop = FALSE]))
hu <- P$hiu; mem <- P$mem
# D-kid weight per HIU under the two ECD alternatives (all other alternatives have none)
Dw <- matrix(0, nrow(hu), length(alts), dimnames = list(NULL, alts))
for (a in c("ECD1", "ECD2")) {
  cv <- fm_member_cover(mem, a)
  Dw[, a] <- c(rowsum(mem$wgt * (cv == "D"), mem$h, reorder = TRUE))
}
flows <- function(Wm) {            # Wm: H x J weight of members counted as Medicaid under each alternative
  neg <- pmax(-dP, 0); pos <- pmax(dP, 0); T <- rowSums(pos); T[T == 0] <- NA
  dest <- rowSums(pos * Wm) / T; dest[is.na(dest)] <- 0
  src <- neg * (dest - Wm)                                   # H x J: gain attributed to the alternative the mass leaves
  src_avg <- rowSums(neg * Wm) / T; src_avg[is.na(src_avg)] <- 0
  dst <- pos * (Wm - src_avg)                                # same total, attributed to the alternative the mass goes to
  list(total = sum(dP * Wm), by_src = colSums(src), by_dst = colSums(dst), neg = neg, pos = pos, T = T, Wm = Wm)
}
f0 <- flows(P$tcW$MCD)
cat(sprintf("\nMedicaid change from the matrices (D counted ESI, as in the model): %+.4fM; check against member table %+.4fM\n", f0$total / 1e6, M(m$dMCD)))
f1 <- flows(P$tcW$MCD + Dw); f2 <- flows(P$tcW$MCD + 0.5 * Dw)
cat(sprintf("Variant 1 (D counted as Medicaid): %+.4fM ; variant 2 (D split 50/50): %+.4fM ; artifact = %.4fM (variant 1), %.4fM (variant 2)\n",
            f1$total / 1e6, f2$total / 1e6, (f0$total - f1$total) / 1e6, (f0$total - f2$total) / 1e6))
sg <- function(v) tapply(v, grp, sum)[gl] / 1e6
A1 <- data.table(source_group = gl, gain_M_model = as.numeric(sg(f0$by_src)), gain_M_D_as_MCD = as.numeric(sg(f1$by_src)), gain_M_D_split = as.numeric(sg(f2$by_src)),
                 prob_mass_leaving_M = as.numeric(sg(colSums(f0$neg * (hu$W / hu$n_mod)) * 1e6)))
A1[, `:=`(artifact_M = gain_M_model - gain_M_D_as_MCD, pct_of_total = round(100 * gain_M_model / sum(gain_M_model), 1))]
show("(a) Medicaid gain by SOURCE alternative group (M persons): model count, D counted as Medicaid (genuine), artifact = difference", A1[order(-gain_M_model)]); write_tab(A1[order(-gain_M_model)], "a_by_source_group")
A2 <- data.table(dest_group = gl, gain_M_model = as.numeric(sg(f0$by_dst)), gain_M_D_as_MCD = as.numeric(sg(f1$by_dst)))
A2[, artifact_M := gain_M_model - gain_M_D_as_MCD]
show("(a) Same by DESTINATION alternative group", A2[order(-gain_M_model)]); write_tab(A2[order(-gain_M_model)], "a_by_destination_group")
# source x destination matrix of the gain (model count), groups
neg_g <- gsum(f0$neg); pos_g <- gsum(f0$pos); posW_g <- gsum(f0$pos * f0$Wm); negW_g <- gsum(f0$neg * f0$Wm)
SD <- matrix(0, length(gl), length(gl), dimnames = list(source = gl, dest = gl))
for (i in seq_along(gl)) for (j in seq_along(gl)) SD[i, j] <- sum((neg_g[, i] * posW_g[, j] - negW_g[, i] * pos_g[, j]) / f0$T, na.rm = TRUE) / 1e6
SDt <- as.data.table(SD, keep.rownames = "source"); SDt <- SDt[, c("source", gl[colSums(abs(SD)) > 0.003]), with = FALSE]
show("(a) Medicaid gain by source (rows) and destination (columns), group level, model count (M)", SDt); write_tab(SDt, "a_source_x_destination")
# artifact detail: ECD sources only
ecd <- c("ECD1", "ECD2")
art_ecd <- (sum(f0$neg[, ecd] * (rowSums(f0$pos * f0$Wm) / f0$T - f0$Wm[, ecd]), na.rm = TRUE) - sum(f1$neg[, ecd] * (rowSums(f1$pos * f1$Wm) / f1$T - f1$Wm[, ecd]), na.rm = TRUE)) / 1e6
cat(sprintf("Artifact located in flows OUT of ECD1/ECD2: %.4fM of %.4fM total artifact (variant 1)\n", art_ecd, (f0$total - f1$total) / 1e6))
# flows INTO ECD (D kids pick up ESI count in the scenario's lower mass): the artifact is symmetric; report the net D-kid persons by alt
Dkid <- data.table(alt = c("ECD1", "ECD2"), D_children_M_base = c(M(Dw[, "ECD1"] * Pb[, "ECD1"]), M(Dw[, "ECD2"] * Pb[, "ECD2"])), D_children_M_scen = c(M(Dw[, "ECD1"] * Ps[, "ECD1"]), M(Dw[, "ECD2"] * Ps[, "ECD2"])))
show("Expected D (dual-covered) children counted as ESI in the type counts: base and scenario (M persons)", Dkid)

# ---- (c) base probabilities in two-parent HIUs with a pub child and offer 1 ----
fw <- hu$W / hu$n_mod
sel_2p <- hu$n_heads == 2 & hu$offer1 & hu$split_ok & hu$n_pub > 0
sel_1p <- hu$n_heads == 1 & hu$offer1 & hu$split_ok & hu$n_pub > 0
cprof <- function(sel, label) {
  keep <- c("EF1", "ECD1", "EPO1", "S1", "SPO1", "S12", "SPO12", "UN", "PUB")
  tb <- data.table(alt = c(keep, "mB/mS/mG", "SM1x", "oB/oS/oG"))
  grpx <- c(setNames(keep, keep), mB = "mB/mS/mG", mS = "mB/mS/mG", mG = "mB/mS/mG", SM1B = "SM1x", SM1S = "SM1x", SM1G = "SM1x", oB = "oB/oS/oG", oS = "oB/oS/oG", oG = "oB/oS/oG")
  fn <- function(X) sapply(tb$alt, function(g) sum(fw[sel] * rowSums(X[sel, names(grpx)[grpx == g], drop = FALSE])) / sum(fw[sel]))
  tb[, `:=`(base_prob = round(fn(Pb), 4), scen_prob = round(fn(Ps), 4))]
  tb[, `:=`(available_share = sapply(alt, function(g) { cols <- names(grpx)[grpx == g]; sum(fw[sel] * (rowSums(P$A_b[sel, cols, drop = FALSE]) > 0)) / sum(fw[sel]) }))]
  cat(sprintf("\n-- %s: %d HIUs, %.2fM HIU-equivalents (weight W / n_mod), observed alternative: %s\n", label, sum(sel), sum(fw[sel]) / 1e6,
              paste(sprintf("%s %.0f%%", names(sort(tapply(fw[sel], hu$obs_alt[sel], sum), decreasing = TRUE))[1:5], 100 * sort(tapply(fw[sel], hu$obs_alt[sel], sum), decreasing = TRUE)[1:5] / sum(fw[sel])), collapse = ", ")))
  tb
}
C2 <- cprof(sel_2p, "two-parent HIUs with offer 1, split_ok, a pub member"); show("(c) Two-parent: base and scenario probabilities", C2); write_tab(C2, "c_two_parent_probs")
C1 <- cprof(sel_1p, "one-head HIUs (same filter)"); show("(c) One-head: base and scenario probabilities", C1); write_tab(C1, "c_one_head_probs")
# price tie: EF1 vs EPO1 contribution (C_b), two-parent
pr <- data.table(n_off = hu$n_off[sel_2p], EF1 = P$C_b[sel_2p, "EF1"], EPO1 = P$C_b[sel_2p, "EPO1"], ECD1 = P$C_b[sel_2p, "ECD1"], w = fw[sel_2p])
pr <- pr[, .(HIUs_M = sum(w) / 1e6, mean_EF1 = sum(w * EF1) / sum(w), mean_EPO1 = sum(w * EPO1) / sum(w), mean_ECD1 = sum(w * ECD1) / sum(w), share_EF1_eq_EPO1 = sum(w * (abs(EF1 - EPO1) < 1e-9)) / sum(w)), by = .(n_off_ge2 = n_off >= 2)]
show("(c) Employee premium paid (C) under EF1, EPO1, ECD1 in two-parent HIUs: the flat-contribution tie", pr); write_tab(pr, "c_price_tie")
# Medicaid gain that originates in HIUs by their base EF1+ECD1 vs EPO1 weight
sel_all_pub <- hu$n_pub > 0
Hh <- data.table(h = seq_len(nrow(hu)), gain = rowSums(dP * P$tcW$MCD), pEF = Pb[, "EF1"] + Pb[, "EF2"] + Pb[, "ECD1"] + Pb[, "ECD2"], pEPO = Pb[, "EPO1"] + Pb[, "EPO2"],
                 pS = Pb[, "S1"] + Pb[, "S2"] + Pb[, "S12"] + Pb[, "SPO1"] + Pb[, "SPO2"] + Pb[, "SPO12"], two = hu$n_heads == 2)
Hh[, base_mix := fcase(pEF >= pEPO & pEF >= pS, "base mostly employer family plan (EF or ECD)", pEPO >= pS, "base mostly EPO", default = "base mostly self-only (S/SPO)")]
D1 <- Hh[hu$n_pub > 0][, .(dMCD_M = M(gain)), by = base_mix][order(-dMCD_M)]; D1[, pct := round(100 * dMCD_M / sum(dMCD_M), 1)]
show("(c) Medicaid gain by the HIU's dominant base alternative family (pub-member HIUs)", D1); write_tab(D1, "c_gain_by_base_mix")

# ---- share of the overshoot ----
over <- f0$total / 1e6 - CBO_MCD
S <- data.table(item = c("type-count artifact, variant 1 (D counted as Medicaid)", "type-count artifact, variant 2 (D split 50/50)", "gain from flows out of ECD1/ECD2 (model count)",
                         "gain from flows out of EF1/EF2 (model count)", "gain from flows out of S*/SPO* (model count)", "Medicaid gain among duals (b)", "Medicaid gain among pub members observed on Medicaid (b)"),
                M = c((f0$total - f1$total) / 1e6, (f0$total - f2$total) / 1e6, A1[source_group == "ECD1/ECD2", gain_M_model], A1[source_group == "EF1/EF2", gain_M_model],
                      A1[source_group %in% c("S1/S2/S12", "SPO1/SPO2/SPO12"), sum(gain_M_model)], B1[grepl("^dual", obs_grp), dMCD_M], B1[grepl("^observed Medicaid", obs_grp), dMCD_M]))
S[, pct_of_overshoot := round(100 * M / over, 1)]
cat(sprintf("\nOvershoot = %.4fM - %.1fM (CBO) = %.4fM. Items overlap (artifact and duals are largely the same children): do not add.\n", f0$total / 1e6, CBO_MCD, over))
show("Share of the Medicaid overshoot by item", S); write_tab(S, "share_of_overshoot")
cat("\ndone\n")
