# Phase 4 T2b: pre-registered expectations (D28: written and committed BEFORE any scenario run)

Status when written: code for `esi_contrib_mode = "size_mean" | "size_bins"` is written (R/18_esi_contrib.R and the call sites) but no model outcome has been computed in any mode. The only things run so far are the contribution function itself (dollars by size class and its mean check) and a parse. Old numbers below are the committed Session 14 values (PROGRESS_PLAN.md, README); new numbers will be reported next to them. **Nothing is refit** (D28). The default stays `flat`; a non-flat default is a later owner-level decision.

## What changes mechanically (2026 dollars, 2025 KFF x 1.06)

| Worker contribution | flat now | Small (lt100) | Large (100_999, 1000p) |
|---|---|---|---|
| single | $1,530 | $1,435 | $1,556 |
| family tier | $7,260 | $9,422 | $6,601 |

Singles move by -6% / +2%. The family tier moves by +30% for offers at small firms and -9% at large firms. `size_bins` keeps those means (up to a small clamp loss, family Small about -1.5%) and adds dispersion: 29% of small-firm single workers pay $0 and 9% pay $3,000+; 28% of small-firm family workers pay $12,000+.

Two channels, both via the SAME per-offer number: (i) utility cost of the ESI alternatives; (ii) the 9.96% affordability firewall (an unaffordable offer no longer bars the credit). Shifters are recalibrated to base-year observed coverage in every run, so base-year coverage by group is unchanged by construction; what moves is responses, and the pool composition behind R0.

## Direction and rough size (conjectures; ranges are wide on purpose)

1. **Firewall opens for small-firm families.** At $9,422 the family offer is unaffordable below about $94,600 of household income (flat $7,260: $72,900), so many more small-firm families at 100-400% FPL (and the part above 400% with no credit anyway) become credit-eligible while holding an offer. Large-firm families go the other way (threshold about $66,300). Net, more credit-eligible offer holders in the family file. In `size_bins`, the $0 tail makes some singles always affordable and the $3,000+ tail (6-9%) makes some always unaffordable; the second group is larger in low-income cells.
2. **60437 (permanent enhanced credits).** Offers lost: DOWN, roughly -5% to -20% in size_mean (people already credit-eligible with an offer gain nothing in the firewall by dropping it, so their WTP for the offer falls less). Employer-sponsored coverage change: ambiguous in sign relative to -3.50M, because fewer drops is offset by more workers switching from ESI to the marketplace while keeping the offer; I expect |change| within 0.3M of 3.5M. Marketplace gain: UP, +0.2M to +0.6M over +6.60M. Insured: UP by a similar amount, +3.4M to about +3.9M (CBO +3.4M). Medicaid +0.50M and outside -0.19M: about unchanged.
3. **Four Session 14 anchors** (R0 1.035; 60437 insured +3.41M, employer -3.50M; S.3385 employer -2.10M, insured +4.04M): R0 moves by at most about 0.01 (pool composition only); the others move in the directions above, so the employer and insured anchors will no longer be hit. That is reported, not refit.
4. **60437 entrant mix** (model now 4.6M below 400% FPL / 1.7M above, CBO 3.4M / 3.5M): below 400% UP (about 4.8M to 5.5M, more credit-eligible families); above 400% DOWN (about 1.3M to 1.7M) because offer loss supplied 0.49M of the 2.12M above-400% entrants and offer loss falls. The mix moves AWAY from CBO's roughly even split, not toward it. T2a (wage pass-through) and T2c, not T2b, are the expected correction.
5. **60437 cost** (model $49.8B/yr total, CBO $38.0B at /9, ratio 1.31): UP, about +3% to +12% (more credit-eligible switchers); average credit per head above 400% FPL (now 1.7x to 2.1x CBO): about unchanged or a little lower. By FPL band the increase is concentrated at 138-400% FPL.
6. **58313 family glitch** (model now nongroup +1.12M vs CBO +0.9M, uninsured -0.84M vs -0.4M, employer -0.77M vs -0.6M, Medicaid +0.48M vs +0.1M, cost $10.3B/yr vs about $4-4.6B): the fix tests family-tier affordability against the family contribution, which for small-firm families is now 30% higher, so the fix opens MORE families. Expect nongroup, uninsured and cost all UP (cost $11B to $15B), i.e. further from CBO. A diagnostic, not a target.
7. **size_bins vs size_mean:** same means, so direction as above; dispersion mostly adds credit-eligible offer holders at low incomes (the $3,000+ single tail) and removes some at the top, so I expect size_bins to differ from size_mean by less than size_mean differs from flat, except in the 9.96% firewall counts, where I expect size_bins to show somewhat more eligible offer holders than size_mean.

## What would count as a surprise (flag to the lead if seen)

- Offers lost UP in size_mean, or entrants above 400% FPL up.
- R0 moving by more than 0.03.
- Any change in `flat`: that is a bug (the identity gates must be IDENTICAL).
- Employer premium + worker contribution not equal to the KFF total, or a worker contribution above total.

## What will be run, and reported old vs new

Session 14 config (`cm_params_from_config(config/s14.R)`), base file v4, one R process at a time (OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1): `analysis/p4_t2b_anchors.R <mode>` for flat, size_mean, size_bins (R0, 60437 permanent and S.3385 temporary coverage changes, firewall counts); `analysis/p4_offer_drop_decomp.R`-style entrant mix and cost by FPL band; `analysis/t3_family_glitch.R` (58313). Report: old (flat, this tree) vs new, plus the committed Session 14 values for reference.
