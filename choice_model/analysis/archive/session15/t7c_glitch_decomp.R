# =============================================================================
# t7c_glitch_decomp.R  (session 15, task t7c; ANALYSIS ONLY, no defaults changed)
# Decompose the t3 family-glitch result (mode 1, static phi = 1, families only:
# singles are identical across the two rules) by member and HIU. Writes member-
# and HIU-level tables that t7c_glitch_report.R summarizes.
#
#   direction "fwd": baseline = glitch-calibrated families (mode 1), policy = the fix
#                    with the same shifters (the t3 headline).
#   direction "rev": baseline = glitch re-imposed on the FIX-calibrated families,
#                    policy = the fix (the t3 sensitivity, sign already "fix").
#
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/t7c_glitch_decomp.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
prog <- file.path(root, "choice_model/output/s15_t7c_progress.txt")
say <- function(...) { m <- sprintf("[%s] %s", format(Sys.time(), "%H:%M:%S"), sprintf(...)); cat(m, "\n"); cat(m, "\n", file = prog, append = TRUE) }
cat("", file = prog)

prm <- cm_params_from_env(); sched <- applicable_pct_schedules(); cl <- sched$current_law_2026
if (prm$family_glitch != "0") stop("Run with HISIM_FAMILY_GLITCH unset.")
p <- readRDS(cm_base_file_from_env(root)); plans <- build_plan_designs(p, prm)
prm_g <- prm; prm_g$family_glitch <- "1"

f_variant <- function(F, prm_x) {
  f <- F; f$fam <- F$fam; f$fam$hiu <- data.table::copy(F$fam$hiu); f$fam$mem <- data.table::copy(F$fam$mem)
  fm_ptc_eligibility(f$fam$hiu, f$fam$mem, prm_x); f
}

