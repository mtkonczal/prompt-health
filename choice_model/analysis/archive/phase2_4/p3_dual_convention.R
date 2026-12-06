# =============================================================================
# p3_dual_convention.R   (ANALYSIS ONLY, no model code changed). Expectations: output/p3_dual_convention_expectations.md (committed first).
# The pub-child diagnostic (output/p3_pubchild_diag.md) found that the family-glitch Medicaid overshoot is a count convention: cover D
# (child on the employer plan with Medicaid secondary, alternative ECD) is counted as ESI only (08:66). This applies the same
# decomposition to the Session 14 2026 scenarios run_projection.R reports:
#   perm_offers  = enhanced credits, permanent offer response (prm$offer_kappa)
#   s3385_offers = same enhanced schedule, temporary offer response (prm$offer_kappa_temp)
# and tabulates base-year children's Medicaid and ESI totals under four conventions against CBO 62539, Figure 7, ages 0-18, 2026.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p3_dual_convention.R
# Conventions for a D child: current (ESI only), D as Medicaid, split 50/50, both (counted in each source, as CBO's table does).
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath("."); out_dir <- file.path(root, "choice_model/output")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
say <- function(...) cat(sprintf("%s %s\n", format(Sys.time(), "%H:%M:%S"), sprintf(...)))
show <- function(title, x) { cat("\n== ", title, " ==\n", sep = ""); print(x, digits = 4); invisible(x) }
stamp <- format(Sys.time(), "%Y-%m-%d")
write_tab <- function(x, nm) { fwrite(x, file.path(out_dir, sprintf("p3_dual_%s_%s.csv", nm, stamp))); x }
M <- function(v) sum(v) / 1e6
prm <- cm_params_from_config(file.path(root, "choice_model/config/s14.R")); sch <- applicable_pct_schedules(); cl <- sch$current_law_2026; enh <- sch$enhanced
p <- readRDS(cm_base_file(root)); plans <- build_plan_designs(p, prm)
t0 <- Sys.time()
S <- setup_singles(p, prm, cl, plans); F <- setup_families(p, prm, cl, plans)
b <- eval_both(S, F, prm, cl, 1); R0 <- b$R
b0 <- if (isTRUE(prm$silver_load)) silver_components(S, F, b) else NULL
say("setup done (%.1f min); R0 %.4f", as.numeric(difftime(Sys.time(), t0, units = "mins")), R0)
V0 <- eo_setup(S, F, prm); h <- eo_holders(p, S, F, prm)
phi_base <- c(B = 1, S = 1, G = 1)                      # 2026 baseline premium factors (proj_baseline: observed premiums)
hu <- F$fam$hiu; mem <- F$fam$mem; tcW <- fm_type_counts(F$fam)$W
Dw <- matrix(0, nrow(hu), length(fm_alts), dimnames = list(NULL, fm_alts))     # weight of D children by HIU and alternative
for (a in c("ECD1", "ECD2")) Dw[, a] <- c(rowsum(mem$wgt * (fm_member_cover(mem, a) == "D"), mem$h, reorder = TRUE))
# conventions: weight of a D child counted as Medicaid (cm) and removed from ESI (ce)
conv <- data.table(convention = c("current (D as ESI)", "D as Medicaid", "split 50/50", "both (CBO style double count)"), cm = c(0, 1, 0.5, 1), ce = c(0, 1, 0.5, 0))
grp <- c(UN = "UN", PUB = "PUB", EF1 = "EF1/EF2", EF2 = "EF1/EF2", EPO1 = "EPO1/EPO2", EPO2 = "EPO1/EPO2", ECD1 = "ECD1/ECD2", ECD2 = "ECD1/ECD2",
         S1 = "S1/S2/S12", S2 = "S1/S2/S12", S12 = "S1/S2/S12", SPO1 = "SPO*", SPO2 = "SPO*", SPO12 = "SPO*", mB = "mB/mS/mG", mS = "mB/mS/mG", mG = "mB/mS/mG",
         oB = "oB/oS/oG", oS = "oB/oS/oG", oG = "oB/oS/oG", SM1B = "SM1x", SM1S = "SM1x", SM1G = "SM1x", SM2B = "SM2x", SM2S = "SM2x", SM2G = "SM2x")[fm_alts]
