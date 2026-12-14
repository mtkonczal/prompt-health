# v0.2.4 cross-model scorecard: results

Status as of 2026-12-14, branch `main` (v0.2.4: grading and labeling fixes agreed in `docs/v024_consensus.md` after the methodology audit in `docs/first_audit.md`; parameters are bit-identical to v0.2.1 through v0.2.3, and no model was rerun for v0.2.4). The headline PROMPT model is the locked literature calibration **L** (`choice_model/config/v02_literature.R`, β = 58.50, θ = 0). The CSVs hold L only (six rows). Calibration **A** (β = 25.01, θ = 0.025) was retired as of v0.2.1 and its config was removed in v0.2.2 (archived at tag `v0.2.0`). MediKids has no published outside score: it is reported in the full scorecard table below without a comparator and is not graded. No behavioral parameter was refit to outside scores, and no behavioral parameter is fit to a CBO score.

**What changed in v0.2.1 to v0.2.4** (`docs/prereg_v021_remove_cbo_fits.md`, `docs/v021_decisions.md`, `docs/first_audit.md`, `docs/v024_consensus.md`):
- **v0.2.1 removed the two CBO-fitted behavioral parameters.** `offer_temp_mult` moved from 0.4 to the firm-size vector `(0.411, 0.371, 0.338, 0.309) = 1 − exp(−(r + δ_s)T)`, with `r = 0.122`, `δ_s` from Census BDS firm death rates, and `T = 3`. `θ` moved from `0.025` to `0` (the preregistered fallback, not a data-preferred value: CommCare and pooled Tebaldi cannot pin `θ`, and at `θ = 1` no `β` reaches the CommCare band; `θ = 0.25` would lower the two-moment loss but raise the base claims ratio `R0` to `1.25` vs. CMS `0.87` on PROMPT's basis). `β` sits at `58.50`, the upper edge of the CommCare `-24%` to `-27%` point-estimate range (a gate-constrained corner, not an unconstrained optimum, which lies near `β ≈ 70`). All five Tebaldi age bins miss outside the paper's SEs (age gradient too flat). `R0 = 1.017`.
- **v0.2.2** removed legacy v0.1 presets and retired Calibration A with bit-identical live parameters.
- **v0.2.3** verified on HEAD that `eptc_perm`, `eptc_temp`, and `pl119_wr_rd` reproduce `policy_scores.csv` with `0.000e+00` max difference across all 22 numeric columns; reran `medicare_buyin` under the preregistered Dec 12 comparator (`ma_integrated`, `mbi_ma_util = 1.0`, `offers = "perm"`, saving the prior `ffs_medigap` / fixed-offers row in `mbi_sensitivities_v023.csv`); replaced synthetic Public Option and Buy-In envelopes with exact filed Urban/RAND ranges from `references/MANIFEST.md`; fixed the CBO 58313 family-glitch comparator; and tightened Hits/Misses/Checks classifications.
- **v0.2.4** restored the Medicare buy-in preregistration (`docs/research/preregistrations/medicare_buyin_v02_score_decisions.md`) and graded the row as registered: take-up only, against the 55 to 64 band (1.5M to 5.0M). It withdrew the v0.2.3 grade on net insured, added the buy-in composition and cost misses, flagged the public option's modeling-driven premium drop, blanked unsourced H.R. 1 comparator cells, and fixed stale labels. No rerun.
- **CBO-derived inputs that remain (not behavioral fits):** base-file population reweighting, Marketplace level (`level = "cbo"`), Medicaid target (`74.4M`), and the P.L. 119-21 churn (`10%`), procedural share (`70%`), and `procedural_ratio = 1` from CBO 61837.

Files:
- `policy_scores.csv`: one row per policy (L only).
- `policy_scores_ledger.csv`: every federal ledger line, with an `in_net` flag.
- `benchmarks.csv`: outside scores (with exact filed Urban/RAND citations and derived/annualized notes).
- `mbi_sensitivities_v023.csv`: preregistered `ma_integrated` + `offers = "perm"` headline alongside the prior `ffs_medigap` + fixed-offers sensitivity.

The rendered report is `prompt_v02_report.html`.

## Results

Units: coverage changes in millions of people; Bench. is the percent change in the benchmark premium; Net is the one-year federal cost in billions of 2026 dollars.

| Policy | Source | Insured | MKT | ESI | MCD | MCD, any source | Bench. | Net |
|---|---|---|---|---|---|---|---|---|
| Enhanced PTC, permanent | CBO / Urban | +3.4 / +4.9 | +6.9 / +7.3 | −3.5 / −3.2 | +0.5 / +0.4 | | −7.6 / −5.7† | 35.0† (10-yr avg) |
| | L | +3.16 | +9.86 | −7.34 | +0.55 | +0.17 | −3.8 | 50.0 |
| Enhanced PTC, through 2028 | CBO (2028) | +4.0 | +6.2 | −2.1 | +0.4 | | −9.0 | 27.6† (3-yr avg) |
| | L | +3.88 | +7.51 | −3.81 | +0.33 | +0.09 | −4.6 | 46.3 |
| P.L. 119-21, secs. 71119 + 71107 (not held out: uses CBO 61837 inputs) | CBO 61837, matched scope (2034) | −6.0† | | | | | | |
| | L | −5.27 | +0.05 | +0.10 | −5.75 | −5.60 | −0.1 | −57.0 |
| Public option (no employer access) | Urban 2020 / RAND RR-3153 (filed) | +0.16 to +1.2 | | | | | −13 to −28 | −7.3 to −24 |
| | L | +0.28 | +2.29 | −6.53 | +0.38 | +0.10 | −18.0* | −33.9 |
| Medicare buy-in, 55+ (`ma_integrated`, offers on) | Urban 103577 (filed, 50–64; reported, not graded). Graded: take-up 1.5M to 5.0M | +0.07 | | | | | | |
| | L | +0.54 | −0.85 | −1.57 | +0.07 | n/a | +2.3 | n/a** |
| MediKids, 0 to 18 | No outside score; reported, not graded | | | | | | | |
| | L | +1.13 | −0.86 | +1.44 | +0.81 | +17.54 | +0.7 | 26.0 |

\* For the public option, Bench. is the private silver premium.
\*\* On Medicare buy-in with `offers = "perm"`, gross PTC (`+$9.54B`), Medicaid (`+$0.23B`), and buy-in pool net (`$0.00B` at `$10,030/yr`) are computed, while the ESI tax-exclusion offset and net federal cost are `NA` because `mbi_ledger()` has not yet built the offer-drop vs. voluntary-exit split.
† Derived from published figures: CBO `$35.0B = $349.8B / 10`; CBO `$27.6B = $82.9B / 3`; CBO `-6.0M = -5.3M + -0.7M`; Urban `-5.7%` from "6 percent higher."

The headline columns use the ESI-priority count: a person with both ESI and Medicaid counts once, as ESI, so each row sums to zero. "MCD, any source" is CBO's convention, which counts that person in both. ESI is the same under both conventions.

### Medicare buy-in: design and offer sensitivity (v0.2.3)

`medicare_buyin` under v0.2.3 L (`mbi_sensitivities_v023.csv`), comparing the preregistered Dec 12 comparator against the prior v0.2.1/v0.2.2 row:

| Spec | Buy-in take-up | Premium | Insured | MKT | ESI | Offers lost | ACA bench. | Net fed. |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| **Headline (`ma_integrated`, `mbi_ma_util = 1.0`, `offers = "perm"`)** | **`2.94M`** | `$10,030` | **`+0.54M`** | `-0.85M` | `-1.57M` | `1.17M` | `+2.3%` | `n/a` (PTC `+$9.5B`) |
| Prior sensitivity (`ffs_medigap`, `offers = "none"`) | `2.76M` | `$12,570` | `+1.02M` | `-1.37M` | `-0.35M` | `n/a` | `+0.0%` | `+$9.9B` |

Under the preregistered `ma_integrated` + `offers = "perm"` specification, ages 55–64 gain `+0.61M` insured while under-55s lose `-0.065M` as ACA benchmark silver rises `+2.3%`. Urban 103577 reports `+176k` aged 50–64 and `-110k` under 50. These are reported, not graded: the preregistration leaves the spillover sign pending an owner ruling, and the split into age composition and health selection has not been run.

### Temporary extension: employer-multiplier sensitivity (v0.2.1)

`eptc_temp` under v0.2.1 L, changing only the employer-offer multiplier (`eptc_temp_sensitivities_v021.csv`). Insured / ESI / net federal:

| Multiplier | Insured | ESI | Net fed. |
|---|---:|---:|---:|
| Headline, T = 3 (0.411, 0.371, 0.338, 0.309) | +3.88M | -3.81M | +$46.3B |
| T = 2 | +4.00M | -3.11M | +$45.3B |
| Discount rate only (0.306) | +3.96M | -3.30M | +$45.5B |
| Firm-weighted death rates | +3.85M | -4.01M | +$46.6B |
| m = 1 (reproduces the permanent row exactly) | +3.16M | -7.34M | +$50.0B |
| Offers frozen (diagnostic) | +4.31M | -0.97M | +$41.9B |

Reasonable multipliers keep the ESI loss between -3.1M and -4.0M, against CBO's -2.1M in 2028. The row inherits the permanent offer slope (about 2x CBO), so it is not an independent test of temporariness.

## Hits (held-out alignments)

- **Medicare buy-in take-up (`ma_integrated`, offers on):** `2.94M`, inside the preregistered `1.5M` to `5.0M` band for ages 55 to 64. Graded after an exploratory pass was seen (disclosed in the December 12 addendum), and run at `mbi_ma_util = 1.0` before the owner ruled on the MA payment factor and AV price basis; the owner ratified both on December 14 (covered-benefit AV, which keeps `ma_integrated` as the comparator; see the December 14 addendum). Net insured (`+0.54M`) is reported, not graded, beside Urban's `+0.07M` and RAND's "about 1M from uninsured" (both ages 50 to 64).
- **Enhanced credits, net insured only (with offsetting misses):** L lands 0.24M below CBO on permanent (`+3.16M` vs. `+3.4M`) and 0.12M below on temporary (`+3.88M` vs. `+4.0M`), **but** the permanent headline is the net of two ~2x offsetting misses (`+9.86M` vs. `+6.9M` Marketplace and `-7.34M` vs. `-3.5M` ESI).

## Not held out or by construction

- **P.L. 119-21 (`-5.27M` vs. CBO `-6.0M`):** Not held out; about 90% is mechanical via CBO 61837 administrative-loss inputs (`10%` churn, `70%` procedural share, `1:1` procedural ratio).
- **Temporary > permanent insured gain (`+3.88M` vs. `+3.16M`):** Follows directly from the `0.31–0.41` temporary-offer multiplier, not an independent behavioral test.
- **AFG employer offer elasticities:** Three firm-size slopes are fit to three targets, so landing inside the AFG bands holds by construction.
- **2018 silver-loading gross premium (`+10.8%` vs. `+11.4%`):** Mechanical reference check (`±3 pp`), not an independent behavioral grade.

## Misses

- **The employer side responds too much.** Under the permanent extension, ESI falls about twice as much as in CBO and Urban (`-7.34M` vs. `-3.5M` / `-3.2M`; `4.79M` eligible policyholders' offers dropped, counting non-takers and both earners in dual-earner households). Under the public option, ESI falls `-6.53M`.
- **The Medicare buy-in draws from the wrong place and costs too much.** PROMPT draws more enrollees from ESI (`-1.57M`, `1.17M` offers lost) than from the Marketplace (`-0.85M`); Urban 103577 draws 1.9M of its 2.1M from the Marketplace. PTC plus Medicaid rise `+$9.8B` before the ESI tax-exclusion offset (not yet computed; it would lower the total somewhat), against Urban's `+$95M` net federal change. The prior fixed-offers run cost `+$9.9B` net.
- **Net federal cost on enhanced credits is too high.** Permanent ePTC costs `$50.0B` (2026 $) vs. CBO's `$35.0B` derived 10-year nominal average (`+$46.3B` vs. `$27.6B` on the temporary extension), driven by the inflated Marketplace surge (`+9.86M` vs. `+6.9M`) and smaller benchmark premium drop. Because CBO's year-one nominal cost sits below its 10-year average, the real-dollar gap is wider.
- **Tebaldi age gradient is too flat.** All five individual age bins miss outside the paper's SEs (`26–31`: `-5.82%` vs. `-7.43%`, SE `0.20`; `32–37`: `-5.34%` vs. `-6.82%`, SE `0.22`; `38–43`: `-5.58%` vs. `-6.55%`, SE `0.22`; `56–61`: `-4.03%` vs. `-3.83%`, SE `0.10`; `62–64`: `-3.83%` vs. `-3.14%`, SE `0.08`). Young adults are too inelastic and older adults too elastic, which bears on the 55+ buy-in.
- **2023 Family Glitch composition misses.** Insured is close (`+0.33M` vs. CBO 58313 `+0.4M`), but composition misses (nongroup `+0.37M` vs. `+0.9M`, ESI `-0.09M` vs. `-0.6M`). Note that CBO 58313 is a 2023–32 average and PROMPT is 2023 only.
- **Benchmark premiums fall too little** on enhanced credits: `−3.8%` (permanent) and `−4.6%` (temporary), against `−5.7%` to `−9.0%`.
- **The enhanced-credit Medicaid spillover** counted CBO's way is `+0.17M`, against CBO's `+0.5M`. It matches only under the ESI-priority count.
- **2018 Arkansas work-requirement backcast:** `historical_tests.csv` shows PROMPT cuts `75.9%` of targeted expansion adults aged 30 to 49 (`51.0%` under the CPS annual-work-pattern sensitivity) against Sommers et al. (`~25%`; the paper is not yet filed in `references/`).
- **Claims level:** the base claims-to-premium ratio `R0` is `1.017` against CMS PY2026 incurred/premium `0.842` (`0.870` on PROMPT's basis, including net reinsurance). This is a known claims-level miss; `θ` is not used to absorb it.

## Internal plumbing checks (not empirical validation)

- **Population-universe level sum:** Modeled coverage sums identically to the `238.12M` under-65 civilian non-Medicare choice universe (`238.120897M`) in both base and scenario states on every verified policy run (`eptc_perm`, `eptc_temp`, `pl119_wr_rd`, `medicare_buyin`).
- **Coverage conservation (algebraic identity):** Row changes sum to zero within `1.2e-12` on every row in `policy_scores.csv` (catches dropped alternatives or weight bugs, not model error).
- **Federal ledger residual (algebraic identity):** In-net federal ledger lines sum to `net_fed_1yr_b` with `0` residual on every row where net cost is defined.
- **HEAD bit-identity check (v0.2.3):** Rerunning `eptc_perm`, `eptc_temp`, and `pl119_wr_rd` on current code produced `0.000e+00` max absolute difference across all 22 numeric columns vs. v0.2.1/v0.2.2 `policy_scores.csv`.

## Flags

- **Medicare buy-in ledger (`offers = "perm"`):** `mbi_ledger()` returns `NA` for the ESI tax-exclusion offset and net federal cost when employer offers are on (offer-drop vs. voluntary-exit split not yet built), and has no BHP/1332 line. Gross PTC (`+$9.54B`), Medicaid (`+$0.23B`), and buy-in pool net (`$0.00B`) are reported; the prior fixed-offers run (`+$9.9B` net federal) is in `mbi_sensitivities_v023.csv`.
- **MediKids is reported, not graded:** no outside score exists, so the row has no comparator. ESI rises `1.44M` because families can add MediKids and keep the employer plan (`16.7M` dual-covered children). With two-tier employee contributions (`esi_ee1_tier = FALSE`), a family with two or more adults saves nothing on the employer premium by moving the children, so the rise may reflect the contribution schedule rather than behavior.
- **MediKids credit rule:** MediKids uses `credit = "enrolled_only"` (IRC 36B(c)(2)(D)) because `mk_family_alt` refuses `"bar"`. This changes what the row measures.
- **Public option premium drop is mostly modeling choices:** the `-18.0%` private silver premium sits inside Urban's `-13%` to `-28%`, but about 7 points come from an assumed 25% pass-through of public prices into private provider prices (`ρ = 0.25`) and about 12 from enrollees with cost-sharing reductions sorting into the public plan. The public plan's price rests on unsourced administrative loads (8% vs. 17%). Do not read the in-range benchmark as a behavioral hit.
- **Not rerun on current code:** the public option and MediKids rows. Three other policies reran bit-identically in v0.2.3, and parameters have not changed since v0.2.1.
- **Sources not yet filed:** the Tebaldi and Abraham-Feldman-Graven papers and the Census BDS pull behind `offer_temp_mult` are not in `references/`. The P.L. 119-21 wide-scope row in `benchmarks.csv` now carries only CBO's `-10.9M` insured; its MKT, ESI and MCD cells were blanked (not found in, or misread from, the CBO letter).
- **Public-option convergence:** the inner CSR loop hit its 60-iteration cap twice on a bracket endpoint (largest gap `3.7e-5`); the final root re-solved and converged. The run took 1.4 hours and was not rerun in v0.2.3.
- **Timing and units:** CBO costs are multi-year averages in nominal dollars, and its coverage figures are for specific years or 10-year averages. PROMPT is a one-year steady state in 2026 dollars.

## Next step (v0.3 priorities)

1. **Decompose enhanced-credit ESI loss** (`11_employer_offers.R`): rerun `eptc_perm` with `offers = list(mode = "none")` to separate firm offer drops from voluntary worker switching.
2. **Add offer/voluntary split to `mbi_ledger()`** (`26_medicare_buyin.R`) so Medicare buy-in net federal cost closes with offers on.
3. **Diagnose voluntary Medicaid-to-ESI switching**, add **year-one auto-renewal inertia**, upgrade work requirements with **true SIPP-imputed monthly hours volatility**, and run **MediKids with `esi_ee1_tier = TRUE`** as a sensitivity.
