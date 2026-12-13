suppressPackageStartupMessages(library(data.table)); setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
config <- "choice_model/config/v02_literature.R"; cl26 <- applicable_pct_schedules()$current_law_2026
pc <- cm_params_from_config(config); bf <- cm_base_file(file = pc$base_file)
bc <- calibrate_baseline(readRDS(bf), pc, cl26, p_file = bf)
for (dz in c("ffs_bare", "ffs_medigap", "ma_integrated")) cat(sprintf("AV %s %.4f\n", dz, mbi_av_5564(bc, cm_params_from_config(config, mbi_on = TRUE, mbi_design = dz))))
