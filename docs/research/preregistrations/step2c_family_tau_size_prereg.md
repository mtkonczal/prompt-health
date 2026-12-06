# Step 2c: Size of the Family Tier-Constant Normalization (PRE-REGISTRATION, D28; 2026-12-06)

Status: written and committed BEFORE any scenario is solved under the new switches. Ordered by D71. Results go in `docs/research/results/step2c_family_tau_size_results.md`. Later changes go in dated addenda below the line; this text is not rewritten.

Team: Conductor (lead), Programmer (only agent running R), Reviewer (Claude Opus 5.5, read-only), end-of-cycle reviewer Neon (Gemini 4 Neon, read-only). The Reviewer and Neon wrote independent priors before this file (`docs/research/results/step2b_working_notes/` once committed: `reviewer_tau_prior.md`, `neon_tau_prior.md`).

## 1. Question

Family utility adds the marketplace (and off-marketplace) shifter once per member of that type (`09_family_calibrate.R:134`) but the tier constant `tau` once per household (`:140`), normalized so `tau[["S"]] = 0` (`:324`). Moving a constant `c` between `tau` and `delta` shifts a family's utility by about `c (N / N_cal - 1)`, where `N_cal` is the effective member count that pins `delta` in calibration (about 1.5-1.9). So the choice of base tier is not a harmless normalization for families. On `v4 + s14`, family `tau` is B `$3,665`, G `$2,112`. The direction of the effect of re-normalizing is certain by algebra; this step measures its size, on the headline and on MediKids.

## 2. Switches (default-OFF; OFF path bit-identical, verified by full gates before any run is reported)

- `tau_norm = c("S", "B", "sum0")` (`cm_params()`): which constraint fixes `tau`. `"sum0"` sets the tier-share-weighted mean (weights `tier_share_target`) to zero. Applied in singles (`05_calibrate.R`) and families (`09_family_calibrate.R`) through `cm_tau_normalize()`.
- `fam_tau_scale = c("hiu", "member")`: `"member"` multiplies family `tau` by the nongroup member count of each alternative (`tcN$MKT` on marketplace and split-marketplace alternatives, `tcN$OFF` on off-marketplace ones), with the tier Newton step divided by the observed mean marketplace member count. This makes family tier constants per person, like singles and like `delta`, and restores invariance to the base tier. Refused with `mbi_on = TRUE`.
- Both added to `new_fields` in `test_params.R`; new test `test_tau_norm.R` in `run_gates.sh`.

## 3. Arms

Runner `choice_model/analysis/step2c_tau_size.R`; one R process, thread-pinned. No parameter is refit (`beta`, `theta`, `kappa` fixed).

| Base / policy | Specs |
|---|---|
| ePTC permanent, `v4 + s14` (headline; Step 2 `A1_v4_s14`) | `S` (reproduction), `B`, `sum0`, `member` (with `S`), `member` with `B` (validation) |
| ePTC permanent, `v5_notrim + p4` (Step 2 `A3`) | `S`, `B`, `sum0`, `member` |
| MediKids Stage 1 (ages 0-18), Phase B Wave 4 headline `PhaseB_main_dual25` (`choice_model/analysis/run_medikids_phase_b.R`; `v4`, `esi_ee1_tier = TRUE`, `ecd_cal_mode = "target"`, Phase A settings; current values: Fed Medicaid `$40.6B`, dESI `-0.25M`, dUN `-1.76M`, adult 19+ uninsured `+0.27M`) | `S`, `B`, `sum0`, `member` |

