suppressPackageStartupMessages(library(data.table)); setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
config <- "choice_model/config/v02_literature.R"; cl26 <- applicable_pct_schedules()$current_law_2026
pc <- cm_params_from_config(config); bf <- cm_base_file(file = pc$base_file)
bc <- calibrate_baseline(readRDS(bf), pc, cl26, p_file = bf)
saveRDS(bc, "/private/tmp/claude-501/s/329958064705/scratchpad/g3/bcL.rds", compress = FALSE)
B <- mbi_setup(bc, cm_params_from_config(config, mbi_on = TRUE), cl26); MF <- B$MF; kk <- MF$kk
pl <- function(x) bc$plans[plan == x]; esi <- pl("ESI")
for (a in c("UN", "PUB", "S1", "S12")) { O1 <- mbi_fm_O(MF$sub, fm_member_cover(MF$sub$mem, a), esi, pc, esi, MF$Omc); O2 <- bc$F$mom[[a]]$O[kk, , drop = FALSE]
  cat(a, dim(O1), dim(O2), max(abs(O1 - O2)), sum(O1 != O2), identical(O1, O2), "\n") }
O1 <- mbi_fm_O(MF$sub, fm_member_cover(MF$sub$mem, "mS"), pl("B"), pc, NULL, MF$Omc); O2 <- bc$F$mom$mB$O[kk, ]
cat("mB", max(abs(O1 - O2)), "\n")
x <- fm_oop_moments(MF$sub, fm_member_cover(MF$sub$mem, "UN"), esi, pc, esi); cat("fm on sub UN", max(abs(x$O - bc$F$mom$UN$O[kk,])), "\n")
