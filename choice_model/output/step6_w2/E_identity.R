# Wave 2 item E (Debate 1 check): proj_inputs() for the 2027 L reference, Wave 2 code against the committed HEAD code. Identity only; no outcome.
setwd("/Users/mtkonczal/Documents/GitHub/prompt-health")
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
old <- new.env(); tf <- tempfile(fileext = ".R")
system2("git", c("show", "HEAD:choice_model/R/13_projection.R"), stdout = tf); sys.source(tf, envir = old)
prm <- cm_params_from_config("choice_model/config/v02_literature.R")
root <- normalizePath("."); sch <- applicable_pct_schedules(); ix <- proj_indices(root); pop <- proj_pop_ratios(root)
p26 <- readRDS(cm_base_file(file = prm$base_file)); setDT(p26)
for (yr in c(2027L, 2030L)) {
  a <- proj_inputs(p26, prm, sch, ix[year == yr], pop); b <- old$proj_inputs(p26, prm, sch, ix[year == yr], pop)
  cat(sprintf("%d: proj_inputs identical (Wave 2 vs HEAD): p %s, prm %s, sched %s\n", yr, identical(a$p, b$p), identical(a$prm, b$prm), identical(a$sched, b$sched)))
  rm(a, b); invisible(gc())
}
cat(sprintf("p2_gain_base on L for a schedule-only scenario (same world, no plan) is NULL (eo_scenario uses the scenario universe, as before): %s\n",
            is.null(p2_gain_base(list(nh = data.table()), list(prm = prm), TRUE, FALSE))))