# Family-only evaluation at premium factor 1, as eval_both() does for families.
fam_eval <- function(F) {
  fp <- fm_premiums(F$fam, prm, cl, factor = 1)
  fA <- fm_availability(F$fam, prm, fp); fA[cbind(seq_len(nrow(fA)), F$oa$idx)] <- TRUE
  if (isTRUE(prm$off_dominance)) fA[fp$ptc > 0 & F$fam$hiu$n_on == F$fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
  fP <- F$probs(fm_base_utility(F$fam, prm, fp, F$mom) + F$cal$shift, fA)
  # credit of each alternative (annual $, factor 1), as ptc_total() in t3_family_glitch.R
  H <- nrow(fp$C); CR <- matrix(0, H, length(fm_alts), dimnames = list(NULL, fm_alts))
  for (t in c("B", "S", "G")) { a <- paste0("m", t); CR[, a] <- pmax(fp$gross1[, a] - fp$C[, a], 0) }
  for (k in 1:2) for (t in c("B", "S", "G")) {
    a <- paste0("SM", k, t); CR[, a] <- pmax(fp$gross1[, a] - (fp$C[, a] - fp$C[, paste0("S", k)]), 0) }
  list(fP = fP, fp = fp, CR = CR, A = fA)
}

# Member-level expected coverage-type probabilities: P(type t) = sum_j P[h, j] * 1(type of member under j == t).
mem_types <- function(F, fP) {
  mem <- F$fam$mem; h <- mem$h
  out <- lapply(stats::setNames(fm_types, fm_types), function(t) numeric(nrow(mem)))
  for (a in fm_alts) {
    ty <- fm_member_type(a, fm_member_cover(mem, a)); pj <- fP[h, a]
    for (t in fm_types) out[[t]] <- out[[t]] + pj * (ty == t)
  }
  out
}

decomp <- function(Fb, Fs, tag) {
  eb <- fam_eval(Fb); es <- fam_eval(Fs)
  tb <- mem_types(Fb, eb$fP); ts <- mem_types(Fs, es$fP)
  mem <- Fs$fam$mem; hiu <- Fs$fam$hiu; hb <- Fb$fam$hiu
  m <- mem[, .(h, wgt, A_AGE, pub, lawful, is_head, is_o1, is_o2, obs_type, on_plan, cov_esi_adj, cov_medicaid_adj, cov_marketplace_adj,
               cov_offmarket_adj, NOW_MRKS)]
  m[, `:=`(elig_b = Fb$fam$mem$ptc_elig_m, elig_s = Fs$fam$mem$ptc_elig_m, worker = is_o1 | is_o2)]
  m[, new_elig := elig_s & !elig_b]
  for (t in fm_types) { m[[paste0("b_", t)]] <- tb[[t]]; m[[paste0("s_", t)]] <- ts[[t]] }
  fw <- hiu$W / hiu$n_mod
  crb <- rowSums(eb$fP * eb$CR); crs <- rowSums(es$fP * es$CR)
  mkt <- c("mB", "mS", "mG", "SM1B", "SM1S", "SM1G", "SM2B", "SM2S", "SM2G")
  wind <- rowSums(eb$fP[, mkt] * (es$CR[, mkt] - eb$CR[, mkt]))        # credit gain to those already in a credit alternative
  newt <- rowSums((es$fP - eb$fP) * es$CR)                              # credit on people who change alternative
  grp <- c(UN = "UN", PUB = "PUB", EF1 = "ESI", EF2 = "ESI", EPO1 = "ESI", EPO2 = "ESI", ECD1 = "ESI", ECD2 = "ESI", S1 = "ESI_S", S2 = "ESI_S", S12 = "ESI_S",
           SPO1 = "ESI_S", SPO2 = "ESI_S", SPO12 = "ESI_S", mB = "MKT", mS = "MKT", mG = "MKT", oB = "OFF", oS = "OFF", oG = "OFF",
           SM1B = "SM", SM1S = "SM", SM1G = "SM", SM2B = "SM", SM2S = "SM", SM2G = "SM")
  gl <- sort(unique(grp))
  agg <- function(P) sapply(gl, function(g) rowSums(P[, names(grp)[grp == g], drop = FALSE]))
  Pb <- agg(eb$fP); Ps <- agg(es$fP)
  H <- data.table(h = seq_len(nrow(hiu)), hiu_id = hiu$hiu_id, W = hiu$W, n_mod = hiu$n_mod, fw = fw, n_pub = hiu$n_pub, n_kids = hiu$n_kids,
                  n_heads = mem[, sum(is_head), by = h]$V1, fpl_proj = hiu$fpl_proj, magi_proj = hiu$magi_proj, head_age = hiu$head_age,
                  offer1 = hiu$offer1, offer2 = hiu$offer2, ptc_reporter = hiu$ptc_reporter, split_ok = hiu$split_ok,
                  obs_alt = fm_alts[Fb$oa$idx], obs = hiu$obs, base_ptc = eb$fp$ptc, scen_ptc = es$fp$ptc,
                  n_elig_b = hb$n_ptc_elig, n_elig_s = hiu$n_ptc_elig, cr_b = crb, cr_s = crs, wind = wind, newt = newt,
                  income = hiu$income, base21 = hiu$base21, rate_elig_s = hiu$rate_elig, rate_elig_b = hb$rate_elig)
  for (g in gl) { H[[paste0("Pb_", g)]] <- Pb[, g]; H[[paste0("Ps_", g)]] <- Ps[, g] }
  # alternative-level shift for the top movers
  alt_shift <- data.table(alt = fm_alts, dW = colSums(fw * (es$fP - eb$fP)), W_b = colSums(fw * eb$fP), W_s = colSums(fw * es$fP))
  say("%s: HIU outlay base %.2f B, scen %.2f B, change %.2f B", tag, sum(fw * crb) / 1e9, sum(fw * crs) / 1e9, sum(fw * (crs - crb)) / 1e9)
  list(mem = m, hiu = H, alt = alt_shift)
}

say("setup families, glitch mode 1 (calibrated)")
F_g <- setup_families(p, prm_g, cl, plans)
F_f <- f_variant(F_g, prm)
res_fwd <- decomp(F_g, F_f, "fwd")
saveRDS(res_fwd, file.path(root, "choice_model/output/s15_t7c_decomp_fwd.rds"))
rm(F_g, F_f); gc(verbose = FALSE)
say("setup families, fix (calibrated), then glitch re-imposed")
F_fix <- setup_families(p, prm, cl, plans)
F_gr <- f_variant(F_fix, prm_g)
res_rev <- decomp(F_gr, F_fix, "rev")
saveRDS(res_rev, file.path(root, "choice_model/output/s15_t7c_decomp_rev.rds"))
say("done")
