# t6: plan AVs on our population and the generosity multiplier m, at a given spend_scale.
# HISIM_GENEROSITY=1 HISIM_SPEND_SCALE=1 Rscript choice_model/analysis/t6_av_profile.R
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
root <- normalizePath("."); for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
prm <- cm_params_from_env(); p <- readRDS(cm_base_file_from_env(root)); plans <- build_plan_designs(p, prm)
cat(sprintf("spend_scale %.4f, generosity %s, eps %.2f\n", prm$spend_scale, prm$generosity, prm$gen_eps))
print(plans[, lapply(.SD, function(x) if (is.numeric(x)) round(x, 3) else x)])
fwrite(plans, sprintf("choice_model/output/s15_t6_av_profile_ss%.3f.csv", prm$spend_scale))