gl <- unique(grp)
flows <- function(dP, Wm) {            # pro rata flow allocation within HIU (see p3_pubchild_tables.R); by_src sums to sum(dP * Wm)
  neg <- pmax(-dP, 0); pos <- pmax(dP, 0); T <- rowSums(pos); T[T == 0] <- NA
  dest <- rowSums(pos * Wm) / T; dest[is.na(dest)] <- 0
  list(total = sum(dP * Wm), by_src = colSums(neg * (dest - Wm)))
}
res <- list()
for (sc in c("perm_offers", "s3385_offers")) {
  kap <- if (sc == "perm_offers") prm$offer_kappa else prm$offer_kappa_temp
  e <- eo_scenario(S, F, prm, cl, enh, R0, kap, V0 = V0, h = h, phi_base = phi_base, b0 = b0)
  fac <- if (is.null(e$factors)) e$phi else e$factors
  dv <- eo_drop_vectors(e$holders, S, F)
  ev <- eval_both_offers(S, F, prm, enh, fac, V0, dv)
  say("%s: kappa %.3g, offers lost %.3fM, benchmark factor %.4f", sc, kap, e$passes[.N, offers_lost_m], tier_factor(fac)[["S"]])
  dP <- ev$fP - b$fP
  # headline (model convention) changes in modeled persons, as proj_modeled() / run_projection.R report them
  mb <- proj_modeled(b); ms <- proj_modeled(ev)
  # singles contribution (no D children exist among singles)
  sg_b <- b$s_enr; sg_s <- ev$s_enr
  dS_mcd <- sg_s[group == "MCD", predicted] - sg_b[group == "MCD", predicted]; dS_esi <- sg_s[group == "ESI", predicted] - sg_b[group == "ESI", predicted]
  dS_un <- sg_s[group == "UN", predicted] - sg_b[group == "UN", predicted]
  # families under each convention
  fam_row <- function(cm, ce) c(mcd = sum(dP * (tcW$MCD + cm * Dw)) / 1e6, esi = sum(dP * (tcW$ESI - ce * Dw)) / 1e6)
  conv_tab <- rbindlist(lapply(seq_len(nrow(conv)), function(i) {
    fr <- fam_row(conv$cm[i], conv$ce[i])
    data.table(scenario = sc, convention = conv$convention[i], d_medicaid_families = fr[["mcd"]], d_medicaid_singles = dS_mcd, d_medicaid_total = fr[["mcd"]] + dS_mcd,
               d_employer_families = fr[["esi"]], d_employer_singles = dS_esi, d_employer_total = fr[["esi"]] + dS_esi)
  }))
  chk <- c(mcd = (ms[["MCD"]] - mb[["MCD"]]), esi = (ms[["ESI"]] - mb[["ESI"]]), un = (ms[["UN"]] - mb[["UN"]]))
  cat(sprintf("%s: modeled change, run_projection convention: Medicaid %+.4f, employer %+.4f, uninsured %+.4f (M); from the conventions table (current): Medicaid %+.4f, employer %+.4f\n",
              sc, chk[["mcd"]], chk[["esi"]], chk[["un"]], conv_tab[1, d_medicaid_total], conv_tab[1, d_employer_total]))
  show(paste0(sc, ": Medicaid and employer change by convention (M persons, modeled)"), conv_tab); write_tab(conv_tab, paste0("conventions_", sc))
  # by source alternative, families, Medicaid: current count and D counted as Medicaid
  f0 <- flows(dP, tcW$MCD); f1 <- flows(dP, tcW$MCD + Dw)
  sg <- function(v) as.numeric(tapply(v, grp, sum)[gl]) / 1e6
  src <- data.table(scenario = sc, source_group = gl, gain_current = sg(f0$by_src), gain_D_as_MCD = sg(f1$by_src))
  src[, `:=`(artifact = gain_current - gain_D_as_MCD, pct_of_family_gain = round(100 * gain_current / sum(gain_current), 1))]
  show(paste0(sc, ": family Medicaid change by source alternative group (M); artifact = current minus D as Medicaid"), src[order(-gain_current)]); write_tab(src[order(-gain_current)], paste0("source_", sc))
  # ESI change by source (current count) to show where the employer loss of the D children sits
  g0 <- flows(dP, -tcW$ESI); g1 <- flows(dP, -(tcW$ESI - Dw))
  srce <- data.table(scenario = sc, source_group = gl, esi_change_current = -sg(g0$by_src), esi_change_D_as_MCD = -sg(g1$by_src))
  show(paste0(sc, ": family employer change by source alternative group (M)"), srce[order(esi_change_current)]); write_tab(srce[order(esi_change_current)], paste0("source_employer_", sc))
  res[[sc]] <- list(conv = conv_tab, src = src, offers_lost = e$passes[.N, offers_lost_m], factor = tier_factor(fac)[["S"]], chk = chk)
}

