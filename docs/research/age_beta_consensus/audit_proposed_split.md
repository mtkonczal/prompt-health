# Proposed handling of the v0.1/CBO holdover audit (Conductor, 2026-12-14)

Source: `audit_v01_holdovers.md` (Opus 5.5, read-only). Rule for the split: v0.2.5 takes everything that **does not change model outputs under L** (removal, guards, disclosure). Anything that **changes outputs** waits for v0.3, where it can be preregistered with its own literature or data source. The one exception is the v0.2.5 refit already under way.

## In v0.2.5 (output-neutral)

1. **Firewall breaches and stale gates (class E).**
   - Delete the Calibration A machinery: `validation_v2/14_calibration_a.R`, plus `--beta`, `--d89-arm beta:X` and `--param-vector option_a` in `02_backcast_real_world.R`. These fit or override β against a held-out backcast. Removing them also closes plumbing hazard 2.
   - Rewrite or delete the d72 PTC asserts in `tests/test_scenario_state.R`.
2. **CBO-fitted default (A1).** Set the transition-layer λ to NA and stop if `transition = TRUE`. Relabel the `R/15` header as CBO-fitted (S.3385). Correct `docs/notebook_export_fact_check.md:44`.
3. **Dead v0.1 infrastructure (class C).** Git history preserves everything deleted.
   - Delete broken `run_singles.R`, `run_families.R`, `run_combined.R` and `ops/run_po_score.sh`.
   - Fix `--cal=A`, the β prints and the `run_projection.R` example.
   - Archive superseded validation scripts that read missing configs.
   - Strip stale `HISIM_*` env comments.
   - List orphan tests (16 are in neither suite) for archive or wiring.
   - Mark `tier1_target_spec.csv` as the v0.2.4 target file, superseded by `tier1_v025.R`.
4. **Plumbing hazards from the β review.** Add a scale signature check on `hiu$beta_hiu`. Stop on explicit scalar-β overrides when knots are set, and on knots outside the 2021 form. Add a slow flat-knots identity test.
5. **Disclosure (classes B, A2–A5, D).**
   - README and RESULTS list every CBO-derived level input: the whole base-year coverage mix (not only Medicaid 74.4M), Medicaid cost and FMAP from 62539, buy-in prices and loads from WP 2020-08, synthetic-firm sorting from WP 2021-15, and projection alignment.
   - They also list the HISIM2 structural assumptions that were not revisited: the WTP weight, `budget_frac`, μ = 0.5, the sqrt equivalence scale and the CBO income bands.
   - Hand-set constants are listed as assumptions.

## Deferred to v0.3 (output-changing; each needs a preregistered source)

- μ (MKT/OFF/family). Tebaldi's Silver row cannot be used, because v0.2.5 designates it as a held-out test.
- `budget_frac`, the WTP weight, `log_cons_floor`, and the shrinkage constants (sensitivities first).
- `mcd_oop_share` from MEPS-HC. The ESI plan design and 2026 premium growth from KFF EHBS. A ruling on `offer_mix`.
- Make projection drift the default and label CBO alignment as a diagnostic.
- Restore the provenance of the public-option constants and the `un_w_*` fitting script.
- `mbi_lambda` bracket.
- Income heterogeneity in the logit scale.

## Questions for the referee

1. Do you confirm the audit's classifications? Name anything misclassified or missed.
2. Is the split right? Specifically: is anything marked v0.3 actually a v0.1/CBO-fit holdover that must be removed or neutralized now to honor "fit on the literature"?

## Gemini round 4 (verbatim reply in session record) and Conductor check

Gemini confirmed the classifications and the split, with these changes. All are adopted unless marked otherwise.

- **`offer_mix = "own_cell"`** is mostly inert under L: with `synthetic_firms_file` set, firm WTP and P0 come from `firms$M` (`11_employer_offers.R:524-535`), and own_cell only supplies a fallback P0 for non-holders outside the donor pool. Lowered to a disclosure.
- **Buy-in provider prices** come from the EDGE ratios (`mbi_source_prices = TRUE`), not WP 2020-08. Only the WP 2020-08 admin loads are live, so the disclosure is narrowed.
- **A6 `fam_segment`** is restored to the v0.2.5 disclosure, and the 2023 family-glitch test is labeled "not fully held out".
- **`family_multiplier = 2`** (aggregate family deductible) is added to the class D table.
- **Not adopted: `tier_ded`, `tier_c1`, `tier_moop` as live hand-set designs.** The Conductor checked `00_params.R:612-635`. Under L, `real_plans = TRUE`, and `cm_apply_real_plans()` replaces all three with CMS PY2026 plan-attributes PUF values. The hand-set defaults are inert and are disclosed only as fallbacks.
- **`run_projection.R` default mode** moves from CBO-aligned "profile" to "drift"; "profile" stays as an opt-in diagnostic. This is output-neutral for the scorecard and validation.

Consensus: proceed with the split as amended.
