# Reviewer prior: A3 -> A4 OEP-trim decomposition (written before any decomposition run)

Reviewer, read-only. Sources read: charter, `Claude_next_steps.md`, `PROJECT_STATE.md`, `AGENTS.md`, D66-D69,
`step2_v5_p4_d34_results.md`, `results/step2_v5_p4_2026-12/{step2_d34_scorecard,v5_build_summary}.csv`,
`base_file/R/11_marketplace_adjust.R:100-245`, `choice_model/R/03_singles_data.R:67-80,165-175`,
`07_family_data.R:85-125`, `11_employer_offers.R:150-235`, `analysis/run_step2_d34_diagnostic.R:30-92`.
Nothing below was run. All shares are priors, not results.

## 0. Three facts from the code that change how to read the gap

1. **The 400%+ split in the scorecard uses ANNUAL FPL, not projected FPL** (`fpl400_decomp()`, `s_lt <- Sb$d$fpl <= 400`,
   runner line 61). Annual income is identical in `v5_notrim` and `v5`. So the `+0.73M` 400%+ entrants are not a
   relabeling of enrollees into a higher band; they are a behavioral response by people whose annual income is above
   400%. The trim's `1.30x` on the projected 400%+ target only matters through calibration (shifters) and credits.
   This sharpens the "artifact" claim: the count gain comes from recalibrated shifters propagating to ESI holders,
   not from the trim counting more people as 400%+.
2. **The extra entrants are almost all ESI leavers.** A3 -> A4: dMKT `+1.44M`, dESI `-1.36M`, dUN `-0.18M`,
   dMCD `+0.11M`, dOFF ~0. Direct entry from uninsured adds at most ~0.2M. Any channel that does not move ESI
   cannot explain much of the entrant gap.
3. **The trim also changes Step A, not just Step B.** The relabel optimizer fits `tg_inc` from the trimmed
   `cms$income` against ANNUAL bands (`mkt_ib`, lines 165-182). Marketplace `16.609M -> 16.632M`, off-marketplace
   `3.222M -> 3.199M`: the enrollee SET differs between files, not just their `fpl_proj_mkt`. This matters for D5 (below).

Base enrollee shift by projected FPL (`v5_build_summary.csv`, 16.6M lawful u65 enrollees): 100-150 `43.7% -> 29.7%`
(about `-2.3M`), 150-400 `44.8% -> 56.3%` (`+1.9M`), >400 `10.1% -> 12.2%` (`+0.35M`; less than 1.30x because the
>500 tail is `pmax(fpl, 500)` and <100 keeps annual). Model cells are `lt100 / 100-138 / 138-250 / 250-400 / gt400 x
age3`, so the mass leaves `f_100_138` and lands in `f_138_250`, `f_250_400`, `f_gt400`.

## 1. Channel priors

Shares are of the A3 -> A4 gap: offers lost `+1.27M`, 400%+ entrants `+0.73M`, dPTC `+$8.19B`. Point (range).

| Channel | Offers lost +1.27M | 400%+ entrants +0.73M | dPTC +$8.19B |
|---|---:|---:|---:|
| 1. Shifter (cell reassignment raises MKT shifters in 250-400 / gt400 cells) | **85%** (65-95) | **75%** (60-90), via drops | **67%** ($5.5B; $4.5B-$6.5B), entrant credits of ESI leavers |
| 2. Stayer windfall (base enrollees reprojected up the gain hump) | 0% | 0% | **28%** ($2.3B; $1.5B-$3.2B) |
| 3. Mixed households | 3% (0-8) | 2% (0-5) | 1% ($0.1B; $0-$0.3B) |
| 4. CSR load / R0 (lower benchmark) | **-8%** (-15 to -2) | -5% (-10 to -1) | **-15%** (-$1.2B; -$2.5B to -$0.5B) |
| 5. Missed: direct (non-ESI) entry via gt400 / 250-400 shifters | n/a | 15% (5-25) | 10% ($0.8B; $0.3B-$1.5B) |
| 6. Missed: Step A relabel composition | 5% (0-15) | 3% (0-8) | 2% ($0.2B; +/-$0.3B) |
| Residual (non-additivity, 2-pass premium feedback `dphi`, logit convexity) | 15% | 10% | 6% |

### Mechanisms

**1. Shifter channel.** Reassigned enrollees enter the 250-400 and gt400 cells carrying higher projected income, so
lower current-law credits (zero at >400%). Calibration must raise the MKT shifter more than the log share change
implies, because the newcomers have low ANNUAL income (disposable-income term) but face high net premiums. Rough
size: MKT counts in those cells rise ~20-25% (log-odds ~+0.2), plus the "rationalize at zero credit" boost. ESI
holders sit in exactly these cells by annual income. In the no-offer state, the ePTC logsum gain is roughly
`P_MKT x dCredit`, so a higher shifter raises `P_MKT` and `|dW|`. `p4` uses `offer_mix = firm_avg`
(size x industry x state group, no wage split), so `dWbar` spreads the rise across all coworkers. The drop rule
`d = 1 - plogis(qlogis(P0) + kappa dWbar)/P0` is mildly convex in `|dWbar|` for `P0 > 0.5`, so a ~30% rise in
`|dWbar|` yields ~35-45% more drops, which is about the observed `+46%`. It also raises `P(MKT | dropped)`, which
compounds into entrants. Prediction for the shifter read (step 2): the largest MKT shifter increases in `f_gt400`
and `f_250_400`, oldest age band first, families more than singles; `f_100_138` shifter falls.

