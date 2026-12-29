# The 2027 forecasts were saved before the year began and never change (AGENTS.md, rule 5). MD5 is enough to catch an edit, and needs no package.
source("choice_model/tests/helpers.R")
saved <- c("prospective_2027_forecasts.csv" = "6314d7991e53e01c50881133792ea4d6", "prospective_2027_forecasts_A.csv" = "d4e8c8ed599a4e82670cebf00d955d53", "prospective_2027_forecasts_addendum1.csv" = "81c1fe21efbd5e65f65032a317155d28")
f <- file.path("results/forecasts_2027", names(saved))
ok(all(file.exists(f)), "all three forecast files are here")
ok(identical(unname(tools::md5sum(f)), unname(saved)), "the 2027 forecasts are unchanged")
ok(setequal(list.files("results/forecasts_2027", pattern = "[.]csv$"), names(saved)), "no forecast file was added")
