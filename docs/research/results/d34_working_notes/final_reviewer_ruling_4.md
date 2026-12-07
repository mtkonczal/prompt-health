# Final Reviewer ruling 4: D34 CMS PY2024 stock test pre-registration

**Verdict: approve-with-changes.**

The provenance check, primary endpoints (P1-P3), ±5 pp margins, and descriptive treatment of cross-vintage dollars align with Ruling 3. Make these seven changes before committing and inspecting PY2022-2024 CMS values.

## Required changes

1. **Fix P1 Manski bounds (missing lower bound and joint `Age_GE65` formula).** Excluding `FPL_OTHR` is an interior point, not a lower bound: assigning `FPL_OTHR` below 400% lowers the high-income share. Let $H = \text{FPL\_400\_500} + \text{FPL\_GT500}$, $R =$ sum of the eight disjoint reported FPL bands, $O = \text{FPL\_OTHR}$, and $A = \text{Age\_GE65}$. Keep $H/R$ as the point estimate, and set the joint under-65 feasible interval to $[\max(0, H - A) / (R + O - A),\; \min(H + O, R + O - A) / (R + O - A)]$.
2. **Fix P3 interval formula and `NR` handling.** "Handled as in P1" is ambiguous for $B_{hi}/(B_{hi}+S_{hi}+G_{hi})$. Specify exact Manski bounds: upper bound allocates bronze `FPL_OTHR` to $B_{hi}$ and zero S/G `FPL_OTHR` to high income; lower bound does the reverse. Bound PY2024's three `NR` cells in `FPL_OTHR` (`cms_effectuated_inventory.md`) using $[0,\, 1 - \text{sum of reported shares}]$, and either include metal-row `Age_GE65` in the P3 interval or explicitly pre-register omitting it as a limitation.
3. **Align the 400% boundary.** Both drafts say "at or above 400%" and cite 4.03M, but `cms_stock_compare_model.R` uses right-closed intervals (`f <= 400` in `FPL_300_400`, matching CMS PUF `>400%`). Align both drafts to strictly `>400%` (handling exact 400% per Ruling 3) and note the ~0.001M boundary mass.
4. **Record yearly comparability shifters (Ruling 3, item 1).** Briefly note PY2022-2024 Medicaid unwinding, state Medicaid/BHP/platform changes, and CT/MN/NY `FPL_OTHR` definitions.
5. **Specify geography, sign, and PY2022-2023 `NR` rules.** State 50 states plus DC (no territories or `Total` row double-counting), define discrepancy sign (`model - CMS`), and state how PY2022-2023 `NR` metal rows (9 and 10 rows) are handled in replications.
6. **Complete secondary credit reporting (Ruling 3, item 4).** Add recipient share and monthly APTC per all enrollees (retaining zeros), and note eligible vs. elected APTC, SBE state-subsidy exclusion, and mixed-family `pos_people` in `cms_stock_compare_model.R`.
7. **Align output paths.** `decisions.md` cites `cms_test/model_side.csv`, while `cms_stock_compare_model.R` defaults to `cms_stock_compare/` and writes six `model_scen_*.csv` files. Match the documented paths and filenames to the script.
