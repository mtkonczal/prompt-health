# Medicare buy-in score, v0.2: decisions (D28, D74, D85)

Registered December 12, 2026 for roadmap Step 5. The v0.1.10 registration (`mbi_55_prereg.md`, three addenda; results `docs/research/results/mbi_55_results.md`) stays as written. Companion: `medicare_buyin_v02_score_expectations.md`.

## Calibrations

- **L:** `v02_literature.R`, SHA-256 `88c95418fc8a4ec4e2fa5999baaa5ccd718b096d35a2c4ab70893e6491c87935`, β 58.0942 (D89), D87 code.
- **A:** β per `v02_anchored_2026.R` once locked (D85). If A does not exist, L runs and the A column is marked absent.
- **Headline: L.** The comparators are equilibrium estimates of a permanent program, and the graded quantities (take-up, pool spillover) turn on selection between two community-rated pools, which is a steady-state question (D84). A is reported beside every number.

## Policy and scenarios

Lawfully present people at the minimum age through 64; buy-in community rated within its pool; premium tax credits usable on the buy-in (`mbi_ptc_elig = TRUE`); CY steady state on the 2026 base, current-law credits, ACA premiums and the buy-in premium solved jointly; employer offers on.

| Arm | Ages | Pool | Design | Role |
|---|---|---|---|---|
| S55 | 55–64 | standalone | comparator design (below) | graded |
| S50 | 50–64 | standalone | comparator design | graded |
| M65 | 55–64 | merged with Medicare 65+ | comparator design | reported only (no filed 65+ cost source) |
| D55 | 55–64 | standalone | the two designs not chosen; `ma_integrated` at MA payment factors 1.00, 1.08, 1.14, 1.20 | reported |

**Comparator design, by a rule fixed now.** Urban's arm is FFS at 85% AV and RAND's FFS at 80% AV (both UNVERIFIED). The comparator design is whichever of `ffs_bare`, `ffs_medigap` and `ma_integrated` has a computed AV (on the 55–64 eligible population, at the reference, before any buy-in run is read) closest to 82.5%. AV is an input computed from the design's cost sharing, not an outcome. The chosen design and every design's AV are recorded in a dated addendum before the first scored run; the other designs are reported as D55.

## Envelope

**Verified (repo):** none. No CBO score of a 50–64 or 55–64 buy-in is in `references/`. CBO 56620 describes Medicare buy-in proposals (S. 470) without estimates.

**UNVERIFIED, reported only** (memo Part I §3, citations 55, 57, 64; no PDF in `references/`). These stay reported only unless filed in `references/` with `MANIFEST.md` updated and a dated addendum committed before this debate's first run; filed after any run, they stay reported only:
- Urban (citation 57, "Rationalizing a Medicare buy-in policy that builds on the ACA"), 50–64 standalone FFS 85% AV: 2.1M buy-in (1.9M from ACA), +176k insured at 50–64, −110k under 50, +$95M federal.
- RAND RR-4246, 50–64 standalone 80% AV: 6.0M buy-in (range 2.8M to 7.0M), about 1M from uninsured, higher ACA premiums for people under 50; merged 65+ pool premium $15,924, take-up 1.4M.
- MedPAC March 2026, Chapter 12: Medicare Advantage spending 114% of FFS.
- To verify: file the three PDFs in `references/` (MANIFEST updated) and read the cited tables.

## What is graded (L headline, A beside it; envelope items reported only unless filed under the rule above)

