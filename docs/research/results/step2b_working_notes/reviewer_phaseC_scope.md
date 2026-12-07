# Reviewer: MediKids Phase C scope (read-only, before the tau result)

## Facts that shape the plan
Headline `PhaseB_main_dual25` (`v4`, `s14`, `anchored_decay`, `mk_family_alt = TRUE`, offers none). Stage 1 adult 19+ uninsured `+0.27M`, which is almost all ages 26-64 (`+0.26M`). It splits as dMKT 19+ `-0.11M`, dESI `-0.01M`, dMCD `+0.03M`, so about `-0.18M` must come from OFF. The parents leaving are NONGROUP parents, not ESI parents. The +0.85M two-tier ESI artifact that Neon diagnosed was fixed by EE+1. Two comparison arms are not clean:
- `PhaseB_perm_offers` (`+0.53M`) also turns `mk_family_alt` OFF (`run_medikids_phase_b.R:157`).
- `donor_dual25` (`+0.83M`) runs a different ESI-exit mechanism (dESI 19+ `-0.77M`).

## (a) Order and pre-registrations
0. Tau size result (Step 2c). It decides which family specs every Phase C arm reports.
1. **Prereg C1 (one file):** item 1 (parent decomposition reads plus arms), item 3 (headline rerun on `v4` and `v5_notrim`, with the 4 rebuilt `v5_notrim` seeds), and the tau spec variants if material. Same engine, existing switches, no new code apart from the seed rebuild.
2. **Prereg C2:** item 2 (19-25 single DUAL alternative). New default-OFF code in `21`/`22`; affects only the full bill.
3. **Prereg C3:** item 4 (`2021` log utility). Lifting the guard at `16_scenario.R:225` touches the shared scenario engine and needs gates; offers off.
4. **Prereg C4:** item 5 (10-year ledger), last, on whatever spec C1-C3 settle.

## (b) Item 1: cheapest discriminating reads and arms
Reads (no solve), from the headline state:
1. Member-level flow table for adults who become UN: prior state (MKT / OFF / ESI) x FPL band x family N x children's destination (MCD-only / dual).
2. Utility decomposition for those families, before vs. after: (i) **ACA credit structure.** The required contribution is fixed per household, so when children leave, the benchmark falls but the contribution does not, and parents pay about the same for fewer covered people. This is real economics. (ii) **Uninsured-option risk.** With the children on Medicaid, the family's expected uninsured cost falls (`un_kappa` cap on spending), so UN becomes more attractive. Also real. (iii) **Shifter terms.** N·delta falls while tau stays, which is the Step 2c artifact. (iv) `mk_family_alt` composite effects.

Arms:
- **A1** Stage 1 with family nongroup credit held at its pre-reform value. Isolates (i). Needs a small scratch override.
- **A2** Same with the uninsured cost held at its pre-reform value. Isolates (ii).
- **A3** The tau spec variants (from Step 2c). Isolates (iii).
- **A4** `perm_offers` rerun with `mk_family_alt = TRUE`, if the engine allows, to get a clean offers contrast. If `score_policy` refuses mBk with offers, say so.

Prediction to pre-register: (i) and (ii) carry most of the `+0.27M`, and (iii) is material only if Step 2c is.

## (c) What depends on the tau result
Item 1 channel (iii); item 3's reported specs; the C2 Stage 2 families with 19-25 dependents (Route S); C3 (the `2021` form calibrates the same family tau); C4's headline spec; and any `kappa` re-anchor, which would change every offers arm.

## (d) Risks
1. **Seed noise.** `+/-$2.66B` SD on Stage 1 Fed Medicaid cost. For MediKids dollars, the materiality threshold should be about 1 seed SD, not `$1B`. Compute the adult-uninsured seed SD from the 4 rebuilt seeds before judging item 1.
2. **`v5_notrim` population** is `7.9M` smaller (D39a). Compare rates or per-capita, not raw levels.
3. **Real versus artifact.** If (i) and (ii) dominate, the parent uninsurance is a genuine policy effect of how ACA family credits work. Report it as such; do not "fix" it.
4. **The `2021` guard lift** risks the OFF path in the shared engine; gate before any run.
5. **10-year ledger:** check that the fast projection path supports MediKids scenario states (`mk_family_alt`, `g_dual`) before pre-registering.
6. **D34 and the release gate** still apply to MediKids dollars.
