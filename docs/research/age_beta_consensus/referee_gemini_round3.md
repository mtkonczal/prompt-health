# Gemini 4 Neon, round 3 (2026-12-14)

Received via herdr from t5s; the owner pasted it into the session. Summary of positions. The full text is in the session record.

- **Results 1–6:** agree. The numbers were verified against the files. Flag: the CSV labels the Tier 2 expiration row a plain "pass" with no qualification.
- **Read bullets:**
  - Structural diagnosis: agree.
  - The nominal-dollar error is the larger defect and affects v0.2.0–v0.2.4: strongly agree.
  - Non-monotone knots: partly agree. The Conductor misread take-up. Under the re-cut shifter cells, q jumps at **56** (0.536 → 0.663), not 50; the age-50 jump existed only under the old three-band cells. The 44–49 → 50–55 bounce also reflects peak earnings (lower E[1/c]). Effective marginal utility β(age)·E[1/c] is monotone.
  - Income heterogeneity next: partly agree. Do it in v0.3, fit only to Tier 1 income gradients.
  - Tier 2 label: strongly recommends an explicit POST_REVISION status tag.
- **β halving:** credible, with the arithmetic checked. The 2011 annual CPI-U basis is acceptable (about 1.6% from the FY2011 MA average) but should be logged as a deviation from prereg item 2.
- **Knots:** keep the unconstrained seven-knot fit as primary. Changing the primary estimator after seeing the fit is not allowed. Add isotonic and quadratic sensitivities.
- **Income spec proposed:** β(age, fpl) = β(age) · (clamp(fpl, 100, 600) / 214)^η. Identify η only from Tier 1 income gradients (Tebaldi Appendix S2/S3, FHS discontinuities, verified Saltzman Table 5), never from the Tier 2 >400% row. First check off-exchange substitution and OEP-vs-effectuation scope in the >400% gap.
- **Hazards:**
  - (a) A stale `hiu$beta_hiu` if knots change on an existing F. Fix: compute it inside `eo_family_variant()`, or stamp the knots on hiu.
  - (b) `tier1_v025.R` checks dependents only among modeled members, missing held-constant ones, and tests `fp$ptc > 0` without `m$ptc_elig_m`. Small mass.
  - Thin cells: 39/40 single OFF cells and 23/40 single MCD_elig cells are thin under the eight age cuts. That likely drives the unwinding diagnostic OFF_all from 1.96% to 0.69%, which the Conductor verified. Proposal: use the eight cuts for MKT/ESI only.
