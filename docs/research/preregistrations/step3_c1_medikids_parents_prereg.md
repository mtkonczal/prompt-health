# Step 3 Phase C1: MediKids Parent Uninsurance Decomposition and Headline Rerun (PRE-REGISTRATION, D28; 2026-12-06)

Status: committed BEFORE any C1 arm is solved, after the D72 default (`d72` preset: per-member family tier constants, refit `beta 8.295e-4`, `theta 0.02552`, `kappa 1.695e-4` / `6.744e-5`) is merged and gated. Results go in `docs/research/results/step3_c1_medikids_parents_results.md`. Drafted by the Reviewer, edited by the lead; the shares are the team's priors. Later changes go in dated addenda.

`L` is the `d72` Stage 1 adult 19+ uninsured rise, unknown when this is committed. Prior: `+0.36M` (Step 2c `member` at the old parameters), range `+0.28M` to `+0.45M` after the refit; the lower `beta` (less price-responsive demand) points toward the low end. Shares below are of `L`.

## 1. Question
In the Stage 1 headline (`PhaseB_main_dual25`: `v4`, `anchored_decay`, `mk_family_alt = TRUE`, offers none, current-law schedule), adult 19+ uninsured rises `+0.27M` (`s14`), almost all ages 26-64. ESI 19+ moves only `-0.01M`. Marketplace 19+ falls `0.11M`, and the residual (about `0.18M`) comes from off-marketplace. These are nongroup parents, not ESI parents. Is this a real effect of how family coverage works, or an artifact?

## 2. Channels (mechanism first)
1. **Fixed-contribution credit (real).** The family's required contribution depends on household income, not on how many people it covers. When the children leave, the adults-only benchmark falls but the contribution does not, so parents pay about the same for fewer covered people. Below about 250% FPL some lose the credit entirely. Above 400% (current law) there is no credit to begin with.
2. **Unbundling (real).** Some parents bought family nongroup coverage mainly to cover their children. With the children on free Medicaid, the decision rests on the parents' own valuation, which is often below their net premium. The family's uninsured cost (`un_kappa`, with a per-family cap) also falls, because the children's spending is now covered.
3. **Choice set / composite (possible artifact).** Some families may lack a "parents nongroup + children Medicaid" alternative, or the `mk_family_alt` composite may misprice it, which pushes parents to UN.
4. **Pool premium (real, small).** Children are cheap risks. Their exit raises the nongroup average premium (premium loop), which hits unsubsidized parents.

Offers are 0 by construction in the headline; arm A4 measures them separately.

| Channel | Predicted share of L | Range |
|---|---:|---|
| 1. Fixed-contribution credit | 35% | 20-55% |
| 2. Unbundling | 40% | 20-60% |
| 3. Choice set / composite | 15% | 0-35% |
| 4. Pool premium | 10% | 0-25% |

## 3. Reads (from the `d72` headline state; no new solve)
- **R1. Probability-mass decomposition** (the model has no individual flows; it reports the change in choice-probability mass) for adults whose UN mass rises: prior state (MKT / OFF), FPL band (100-250 / 250-400 / 400+), nongroup family N, children's destination (MCD-only / dual), credit eligibility before and after.
- **R2. Choice-set audit:** for those families, whether "parents MKT/OFF + children MCD" is available, and its utility versus "parents UN + children MCD". The weighted share of flows with no such alternative bounds channel 3.
- **R3. Standalone valuation (scenario state):** no adults-only alternative exists in the base state, so R3 compares, in the scenario state, parents' willingness to pay for adults-only nongroup coverage, `V(m*) + C(m*) - V(UN)`, with its net premium, for families whose UN mass rises. WTP below the net premium supports channel 2.

## 4. Arms (Stage 1, `v4`, `d72`; each also under `s14` for old vs. new)
- **A0. Headline.** `s14` must reproduce `PhaseB_main_dual25` (36 columns, 1e-6).
- **A1. Credit held.** In the scenario state, parents' credit for adults-only coverage = adults-only benchmark minus the family contribution scaled by the (adults / family) benchmark ratio, so the contribution shrinks pro rata with coverage. Implemented in an analysis script by wrapping `build_scenario_state()` and scaling projected MAGI (`hiu$magi_proj`) by the age-rated benchmark-rate ratio `rate_elig_scen / rate_elig_base` for HIUs whose rated membership changed, so the required contribution falls pro rata; no model code changes. Checks: states identical except `magi_proj` on the changed set; premiums identical for unchanged HIUs; changed rows match the hand formula to `1e-9`. Approximation (flagged): split-marketplace (SM) credits are scaled by the main ratio. Isolates channel 1.
- **A1+A3. Credit and premium held jointly**, so the residual is not a sum of non-additive single-arm effects.
- **A3. Premium held:** `premium_loop = "fixed"`. Isolates channel 4.
- **A4. Offers.** `eo_f_eval` refuses `mk_family_alt` with offer drops (`11_employer_offers.R:156`), so use a clean pair: `mk_family_alt = FALSE` with offers none versus offers perm. Do not compare against the headline.
- **Channel 2** = L minus (the joint A1+A3 effect + the R2 bound); reported as a residual, labeled as such, alongside the single-arm A1 and A3 effects.

