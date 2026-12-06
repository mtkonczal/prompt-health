# Noise prereg addendum 1 items 3-4: paired differences, noise floor, rule labels. Reads arm rds and stats_long only.
suppressMessages(library(data.table))
getd <- function(dir) { rows <- list()
  for (f in list.files(dir, "^arm_.*[.]rds$", full.names = TRUE)) { r <- readRDS(f); id <- sub("^arm_(.*)_(OFF|A)[.]rds$", "\\1", basename(f)); ecd <- sub("^arm_.*_(OFF|A)[.]rds$", "\\1", basename(f))
    m <- r$scored$ledger$medicaid$change_B; g <- r$fmap_grid; fed <- m + g$P2[g$chip == "a"]
    rows[[length(rows)+1]] <- data.table(arm = id, ecd = ecd, stat = "fed_a_B", value = fed) }
  sl <- fread(file.path(dir, "stats_long.csv")); x <- sl[pop == "new_children" & stat %in% c("d_UN","d_ESI","d_dual","d_MCD") & convention == "esi_priority", .(arm, ecd, stat, value)]
  rbind(rbindlist(rows), x) }
dirs <- c(v4 = Sys.glob("choice_model/output/p5_medikids_stage1_batch_742c6a4_*")[1], v5a = Sys.glob("choice_model/output/p5_medikids_stage1_v5a_batch_64abbb5_*")[1])
seed <- list("s506" = c(p = "v4", h = "v5a")); all <- list()
all[["s506p"]] <- cbind(getd(dirs["v4"]), seedtag = "s506", mode = "p"); all[["s506h"]] <- cbind(getd(dirs["v5a"]), seedtag = "s506", mode = "h")
for (s in c("s507","s508","s509")) for (m in c("p","h")) all[[paste0(s,m)]] <- cbind(getd(Sys.glob(paste0("choice_model/output/p5_medikids_noise_", s, m, "_batch_*"))[1]), seedtag = s, mode = m)
A <- rbindlist(all); A <- A[arm %in% c("P","M-N","M-D")]
A <- A[!(arm == "M-N" & ecd == "A")]; A <- unique(A)
stopifnot(!anyDuplicated(A[, .(arm, ecd, stat, seedtag, mode)]))
w <- merge(A[mode == "p", .(arm, ecd, stat, seedtag, p = value)], A[mode == "h", .(arm, ecd, stat, seedtag, h = value)], by = c("arm","ecd","stat","seedtag")); w[, d := h - p]
summ <- function(seeds) { z <- w[seedtag %in% seeds, .(n = .N, mean_d = mean(d), sd_d = sd(d), se = sd(d)/sqrt(.N), all_same_sign = all(d > 0) | all(d < 0), N_person_sd = sd(p), mean_p = mean(p)), by = .(arm, ecd, stat)]
  z[, label := fifelse(abs(mean_d) >= qt(.975, n-1)*se & all_same_sign, "distinguishable", fifelse(abs(mean_d) >= 2*se | !all_same_sign & abs(mean_d) >= 2*se, "suggestive", "no detectable effect"))]
  z[, materiality := abs(mean_d)/N_person_sd]; z[] }
options(width = 220, datatable.print.nrows = 100)
cat("== all four pairs\n"); print(summ(c("s506","s507","s508","s509")), digits = 3)
cat("\n== three new seeds only\n"); print(summ(c("s507","s508","s509")), digits = 3)
cat("\n== per-seed paired differences, P OFF/A fed_a_B and d_dual\n"); print(w[arm == "P" & stat %in% c("fed_a_B","d_dual") , .(ecd, stat, seedtag, p = round(p,2), h = round(h,2), d = round(d,2))][order(stat, ecd, seedtag)])
fwrite(w, "choice_model/output/p5_medikids_v5a_noise_paired_2026-12-01.csv")
