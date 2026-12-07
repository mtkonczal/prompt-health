# Reviewer2 ruling 11: `acs_size_test.R` before its first run

2026-12-07. Read the script against the decisions and expectations at `217b7dd` and ruling 10, `acs_age_test.R`, `model_size_side.csv`, `acs_a2_decomp.csv`, the CMS workbook, `references/MANIFEST.md`, the 2019 and 2022 `download_info.txt`, the 2022 CSV header and the 2022 data dictionary. No R run, no ACS 2022 value read.

**APPROVE WITH CHANGES.** The statistic, the rule and the variances match the protocol. I traced every call path once and found no runtime error. Two must-fixes: one would drop a registered label, and one is a missing guard that matters because 2022 can be opened only once.

## Checked and correct

- **S rule** (lines 277-282, 290-297): D_k = m - k a with Var = SE_m^2 + k^2 SE_a^2 for k in 1:3, z = qnorm(0.95), pass uses `>=`/`<=`, fail high and fail low are strict, and verdicts are mutually exclusive while dR_model > 0. The k = 2 reading uses D_2.
- **Fieller** (284-289): A = a^2 - z^2 sa^2, B = -2ma, C = m^2 - z^2 sm^2. Bounded iff A > 0, and then disc = 4z^2(sm^2 A + m^2 sa^2) > 0. The ratio is reported only when a > 0.
- **Standardization**: w(c) = model cell `P_share` (sums to 1, guarded); 50-64 weights renormalized within the band (128). The guards at 132-138 show that the model's band d_rate equals the cell d_rates at those weights, so both sides of the band test use the same age mix. Cell bounds match the model's 13 cells.
- **indep_se** (244-252): year-1 replicates against the year-0 full sample, plus the reverse, 4/80 each, summed. Row 1 = `PWGTP`, rows 2:81 = replicates. `setNames` covers the `rowSums` name drop. `stats_own` draws its weights from the year-0 replicate, which is correct.
- **Capture** (361-379): under 65, all incomes including `pov_bin` 9, CMS fixed, `measurement_limited` = hi90 < 0.5, c_L = min(1, lo90), adjusted contrast and variance as registered, and c_L <= 0 does not survive.
- **CMS cell**: 9,810,613 (2019, TOTAL/"All") and 13,477,029 (2022, TOTAL/"HC.gov & SBM") are the national "Total Enrollment" rows. The Methodology sheet defines that column as average monthly effectuated enrollment. The 51 state rows sum exactly to each total, and the file md5 matches MANIFEST line 227.
- **Guards and order**: model CSV tracked, unchanged at HEAD, and md5 `f71510b2...`. d_rate_pp at 400% equals 2.22194961708543. Only `pov_bin`, `dp_only` and age cells enter the 2019 cell guard (rate0 and P0 at 1e-9), which runs at 336-337, before `load_year(Y1)` at 345. The zip SHA is verified inside `process_year` before any read. The 2022 header has every column in `NEED`, and the dictionary codes (`POVPIP` blank/0-501, `HINS` 1/2, `AGEP` 0-99, `PWGTP` >= 1) match the guards. Results for 2022 are written at 449, before 2023 and 2024 are opened at 467.
- **Coverage of the protocol**: primary, 50-64, nodrop (overall and 50-64), 350/450, bound, own 2019 age mix, raw, marketplace only, k = 2, bands, proportional change, rate levels, capture (primary and bound), disclosed 2023 and 2024: all present.
- **Runtime**: no `..var` in `i` (`..WCOLS`/`..RUN_COLS` are in `j`). No `data.table(key=)`. One-row tables are read with `$`. Every object is defined before use. `readxl` and `digest` are installed.

## Findings

1. **must-fix. "Measurement-limited" is dropped unless the verdict is fail high** (lines 383-388). The decisions file attaches this label to the S verdict whatever the verdict is. Replace lines 383-388 with:
   `vk <- P$verdict_k3; fh <- vk == "fail_high"`
   `q <- c(if (fh && B50$verdict_k3 != "fail_high") "vintage-sensitive", if (isTRUE(cp$measurement_limited)) "measurement-limited", if (fh && !isTRUE(cp$adj_survives)) "capture-sensitive")`
   `final_lab <- if (length(q)) paste0(sub("_", " ", vk), ", ", paste(q, collapse = ", ")) else if (fh) "fail high, supports H2" else sub("_", " ", vk)`
2. **must-fix. Nothing checks that the script itself is committed** (after line 113). The protocol says "committed before it runs", and the 2022 data can be opened only once. Add:
   `SCRIPT <- "choice_model/analysis/acs_size_test.R"`
   `guard("script_tracked", system2("git", c("ls-files", "--error-unmatch", SCRIPT), stdout = FALSE, stderr = FALSE) == 0L, SCRIPT)`
   `guard("script_unchanged_at_HEAD", system2("git", c("diff", "--quiet", "HEAD", "--", SCRIPT)) == 0L, SCRIPT)`
3. **optional. The 2022 SHA lives only in an untracked file** (lines 148-158). `687a9777...` sits only in the untracked `download_info.txt`. Pin both the 2019 and 2022 SHA-256 values as constants in the script, and also guard that `recorded_sha(y)` equals the constant.
4. **optional. The 2022-only endpoint file is overwritten** (line 473). The second `write_all` replaces it with the version that includes 2023 and 2024. Before line 465, also write `size_endpoint_2022_primary.csv`.
5. **optional. The disclosed years lack a sensitivity and a cross-check** (466-471). Add the nodrop rows. Then print, without stopping the run, 2019 to 2023 at model weights next to the seen figures in the decisions file (about +0.158 points, ratio about 14, and +0.50 in 50-64). This checks the code against values already seen.
6. **optional. Unused objects.** `y1c` (348) and the `extra` argument of `ep_row` (349) are never used; delete them.