1. **Take-up:** S55 within 1.5M to 5.0M (memo band); S50 within 2.1M to 7.0M (Urban's 2.1M to the top of RAND's 2.8M to 7.0M range).
2. **ACA pool spillover, comparator design: PENDING OWNER RULING** (sign test kept or dropped). The memo's gate requires remaining ACA premiums to rise, citing older enrollees as net pool contributors. Under 3:1 age rating, 55–64 enrollees are net recipients of the cross-subsidy, so removing them lowers premiums per age unit; only health selection into the buy-in can raise ACA premiums. Whatever the ruling, the sign and its decomposition (age composition against health selection) are reported.
3. **Merged pool:** M65 is reported only, including the direction (take-up below half of S55's), until a 65+ Medicare cost source is filed in `references/` under the rule above.
4. Reported: dUN, dESI (offer response on), dMKT by age band (under 50, 50–54, 55–64), federal cost by line, the design arms.

No refitting. Non-convergence or unraveling of a standalone pool is a result, reported as such (v0.1.10 addendum rule kept). A miss gets a mechanism.

## Module behavior the score assumes (Step 6, default off, own tests)

- **2021 log utility.** `26_medicare_buyin.R` stops unless `utility_form == "2019"` (line 534). It must be ported, with a test that the buy-in composite reproduces the base when the buy-in is unavailable.
- **Employer offers.** Connect the buy-in to `11_employer_offers.R` so offers respond (early retirees and small firms).
- **Merged 65+ pool (build).** The existing `pooled_65p` sets the premium at the loaded cost of all eligible people with a federal backstop; it is not a pool merged with Medicare beneficiaries 65 and over. M65 needs the 65+ cost per beneficiary as an input. No filed source gives Medicare cost per beneficiary 65 and over (the NHEA age and sex files under `data/raw/nhe/` end in 2020 and are not a Medicare-priced per-beneficiary series). A CBO Medicare baseline or the Medicare Trustees Report filed in `references/` would supply it. Until then M65 is reported only.
- `mbi_ma_pay_ratio` for `ma_integrated` (1.14 is UNVERIFIED, so the factor is run as a reported bracket); `mbi_min_age = 50` checked against the MEPS 55–64 service shares (the share file covers 55–64 only; 50–54 need their own or a stated assumption).
- The D87 gate stays re-applied in the buy-in composite (D86 Addendum, peer review).

## Addendum (December 12, 2026): sources filed

Urban, RAND and MedPAC sources are now filed (`references/MANIFEST.md`, section "Step 5 preregistration sources", commit `d99f9ce`). Under the rule above, this addendum takes effect only if committed before this debate's first run; if any buy-in run precedes its commit, every item below stays reported only. The text above is not changed.

**Moves from reported only to graded:**
- **Item 1, take-up.** S55 within 1.5M to 5.0M; S50 within 2.1M to 7.0M. Sources: Urban (Garrett, *Rationalizing a Medicare Buy-In Policy for Adults Ages 50 to 64 That Builds on the ACA*, Feb 2021), 2.1M enrollees in an FFS-based plan at 85% AV with its own risk pool (`references/external/urban_mbi_103577/Urban_Rationalizing_Medicare_buy-in_builds_on_ACA.pdf`, PDF pp. 4 to 5); RAND RR-4246 (2019), 6.0M, range 2.8M to 7.0M, at 80% AV in a separate pool (`references/external/rand_rr4246/RAND_RR4246_Medicare_buy-in.pdf`, PDF p. 8, p. 29). The 82.5% AV target of the comparator rule is the midpoint of these two filed values.

**Still not graded:**
- **Item 2, ACA spillover sign: still PENDING OWNER RULING.** RAND's direction is now verified: bronze premiums +9% (range 2% to 10%) and under-50 enrollment −100k to −800k (RR-4246 PDF p. 10). Filing confirms what RAND found; it does not settle whether the sign is a gate, which the text above ties to health selection, not age rating.
- **Item 3, M65.** RAND's merged pool (premium $15,924, take-up 1.4M; RR-4246 Appendix D, Table D.1, PDF pp. 60 to 61) is filed, but M65 was made reported only for a missing model input (Medicare cost per beneficiary 65 and over), not for the comparator. It stays reported only.
- Urban's +176k insured at 50 to 64, −110k under 50 (PDF p. 5), +$95M federal (PDF p. 7), and RAND's about 1M from uninsured (PDF p. 42): reported beside S50, as registered.

**Correction: MedPAC's 114% and `mbi_ma_pay_ratio`.** MedPAC Table 12-6 (`references/external/medpac_mar26_ch12/2026-03_MedPAC_March_report_Ch12_Medicare_Advantage_status.pdf`, PDF p. 33, printed p. 373; text p. 34) puts 2026 MA payments at 114% of FFS as **99% before coding intensity (+4 points) and favorable selection (+11 points)**. It is what Medicare pays plans relative to FFS spending for the same enrollees, not a per-person cost-of-care markup. Used as `mbi_ma_pay_ratio`, which scales the buy-in plan's cost of care, 1.14 would double count selection (the buy-in model generates its own selection between pools) and would price coding intensity, a payment artifact, into a premium. The cost-of-care reading of the same table is about 0.99, or 1.03 if coding is counted. The memo's 1.08 to 1.20 sensitivity range does **not** come from this chapter and has no filed source.
- **What the score uses:** the D55 `ma_integrated` arm runs `mbi_ma_pay_ratio` at **0.99** (central; MedPAC's filed cost-of-care value, before coding and selection), **1.03** (adds coding intensity) and **1.14** (MedPAC's total payment ratio, including coding and favorable selection; kept because the memo names it). The registered 1.00, 1.08 and 1.20 are replaced; 1.08 and 1.20 had no source. The arm is reported only, so no graded item depends on it, and this defines inputs before any run. The AV rule is unaffected: AV comes from cost sharing, not from the payment factor.
