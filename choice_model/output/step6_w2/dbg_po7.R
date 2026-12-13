suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
cfgL <- "choice_model/config/v02_literature.R"
prmN <- cm_params_from_config(cfgL); prmS <- cm_params_from_config(cfgL, po_employer_access = "small_group")
people <- readRDS(cm_base_file(file = prmN$base_file)); cl <- applicable_pct_schedules()$current_law_2026
bc <- calibrate_baseline(people, prmN, cl); bcS <- bc; bcS$prm <- prmS
cap <- NULL; real_solve <- solve_premiums
solve_premiums <- function(...) { fr <- parent.frame(); cap <<- mget(c("wb_nh", "gain", "kappa", "phi_base", "sched_base"), envir = fr); stop("captured", call. = FALSE) }
msg <- tryCatch({ score_policy(bcS, list(label = "po_eo", sched_scen = cl, offers = list(mode = "perm"), po = po_config())); "" }, error = function(e) conditionMessage(e))
print(msg); gP <- cap$gain; gb <- gP$base
print(c(!is.null(gP$S$po), !is.null(gb), is.null(gb$S$po), is.null(gb$F$po), identical(gb$nh, gP$nh)))
print(traceback())
