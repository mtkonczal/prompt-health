# t8c: profile the segment calibration (glitch mode 1 base, HISIM_FAM_SEGMENT=1), trace every 50 iterations
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
prm <- cm_params_from_env(); sched <- applicable_pct_schedules(); cl <- sched$current_law_2026
prm$family_glitch <- Sys.getenv("T8C_RULE", "1")
p <- readRDS(cm_base_file_from_env(root)); plans <- build_plan_designs(p, prm)
t0 <- Sys.time()
fam <- build_families(p, prm); mom <- fm_all_moments(fam, plans, prm); tc <- fm_type_counts(fam)
prem0 <- fm_premiums(fam, prm, cl); V0 <- fm_base_utility(fam, prm, prem0, mom); A0 <- fm_availability(fam, prm, prem0)
pf <- prem0; pf$C[] <- 0
oa <- fm_observed_alt(fam, A0, fm_availability(fam, prm, pf)); A0 <- oa$A
alpha <- fm_alpha(fam, A0); probs <- function(V, A) gnl_probs(V, A, alpha, prm$mu_family, prm$beta)
cat("setup", format(Sys.time() - t0), "\n")
t1 <- Sys.time()
cal <- calibrate_member_shifters(fam, V0, A0, tc, probs, prm, obs_idx = oa$idx, verbose = TRUE, maxit = as.integer(Sys.getenv("T8C_MAXIT", "1500")), trace_every = 50L)
cat("calibration", format(Sys.time() - t1), "iterations", cal$iterations, "\n"); print(cal$segment$d)
