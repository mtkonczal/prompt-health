# The table of noncitizens who lose the credit under P.L. 119-21 sec. 71301 matches the OHSS controls it is built from, by country and age.
# Needs the raw OHSS files; skipped without them, or without the packages that read them.
suppressPackageStartupMessages(library(data.table))
if (!dir.exists("data/raw/legal_status")) { cat("skipped: no OHSS files\n"); quit(save = "no") }
if (!requireNamespace("xml2", quietly = TRUE) || !requireNamespace("readxl", quietly = TRUE)) { cat("skipped: needs the xml2 and readxl packages\n"); quit(save = "no") }
f <- "choice_model/data/pl119_71301_cell_shares.csv"; saved <- fread(f); keep <- tempfile(); invisible(file.copy(f, keep))
code <- readLines("choice_model/data_build/pl119_71301_shares.R"); new_file <- tempfile(fileext = ".csv")
hit <- grepl(f, code, fixed = TRUE) & !startsWith(code, "#"); stopifnot(sum(hit) == 1)
code[hit] <- sub(f, new_file, code[hit], fixed = TRUE); invisible(capture.output(eval(parse(text = code), new.env())))
new <- fread(new_file); stopifnot(tools::md5sum(f) == tools::md5sum(keep), identical(saved[, .(country, age)], new[, .(country, age)]),
  max(abs(saved$count_all - new$count_all)) < 1, max(abs(saved$count_barred - new$count_barred)) < 1, max(abs(saved$share_barred - new$share_barred)) < 1e-6)
cat("PASS: the immigrant credit shares match the OHSS controls\n")