**2. Stayer windfall.** For a stayer with positive credit in both states, dPTC = contribution difference, which does
not depend on the benchmark. Coded 2026 schedules: gain is ~2.1 pts of income at 100-133%, ~4.4 pts at 150-250%,
~4.2 at 250-300%, ~2.7 at 300-400%, plus the full ePTC credit at 400%+. Single dollars: ~$400-$900 in 100-150%,
~$1,200-$1,800 in 150-300%. ~2.3M persons moving out of 100-150% gain ~$800-$1,200 each, plus the 0.35M newly >400%
who now get a full credit: ~$1.9B-$2.8B. Lands mostly in the ANNUAL <400% bucket. Zero effect on offers by
construction (aside from a negligible premium-feedback term).

**3. Mixed households.** Holder HIUs with a non-NA `fpl_proj_mkt` (family-glitch splits: worker on ESI, spouse or
kids on marketplace) get the enrollee's projected income and cell. I expect them to be ~1-3% of weighted holders.
Drops are driven by the coworker-cell average `dWbar`, not own `dW`, so even a 50% change in their own `dW` is
diluted to ~1% of `dWbar`. Sign is ambiguous (moving from 100-138 to 138-250 raises the gain; moving past 300%
lowers it). Small.

**4. CSR load / R0.** `L 0.315 -> 0.284` and `R0 1.044 -> 1.027` lower the silver benchmark by roughly 3-4%. That
cuts credit levels for entrants and dropped workers (credit = B - c, so ~5-7% lower per entrant) and pushes some
400%+ cases to zero. It does not touch stayers with positive credit in both states. Opposite sign and not trivial on
dPTC: I would not call it second order until it is sized.

**5. Missed: direct entry.** The higher gt400 / 250-400 MKT shifter also applies to uninsured and off-market people
with annual income above 250%. The falling `f_100_138` shifter cuts low-income direct entry. Net small and positive
(ΔdUN is only -0.18M).

**6. Missed: Step A composition.** The trimmed income targets also tilt WHICH off-market reporters get relabeled
toward higher annual bands. Count change is tiny (+0.02M), but identity and annual covariates change. Affects
affordability tests and the annual-FPL scorecard split.

**Also worth naming (not a channel, a framing).** `kappa` is fixed and was fitted on `v4` to CBO's `-3.5M`
employer response (`00_params.R:93-94`). With the trim, the same `kappa` gives `dESI -5.01M`. That is a fitting
target, not a held-out score, so the trim breaks the offer calibration. D70 should say whether `v5` would need a
`kappa` refit (an owner call) rather than read the `-5.0M` as a model prediction.

## 2. Predictions for the planned runs

- **D1/D2 (`offer_kappa = 0`).** Offers lost 0 in both. Remaining A3 -> A4 gap: dESI -0.05M to -0.15M (dependents
  via the family-glitch path), 400%+ entrants +0.05M to +0.20M, dPTC +$1.5B to +$3.5B (windfall + direct entry -
  CSR). If the D1/D2 dPTC gap is above $4B, the windfall or the CSR read is wrong. Check that `offer_two_way` (T2d,
  on in `p4`) gains are also zeroed by `kappa = 0` (`eo_gain_probs` uses `kappa`, so yes) and that
  `offer_kappa_temp` is not read on the perm arm.
- **D3/D4 (`cells_on_proj_income = FALSE`).** Does NOT fully isolate the shifter channel: utility still uses
  `fpl_proj` for credits, so reassigned enrollees' lower base credits still raise their ANNUAL-cell shifters (mostly
  138-250 and 250-400 annual). Predicted residual offers gap +0.15M to +0.40M (12%-30% of 1.27M); 400%+ entrants
  gap +0.10M to +0.25M; dPTC gap +$2.5B to +$4.5B.
- **D5 (hybrid).** As specified it is ill-defined. Because Step A differs, some `v5` enrollees have no `v5_notrim`
  `fpl_proj_mkt` (NA) and vice versa, and `mkt_sub_adj`, `cov_marketplace_adj`, `cov_offmarket_adj` must move
  together. The Step B tie-break `runif` stream also shifts when the enrollee count changes. Cleaner: rerun
  `adjust_marketplace()` with the trimmed targets in Step B only (untrimmed in Step A), and the reverse, in a scratch
  copy. Prior: Step B carries >= 90% of all three gaps.
- **D6 (realloc to 150-250%).** The mass stays inside the `f_138_250` cell, where few holders sit. Prediction:
  offers lost A3 + 0.05M to +0.30M, 400%+ entrants A3 + 0.00M to +0.15M, dPTC A3 + $1.5B to $3.0B (mostly
  windfall; 150-250% is near the top of the gain hump). If D6 reproduces more than half of A4's offer gap, the
  shifter story is wrong and something is reading `fpl_proj` outside the cell definition.

## 3. Biggest risks to this prior

1. My shifter-size arithmetic assumes MKT shifters are additive cell constants with no age x band interaction
   beyond the 15 cells. If family `F$cal$delta` is per alternative x cell and holders are mainly families, the
   family shift could be larger than the singles shift.
2. The CSR/R0 offset could be larger than I put it if the scenario benchmark scales one-for-one with `R0`.
3. If offers lost is counted in holders rather than covered persons, the persons-per-offer ratio changes how
   offers map into the 0.73M and the $8.19B.

Cheapest discriminating check, before any run: read `S$cal` / `F$cal$delta` MKT shifters by cell for A3 vs A4
(step 2). If the `f_gt400` and `f_250_400` MKT shifters do not rise by at least ~0.15 in utility-index units,
my channel 1 share is too high.
