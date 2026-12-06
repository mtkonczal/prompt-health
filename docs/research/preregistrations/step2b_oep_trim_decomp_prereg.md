# Step 2b: Decomposing the OEP-Trim Effect (`A3` -> `A4`) (PRE-REGISTRATION, D28; 2026-12-06)

Status: written and committed BEFORE any decomposition arm is solved, any hybrid or `v5_trim150250` base file is built, and any calibrated object is read. Results go in `docs/research/results/step2b_oep_trim_decomp_results.md`. Later changes go in dated addenda below the line at the end; this text is not rewritten.

Team: Conductor (lead, writes this file and the memo), Programmer (only agent that runs R), Reviewer (read-only healthcare microsimulation economist). The Reviewer's independent prior was written before this file and is folded in below; where we differ, both views are stated.

## 1. The gap to explain

From `results/step2_v5_p4_2026-12/step2_d34_scorecard.csv` (permanent ePTC, CY2026, `p4`), `A3_v5notrim_p4 -> A4_v5_p4`:

| Metric | `A3` | `A4` | Gap |
|---|---:|---:|---:|
| Offers lost | 2.73M | 4.00M | +1.27M |
| 400%+ entrants (annual FPL) | 2.57M | 3.29M | +0.73M |
| <400% entrants (annual FPL) | 3.63M | 4.34M | +0.71M |
| dESI | -3.65M | -5.01M | -1.36M |
| dMKT | +6.20M | +7.64M | +1.44M |
| dUN | -2.90M | -3.08M | -0.18M |
| dPTC | $46.50B | $54.69B | +$8.19B |

Two facts from the code frame the reading:

1. `fpl400_decomp()` in `choice_model/analysis/run_step2_d34_diagnostic.R` splits entrants on **annual** FPL, which is identical in `v5_notrim` and `v5`. The `+0.73M` is therefore a behavioral response by people with annual income above 400% FPL, not a relabeling of enrollees into a higher band.
2. `dMKT +1.44M` is matched by `dESI -1.36M`, so almost all extra entrants are ESI leavers. A channel that does not move ESI can explain little of the entrant gap.

## 2. Channels and mechanisms

