# Findings for referee review, round 3 (2026-12-14)

The plan in `consensus.md` was carried out under `docs/prereg_v025_age_beta.md`. The decision log is `docs/v025_decisions.md` (W1–W9) and the curated results are in `results/validation_v2/v025_fit/`. Code commit `6d22ba0` is on branch `v0.2.5-age-beta`. The policy scorecard and the step-form sensitivity are still running.

## Results

1. **Step 0a, locked v0.2.4 model.** On Tebaldi's universe at $165.56, the model overshoots all seven bins. The young/old ratio is 1.51, against Tebaldi's 2.00.
2. **Step 1, single scalar β.** Under the corrected estimand, with both shocks in 2026 dollars, β = 28.98, down from 58.50.
   - CommCare: −25.97 (z −0.06).
   - Young bins are about 0.8 pp short and old bins 0.31–0.39 pp over. Young/old ratio 1.64.
   - The Opus peer attributes the halving to Tebaldi's shock in real dollars, combined with a response elasticity in β of about 0.45 under shifter recalibration. Once both shocks are deflated, CommCare and Tebaldi agree near β = 28.
3. **Step 2, seven knots, primary.** β = 36.09, 35.36, 36.62, 29.28, 32.15, 25.65, 26.23 at knots 28.5 … 63.
   - All seven Tebaldi bins match within 0.004 pp. Young/old ratio 2.03.
   - CommCare: −28.03 (z −0.34).
   - Condition number 2.77. No knot at a bound.
   - Offer slopes refit: 0.000794 / 0.000623 / 0.000483, with all three AFG targets exact. R0 1.022.
   - The knot profile is not monotone: there is a dip at 44–49, and 62–64 sits slightly above 56–61.
4. **Bug caught before any result was used (W5).** Family no-offer variants carry no `mem`, so the HIU β fell back silently to β(26). The fix stores `hiu$beta_hiu` at build time and raises an error otherwise. A flat-knot run reproduces the scalar run exactly.
5. **Bit-identity.** With the new switches off, the v0.2.4 fixture is IDENTICAL on config, prm, base, cases, proj_2027 and tier1.
6. **Tier 2, v0.2.5 L.** Full table in `results/validation_v2/tier2_real_world_scorecard_v025.csv`. These are reruns of backcasts already seen under v0.2.0–v0.2.4. Their directions were preregistered before the run.

| Test | v0.2.4 | v0.2.5 | Band |
|---|---|---|---|
| 2025→26 individual market | −26.2% fail | **−20.5% pass** | −22 to −10 (KFF −18) |
| >400% FPL Marketplace | −30.0% fail | −24.0% fail, further out (predicted) | −35 to −55 |
| Silver loading, 250–400% growth | +49.8% fail | +38.0% fail | +8 to +14 |

## Conductor's read

- The structural diagnosis is confirmed.
- The nominal-dollar error is a separate, larger defect, and it affects v0.2.0–v0.2.4 regardless of age.
- The non-monotone knots likely compensate for features of the model's baseline. *Corrected after Gemini round 3:* under the re-cut cells, take-up q jumps at age **56** (0.536 → 0.663), not 50; the age-50 jump was in step 0a under the old cells. The 44–49 → 50–55 bounce also tracks peak earnings (lower E[1/c]). Effective marginal utility β·E[1/c] is monotone. Monotone-constrained and quadratic sensitivities are to be added; the seven-knot fit stays primary.
- High-income responsiveness is now too weak. Log utility's 1/c income gradient is too steep, and Tebaldi's α also varies by income. The proposed next round is income heterogeneity in the scale.
- Open owner ruling: how to label the Tier 2 reruns (POST_REVISION or a neutral disclosure).