## 5. Item 3: headline rerun
- `PhaseB_main_dual25` on `v4` and `v5_notrim` under `d72` and `s14`.
- The 4 `v5_notrim` seeds (default seed `20260506` plus `_s507`-`_s509`), built by a new scratch builder `base_file/build_v5_notrim_seeds.R` (`build_v5.R` is not run, since it overwrites `v5`, `v5_notrim` and the trimmed seeds); the builder first asserts the default seed is `identical()` to the saved `v5_notrim`; `06_taxes_eligibility.R` is only sourced and the PolicyEngine cache is untouched. Run under `d72`, giving the seed SD for Fed Medicaid cost, dUN and adult 19+ UN. `v5_notrim` has 7.9M fewer people (D39a): report rates per newly eligible child alongside levels.

| Contrast | Fed Medicaid | dUN (all) | Adult 19+ UN |
|---|---|---|---|
| `d72` vs. `s14` (v4) | -$1.5B to -$3.0B | less negative by 0.10-0.25M | L - 0.27 = +0.03 to +0.18M |
| `v5_notrim` vs. `v4` (d72) | within +/-$3B | within +/-0.15M | within +/-0.06M |

Seed SD of Fed Medicaid under `d72`: `$1.5B-$3B`. It may be below the old `$2.66B`, because Phase B re-solves `g_dual` to a fixed dual target on every seed.

## 5b. Target-vintage sensitivity (Reviewer, D72 results section 2)
- One arm of the headline under `d72` with `beta = 1.05e-3` and `theta` re-solved to `R0 = 1.035` on the plain `d72` calibration, as in the refit (under Phase B settings `R0` differs from 1.035 even in the main specs: `s14` `1.0236`), then Phase B run at that `theta` (MediKids runs with offers off, so `kappa` does not enter). This brackets the main fit uncertainty: CBO's steady-state insured gain (about 4.0M, D40) rather than the diluted 3.4M. Prediction: Fed Medicaid and dUN move by less than 1 seed SD; adult 19+ uninsured within +/-0.05M.

Note: the seed SD comes from 4 draws, so its own relative standard error is about 40%; the 1-SD noise rule and the `$4B` surprise line are approximate.

## 6. Materiality
- **Same-seed, deterministic contrasts** (A1-A4, `d72` vs. `s14`): material if more than 0.1M people or more than $1B.
- **Cross-base or cross-seed comparisons** (`v5_notrim` vs. `v4`, headline levels): differences below 1 seed SD are reported as "within imputation noise", not as effects.

## 7. What would surprise us
- L below 0.15M or above 0.6M.
- A1 removing more than 80% of L, or raising it.
- The choice-set bound (R2) above 30%: an artifact to fix before any MediKids headline.
- A3 with the opposite sign.
- Seed SD above $4B.
- `v5_notrim` moving Fed Medicaid by more than 2 seed SD.
- The A4 offers increment on adult UN above `0.3M` (Phase B's confounded `+0.26M` gap gives a scale).

## 8. Use
If channels 1, 2 and 4 carry most of L, the parent uninsurance is reported as a genuine effect of ACA family credit design and unbundling, with a policy note (a wraparound or a parents' credit fix). If channel 3 exceeds the 30% surprise line, fix the choice set (default-OFF, separately pre-registered) before any MediKids headline.

**Addendum 1 (2026-12-06, after the C1 run; post hoc).** Section 6 judged cross-base and cross-parameter contrasts in seed-SD units. Those contrasts (`v5_notrim` vs. `v4`, the target-vintage arm) are deterministic, and the `d72` seed SD is very small for some outputs (dUN `0.006M`), so SD units mislead. They are judged instead on the fixed materiality threshold (`0.1M` or `$1B`); seed SD is reported alongside as context. This changes no number and no prediction; results and the misses under the original framing are in `docs/research/results/step3_c1_medikids_parents_results.md`, section 5.