The OEP trim (`oep_100_150_target = 0.30`) scales the CMS 100-150% FPL marketplace income targets by `alpha = 0.4965` and renormalizes, so every other band (below 100% and 400%+ included) rises about `1.30x` (`base_file/R/11_marketplace_adjust.R:117-127`). Those targets enter twice: Step A (which off-marketplace reporters are relabeled marketplace, `:182`) and Step B (the quantile map that sets each enrollee's `fpl_proj_mkt`).

1. **Shifter channel.** Under `cells_on_proj_income = TRUE`, projected income sets the calibration cell (`03_singles_data.R:172`, `07_family_data.R:122`). About 2.3M enrollees move out of the 100-138% cells into 138-250%, 250-400% and 400%+ cells. They carry low annual income but face lower current-law credits at their new projected income, so calibration must raise the marketplace shifters in those cells to rationalize their choice. ESI holders sit in those cells by annual income. A higher shifter raises the probability of marketplace choice in the no-offer state and so the ePTC welfare gain `dW`; `p4`'s `firm_avg` mixing pools it into `dWbar` by coworker cell, and `d = 1 - plogis(qlogis(P0) + kappa * dWbar) / P0` turns it into more drops, which then raise ESI-leaver entry and their credits.
2. **Stayer windfall.** For an enrollee with a positive credit in both states, dPTC equals the change in required contribution, which per coded 2026 schedules rises with FPL to about 300% (about 2.1 points of income at 100-133%, about 4.2-4.4 points at 150-300%). Moving base enrollees up the income scale raises infra-marginal dPTC. Zero effect on offers.
3. **Mixed households.** A holder HIU takes `fpl_proj_mkt` from any marketplace member (`07_family_data.R:93`), changing its own no-offer credit and cell. Drops depend on the coworker-cell average, so this is diluted.
4. **CSR load and `R0`** (`0.315 -> 0.284`; `1.044 -> 1.027`). A lower silver load and `R0` lower the benchmark by roughly 3%-4%, cutting credits for entrants and dropped workers. Opposite sign. Not presumed second order.
5. **Observed-choice relabel at calibration** (found by the Programmer). `off_dominance` relabels observed off-marketplace units as marketplace when they qualify for a credit on projected income (`03_singles_data.R` about line 160, and in the family evaluation, `11_employer_offers.R:152`), so the trim changes observed choices as well as cells. Relabels are counted for singles and families. `cells_on_proj_income = FALSE` does not remove it.
6. **Step A composition** (found by the Reviewer). The trimmed targets also change which off-marketplace reporters Step A relabels (marketplace `16.609M -> 16.632M`, off-marketplace `3.222M -> 3.199M`), so the enrollee set differs, not only `fpl_proj_mkt`.
7. **Direct entry** (Reviewer). Higher 250%+ shifters also raise entry by uninsured and off-marketplace people with high annual income; the lower 100-138% shifter cuts low-income direct entry. Net small (`dUN` gap only `-0.18M`).

## 3. Runs and reads

All arms: CY2026, permanent ePTC (`applicable_pct_schedules()$enhanced`), `cm_params("p4", ...)`, one R process, thread-pinned. No parameter is refit.

| ID | Base file | Override | Isolates |
|---|---|---|---|
| `A3`, `A4` | `v5_notrim`, `v5` | none (rescored, to extract reads) | Reproduce the scorecard; extract shifters, `dWbar`, holders |
| `D1`, `D2` | `v5_notrim`, `v5` | `offer_kappa = 0` (also zeroes `p4` two-way gains; `offer_kappa_temp` unused in perm) | Removes the offer channel; what remains is windfall + direct entry + CSR |
| `D3`, `D4` | `v5_notrim`, `v5` | `cells_on_proj_income = FALSE` | Cell reassignment. Does NOT fully isolate shifters: credits still use `fpl_proj`, and channel 5 stays |
| `D5a` (`H_B`) | untrimmed Step A + trimmed Step B | none | Projected-income map alone |
| `D5b` (`H_A`) | trimmed Step A + untrimmed Step B | none | Relabel composition alone |
| `A4'` | `v5_trim150250` | none | Reallocation rule: trimmed mass goes to 150-250% only |

**Reads (from `A3` / `A4`, no extra solves):** calibrated marketplace shifters by cell (singles `S$cal`, families `F$cal$delta`); holder `dWbar` and offers lost by annual FPL band and coworker cell; weighted count of mixed-household holders (holder HIUs with non-NA `fpl_proj_mkt`) and their `fpl_proj` change; count of `off_dominance` relabels per arm, singles and families. Small extract tables are saved under `choice_model/output/` (gitignored); curated tables go to `results/step2b_oep_trim_decomp_2026-12/`.

**D5 construction.** A label-difference check between `v5` and `v5_notrim` runs first. If no person's marketplace label or `fpl_proj_mkt` NA status differs, `D5a` is a literal `pid` swap of `fpl_proj_mkt` (with `mkt_sub_adj` recomputed) and `D5b` is dropped. Otherwise both hybrids are built from a copy of `adjust_marketplace()` that takes separate Step A and Step B targets, run on the pre-marketplace input reconstructed from `v5_notrim` (undoing the saved `mkt_relabeled` and `mkt_unlawful_to_off` flags). The copy is validated first: untrimmed/untrimmed must reproduce `v5_notrim` and trimmed/trimmed must reproduce `v5`, `identical()` on every column. If validation fails, D5 is reported as not run rather than approximated. `build_v5.R` is not edited; the build script is committed under `choice_model/analysis/`.

**D6 construction (new default-OFF option).** `cms_marketplace_targets()` and `adjust_marketplace()` in `base_file/R/11_marketplace_adjust.R` gain `oep_trim_realloc = c("proportional", "150_250")`, default `"proportional"` (the existing code, untouched). Under `"150_250"`, a pooled `alpha2` holds the 100-150% share at `0.30` as in `v5`, and within each state group the removed mass goes to the 150-200% and 200-250% bands pro rata. All other bands (below 100% and 250%+) keep their raw counts; note the proportional rule also inflates below-100% by about `1.30x`. Checks: rebuilding `v5` with the default is `identical()` to the saved file; a new unit test (default equals a call without the argument; `"150_250"` preserves group totals and 250%+ and below-100% counts) is added to `run_gates.sh`. This is a base-file argument, not a `cm_params()` field. `base_file/R/06_taxes_eligibility.R` is not touched. Full gates run under `LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8` before commit.

## 4. Predicted shares of the `A3 -> A4` gap

Point estimates with ranges. Lead and Reviewer agree on signs and ordering; the lead's points are shown, the Reviewer's where they differ. Shares need not sum to 100% (interactions and the two-pass premium feedback `dphi` are a residual).

| Channel | Offers lost (+1.27M) | 400%+ entrants (+0.73M) | dPTC (+$8.19B) |
|---|---:|---:|---:|
| 1. Shifter (incl. drop-driven entry and credits) | 80% (65-95) | 75% (60-90) | 60%, $4.9B ($4.0B-$6.5B); Reviewer 67% |
| 2. Stayer windfall | 0% | 0% | 28%, $2.3B ($1.5B-$3.2B) |
| 3. Mixed households | 3% (0-8) | 2% (0-5) | 1% ($0-$0.3B) |
| 4. CSR load / `R0` | -8% (-15 to -2) | -5% (-10 to -1) | -15%, -$1.2B (-$2.5B to -$0.5B) |
| 5. Observed-choice relabel | 10% (0-25) | 5% (0-15) | 5% ($0-$1.0B) |
| 6. Step A composition | 3% (0-15) | 3% (0-8) | 2% (+/-$0.3B) |
| 7. Direct entry | n/a | 15% (5-25) | 10%, $0.8B ($0.3B-$1.5B) |

The lead gives channel 5 more weight than the Reviewer (who did not size it separately) because it acts on the same cells as channel 1 and survives `D3/D4`.

## 5. Run-level predictions (the testable form of section 4)

1. **`A3`, `A4` rescored** reproduce the Step 2 scorecard to the reported precision (same seed, same code). Any difference is a reproducibility failure and stops the analysis.
2. **Shifter read.** The marketplace shifter rises in `f_250_400` and `f_gt400` (singles and families) by at least `0.15` utility-index units, more in the oldest age band and more for families; the `f_100_138` shifter falls. If the 250%+ shifters rise by less than `0.15`, channel 1 is overstated.
3. **`dWbar` read.** Mean holder `|dWbar|` in coworker cells rises roughly 25%-40% from `A3` to `A4`; offers lost rise in every annual FPL band, most in 250%+.
4. **Mixed households.** Holder HIUs with non-NA `fpl_proj_mkt` are 1%-3% of weighted holders.
5. **`D1/D2` (`kappa = 0`).** Offers lost 0 in both. Remaining gap: `dESI` -0.05M to -0.15M, 400%+ entrants +0.05M to +0.20M, dPTC +$1.5B to +$3.5B. A dPTC gap above $4B means the windfall or CSR reading is wrong.
6. **`D3/D4` (`cells_on_proj_income = FALSE`).** Residual offers gap +0.15M to +0.40M; 400%+ entrants +0.10M to +0.25M; dPTC +$2.5B to +$4.5B.
7. **`D5a` (Step B only)** reproduces at least 85% of all three gaps; **`D5b` (Step A only)** at most 15%.
8. **`A4'` (realloc to 150-250%).** Relative to `A3`: offers lost +0.05M to +0.35M, 400%+ entrants +0.00M to +0.15M, dPTC +$1.5B to +$3.0B (mostly windfall, since 150-250% is near the top of the gain schedule). The below-150% base share falls by the same 13 points as `v5`. `A4'` differs from `v5` on two margins (where the trimmed mass goes, and below-100% kept at raw counts rather than `1.30x`), so `A4'` is read against `A3`; `A4` vs. `A4'` is not a clean test of the reallocation rule alone.

**What would surprise us:** `A4'` reproducing more than half of `A4`'s offers gap (then something reads `fpl_proj` outside the cell definition, and the shifter story is wrong); `D1/D2` leaving a 400%+ entrant gap above `0.3M`; the 250%+ shifters falling; `D5b` carrying more than a third of any gap. Each would be reported beside its mechanism check, not tuned away.

## 6. Framing for the ruling (D70)

`offer_kappa` (`2.45e-4`, `00_params.R:289-292`) was fitted under `s14` on `v4` (D19) to CBO 60437's `-3.5M` employer change. CBO's employer response is therefore a calibration target, not a held-out comparator, and `A4`'s `dESI -5.01M` means the trim breaks that fit rather than predicting more crowd-out. D70 will choose among: no trim (`v4`/`v5_notrim`), proportional trim (`v5`), or `150_250` trim, or running Steps 3 and 4 on two bases; and it will state whether any `v5` variant would require a `kappa` refit. A refit is an owner decision and is not done in this step.

---
Addenda (dated, below this line only).

**Addendum 1 (2026-12-06, before any shifter read was seen).** Section 5 item 2 states the shifter threshold as `0.15` "utility-index units". Under the `2019` linear form used here, shifters are in dollars (`04_utility.R`: `V_n = -C_n - E[OOP_n] - (rho/2) Var[OOP_n] + shifter_n`), and the logit index is `beta * V_n` with `beta = 1.05e-3` (`00_params.R:99`), before division by the nest parameter `mu`. The threshold is therefore restated as a shifter rise of at least `0.15 / 1.05e-3 = $143` in `f_250_400` and `f_gt400`. Because within-nest scaling divides by `mu < 1`, `$143` is a conservative (high) bar in log-odds terms. Raw dollar deltas are reported.