**Checks (stop on failure):** `S` reproduces the Step 2 scorecard rows and the saved `PhaseB_main_dual25` Stage 1 row (`results/medikids_2026-11/phase_b_wave4/p5_medikids_phase_b_summary.csv`); the ECD dual shifter `g_dual` is re-solved to its 1.51M target under each spec, as part of calibration; every calibration target matched under every spec; `R0` reported per spec; singles base probabilities invariant across `tau_norm` to the singles calibration tolerance (about `1e-7`). Families calibrate to `1e-6` (`09_family_calibrate.R:170`). **Validation:** `member` under `S` and under `B` must agree on every output within `1e-4` relative (or `1e-4`M people / `$0.01B`, whichever is larger), a tolerance set above the family calibration tolerance to avoid a false failure; if not, the switch is mis-coded and results are not reported as findings. Exact invariance requires every alternative carrying marketplace or off-marketplace members to be tiered, with `tau` scaled by those same counts; before reading the validation, the Programmer lists any alternative with `tcN$MKT > 0` or `tcN$OFF > 0` and no `fm_tier`. If such alternatives exist, a mismatch is a property of the specification, not a coding error, and is reported as such.

## 4. Mechanism and predictions (change vs. current `S`, `hiu`)

Removing a positive `tau` from the tiered alternatives (`B = 0` moves about `c = $3,700`; `sum0` about `$1,860`) raises `delta` by about `c / N_cal`. Families with more nongroup members than `N_cal` gain marketplace and off-marketplace utility; single-member families lose. ESI-holder families in the no-offer state are larger than `N_cal` (most of the 64M family holders have `N >= 2`), so `P(MKT | no offer)` and the ePTC gain `|dW|` rise and more offers drop. `member` removes the asymmetry and lands near `sum0` in tier-weighted terms. Singles are unaffected in calibration but move slightly in scenarios through shared coworker pooling (`dWbar`) and the premium loop.

ePTC permanent (`v4 + s14` and `v5_notrim + p4` alike), ranges are the union of the two independent priors; lead point in brackets:

| Spec | Offers lost | dESI | dUN | dPTC |
|---|---|---|---|---|
| `sum0` | +0.35M to +1.2M [+0.7M] | -0.4M to -1.3M | -0.25M to +0.1M | +$2B to +$7B [+$4B] |
| `member` | +0.4M to +1.3M [+0.8M], within about 30% of `sum0` | -0.45M to -1.7M | -0.3M to +0.1M | +$2B to +$9B [+$5B] |
| `B` | +0.8M to +2.5M [+1.5M], about twice `sum0` | -0.9M to -2.7M | -0.4M to +0.1M | +$4B to +$14B [+$8B] |

All three are expected to cross the materiality threshold. If so, the `kappa` fit to CBO 60437's employer change (-3.5M) fails under any alternative spec without a refit, which is an owner ruling (D71), not done here.

MediKids Stage 1 (`PhaseB_main_dual25`), smaller because most MediKids moves are between options with no tier constant (ESI, Medicaid, uninsured):

| Spec | Fed Medicaid cost | dESI | Adult 19+ uninsured (base effect `+0.27M`) |
|---|---|---|---|
| `sum0` | within +/-$1.5B | within +/-0.4M | +0.02M to +0.12M |
| `member` | within +/-$1.8B | within +/-0.5M | +0.02M to +0.15M |
| `B` | within +/-$2.5B | within +/-0.8M | +0.05M to +0.25M |

The adult-uninsured margin is the most likely MediKids output to be material: when children leave for Medicaid, parents' marketplace member count falls and, under a re-normalized `tau`, they lose more marketplace value per member. The two priors disagree on the sign of MediKids dESI and Fed Medicaid cost (Reviewer: small, near zero; Neon: dESI less negative, Fed Medicaid cost up); both are recorded.

**Materiality threshold (fixed now):** an output is material if it moves more than `0.1M` people or more than `$1B` per year against `S`, judged separately for each output.

**What would surprise us:** `sum0` or `member` moving offers lost by less than `0.1M` (the asymmetry would then be a curiosity, not a driver); `B` moving offers in the opposite direction; `member` and `sum0` differing by more than a factor of two; any MediKids output moving by more than the ePTC offers response.

## 5. Use of results

- If material: Step 3 (MediKids Phase C) reports its headline under the current spec and both `sum0` and `member`, and the owner decides whether to adopt a new family spec (which would require a pre-registered `kappa` re-anchor, old vs. new side by side).
- If not material: Step 3 proceeds on the current spec with this check cited.
- No spec is adopted as default in this step.

---
Addenda (dated, below this line only).
