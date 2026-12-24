# test_medicare_buyin_rules.R: actuarial value of the Medicare buy-in.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_medicare_buyin_rules.R
source("choice_model/tests/helpers.R")

# ---- Covered-benefit MBI AV vs mixed AV ----
prm_mbi_mix <- simple_params(mbi_on = TRUE, mbi_design = "ma_integrated", mbi_av_basis = "mixed")
prm_mbi_cov <- simple_params(mbi_on = TRUE, mbi_design = "ma_integrated", mbi_av_basis = "covered")
shares <- mbi_shares()
S_mat <- matrix(seq(500, 16000, length.out = 16), nrow = 1L)
P_mat <- matrix(rep(1 / 16, 16), nrow = 1L)
mc <- oop_medicare(mbi_split(S_mat, shares), prm_mbi_cov)
av_mix <- mbi_av(P_mat, S_mat, 1, shares, prm_mbi_mix)
av_cov <- mbi_av(P_mat, S_mat, 1, shares, prm_mbi_cov)
ok(abs(av_mix - (1 - sum(P_mat * mc$oop) / sum(P_mat * S_mat))) < 1e-12 &&
   abs(av_cov - (1 - sum(P_mat * mc$covered_oop) / sum(P_mat * mc$covered_spend))) < 1e-12 &&
   av_cov != av_mix && av_cov > 0 && av_cov < 1,
   sprintf("mbi_av covered (%.4f) vs mixed (%.4f) match exact formulas and differ as expected", av_cov, av_mix))