# ============================================================================================
# Base-year children (ages 0-18) under each convention against CBO 62539 Figure 7, 2026, ages 0-18
# ============================================================================================
tg <- fread(file.path(root, "targets/coverage_targets_long.csv"))[edition_pub == 62539 & age_group == "age_0_18" & period == "2026"]
cbo <- setNames(tg$value, tg$category); cat("\nCBO 62539 Figure 7, ages 0-18, 2026 (millions):", paste(names(cbo), round(cbo, 3), sep = " ", collapse = "; "), "\n")
kid_flags <- function(x) {            # observed adjusted flags -> persons (M) under the four conventions
  esi <- x$cov_esi_adj == 1; mcd <- x$cov_medicaid_adj == 1; dual <- esi & mcd; w <- x$wgt
  c(only_ESI = M(w * (esi & !mcd)), dual = M(w * dual), only_MCD = M(w * (mcd & !esi)), all = M(w))
}
k <- p[A_AGE <= 18]
o <- kid_flags(k)
cat(sprintf("Children 0-18 in the base file: %.2fM (CBO total population 0-18: %.3fM); ESI only %.2f, dual %.2f, Medicaid only %.2f\n", o[["all"]], cbo[["population_total"]], o[["only_ESI"]], o[["dual"]], o[["only_MCD"]]))
cvt <- function(esi_only, dual, mcd_only, label) {
  data.table(basis = label, convention = conv$convention,
             ESI_M = esi_only + dual * (1 - conv$ce), Medicaid_M = mcd_only + dual * conv$cm)
}
# model-predicted base for modeled children: members of families (expected type under the base choice probabilities), singles, plus held-constant children (observed flags)
kid <- mem$A_AGE <= 18
pe <- pm <- pd <- numeric(nrow(mem))
for (a in fm_alts) { cv <- fm_member_cover(mem, a); ty <- fm_member_type(a, cv); w <- b$fP[mem$h, a]; pe <- pe + w * (ty == "ESI"); pm <- pm + w * (ty == "MCD"); pd <- pd + w * (cv == "D") }
fam_esi <- M(mem$wgt[kid] * pe[kid]); fam_mcd <- M(mem$wgt[kid] * pm[kid]); fam_D <- M(mem$wgt[kid] * pd[kid])
sk <- S$d$A_AGE <= 18
sing_esi <- M(S$d$wgt[sk] * b$sP[sk, "ESI"]); sing_mcd <- M(S$d$wgt[sk] * b$sP[sk, "MCD"])
held <- rbind(F$fam$held_constant[A_AGE <= 18, .(wgt, cov_esi_adj, cov_medicaid_adj)], S$sg$held_constant[A_AGE <= 18, .(wgt, cov_esi_adj, cov_medicaid_adj)])
hk <- kid_flags(held)
mod_esi_cur <- fam_esi + sing_esi; mod_mcd_cur <- fam_mcd + sing_mcd      # model convention 1 (D as ESI), modeled children
cat(sprintf("Modeled children: families ESI %.2f (incl. D %.2f), Medicaid %.2f; singles ESI %.2f, Medicaid %.2f; held-constant children %.2fM (ESI only %.2f, dual %.2f, Medicaid only %.2f)\n",
            fam_esi, fam_D, fam_mcd, sing_esi, sing_mcd, hk[["all"]], hk[["only_ESI"]], hk[["dual"]], hk[["only_MCD"]]))
pred <- data.table(convention = conv$convention,
                   ESI_M = mod_esi_cur - conv$ce * fam_D + hk[["only_ESI"]] + hk[["dual"]] * (1 - conv$ce),
                   Medicaid_M = mod_mcd_cur + conv$cm * fam_D + hk[["only_MCD"]] + hk[["dual"]] * conv$cm)
obs <- cvt(o[["only_ESI"]], o[["dual"]], o[["only_MCD"]], "base-file adjusted flags (data)")
prd <- copy(pred); prd[, basis := "model-predicted base (modeled + held-constant)"]; setcolorder(prd, names(obs))
T <- rbind(obs, prd)
T[, `:=`(CBO_ESI_M = cbo[["employment_based"]], CBO_Medicaid_M = cbo[["medicaid_chip"]])]
T[, `:=`(ESI_minus_CBO = ESI_M - CBO_ESI_M, Medicaid_minus_CBO = Medicaid_M - CBO_Medicaid_M)]
show("Children 0-18, base year 2026: Medicaid and ESI totals by convention against CBO 62539 Figure 7 (ages 0-18, 2026), millions", T); write_tab(T, "base_children_conventions")
saveRDS(list(res = res, base = T, cbo = cbo), file.path(out_dir, sprintf("p3_dual_convention_%s.rds", stamp)))
say("done; total %.1f min", as.numeric(difftime(Sys.time(), t0, units = "mins")))
