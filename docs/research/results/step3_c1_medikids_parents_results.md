# Step 3 Phase C1 Results: MediKids Parent Uninsurance and Headline Rerun Under `d72` (2026-12-06)

Pre-registration: [step3_c1_medikids_parents_prereg.md](../preregistrations/step3_c1_medikids_parents_prereg.md) (`fc1888d`). Runner `choice_model/analysis/run_step3_c1.R` (19.9 min, exit 0; a first pass crashed in the read step on a coding error and was rerun from scratch). Seed builder `base_file/build_v5_notrim_seeds.R`. Outputs `results/step3_c1_2026-12/`.

**Bottom line.** Under the new default (`d72`), MediKids Stage 1 raises adult (19+) uninsurance by `+0.37M` (`s14`: `+0.27M`). The mechanisms are genuine features of how family coverage is priced and chosen: the nongroup pool premium rises when children leave (about a third), parents who held family coverage mainly for their children drop it once the children are on Medicaid (about half), and the household's fixed credit contribution covers fewer people (about a fifth). Holding the credit contribution pro rata and the premium fixed together cuts the rise by about half. **Magnitudes are not reportable yet.** The family composite alternative (`mk_family_alt`), which lets children take their own nongroup plan, moves every headline output by more than the effect studied, and its pricing has not been audited. That audit blocks any MediKids headline.

## 1. Checks (all pass)

`s14` reproduces the Phase B headline and the permanent-offers row (`5.0e-14`, 36 columns). Credit-held arm: only the 737 targeted HIUs change; premiums are identical on the other 25,219; changed credits match the hand formula (`7.3e-12`). The seed builder's default seed is identical to the saved `v5_notrim`. Vintage arm: `beta 1.05e-3` needs `theta 0.025657` for `R0 = 1.035`.

## 2. Decomposition of the adult 19+ uninsured rise (`v4`)

| | `s14` | `d72` | Pre-registered share |
|---|---:|---:|---|
| L (headline) | +0.267M | **+0.369M** | +0.28M to +0.45M: hit |
| Credit held (A1) | 0.147M (55%) | **0.071M (19%)** | 20%-55%: miss (low) |
| Premium held (A3) | 0.109M (41%) | **0.123M (33%)** | 0%-25%: miss (high); sign as predicted |
| Both held (A1+A3) | 0.234M (88%) | **0.188M (51%)** | |
| Interaction | -0.021M | -0.006M | small |
| Choice-set bound (R2, no parents-nongroup option) | | **1.5%** | 0%-35%: hit; far below the 30% artifact line |
| Unbundling residual | | **0.175M (47%)** | 20%-60%: hit |
| Offers increment (A4) | +0.029M | **+0.001M** | below 0.3M: hit |

Reads (`d72`, probability mass): the gross rise (`+0.435M`) comes from marketplace (`-0.27M`) and off-marketplace (`-0.17M`) parents, mostly in families with three or more nongroup members (`0.31M`), split between parents who keep a smaller credit (`0.20M`) and unsubsidized parents, mostly above 400% FPL (`0.22M`), where the pool premium bites in full. For 64% of this mass, parents value adults-only coverage below its net premium (mean `$7,263` vs. `$9,151`), which supports unbundling.

Why the split moved from `s14`: the lower `d72` price coefficient weakens any pure price channel (credit 55% to 19%), and unsubsidized parents above 400% FPL, which the priors underweighted, are half the mass.

## 3. Headline rerun

| | Fed Medicaid | dUN | Adult 19+ dUN | dESI |
|---|---:|---:|---:|---:|
| `v4`, `s14` (old spec) | $40.61B | -1.763M | +0.267M | -0.248M |
| `v4`, `d72` | $38.17B | -1.353M | +0.369M | -0.307M |
| `v5_notrim`, `s14` | $39.91B | -1.692M | +0.216M | -0.333M |
| `v5_notrim`, `d72`, 4 seeds: mean (SD) | $36.55B ($0.57B) | -1.248M (0.006) | +0.339M (0.008) | -0.373M (0.012) |
| `v4`, `d72`, vintage (`beta 1.05e-3`) | $38.29B | -1.546M | +0.353M | -0.159M |

Against predictions: `d72` vs. `s14` Fed Medicaid `-$2.44B` (hit) and adult `+0.10M` (hit), but dUN less negative by `0.41M` (predicted `0.10M-0.25M`: miss; the lower price coefficient means fewer children respond to free Medicaid, on top of the per-member change). Seed SD of Fed Medicaid is `$0.57B`, below the predicted `$1.5B-$3B` (the dual shifter is re-solved to a fixed target on every seed, which stabilizes it). By target vintage, dUN ranges from `-1.35M` to `-1.55M`.

## 4. The composite alternative: a blocker for headline magnitudes

87% of the affected mass is in families using the composite alternative, and the choice-set bound and valuation reads used non-composite utilities, so the `1.5%` bound likely understates the choice-set channel. The composite matters a lot: with it switched off (`mk_family_alt = FALSE`, not pre-registered as a headline contrast), the adult rise is `+0.90M` under `d72` (`+0.50M` under `s14`), and Fed Medicaid and dUN move by `$5.2B` and `0.69M`. Whether a family can put its children on their own nongroup plan decides most of the parent result. It is a structural sensitivity, and its pricing has never been audited.

**Before any MediKids headline magnitude is reported:** (a) rerun the choice-set and valuation reads on the composite utilities; (b) a pre-registered `mk_lambda` sensitivity grid; (c) verify that the children's own plan is priced at child age-rating with the right credit.

## 5. Misses and framing correction

Misses: credit share (low), premium share (high), `d72` dUN shift, seed SD, vintage dUN. The pre-registration judged cross-base and parameter contrasts in seed-SD units. That framing was wrong for deterministic contrasts (lead and Reviewer agree; see addendum 1 to the pre-registration): it flagged `v4` vs. `v5_notrim` at 2.85 SD (`$0.78B`, immaterial at `$1B`) and the vintage dUN shift at 33 SD (`-0.19M`, material at `0.1M`). These contrasts are judged on the fixed materiality threshold.

## 6. Verdict and policy note

The parent uninsurance is a genuine policy effect of ACA family-credit design and nongroup pooling, reportable qualitatively. A pro-rata family contribution combined with premium stabilization would cut it by about half in this model. Magnitudes wait for the composite audit.
