# Project State (`PROMPT`)

**Last updated:** 2026-12-09 (v0.2 rebaseline started). Keep under 80 lines; overwrite in place. The previous long version is at `docs/archive/logs/PROJECT_STATE_2026-12-07_pre-slim.md`.

**Active on `v0.2-rebaseline` (D76):** The [top-level rebaselining folder](rebaselining/README.md) houses the [original memo](rebaselining/prompt_rebaselining.md) and all four phases. Start with [Phase 1 foundation and priority fixes](rebaselining/prompt-rebaseline-01-foundation.md) and use its exit gate before advancing. D77 sets voluntary employer ESI cash-out to zero and separates employee pretax deductions. `archive/v0.1.10-d72` points to `6aee801`. The v0.1.10 public-option batch remains deferred. The entries below record the archived model's results and finish line.

## Direction (owner, 2026-12-07)
Stop extrapolating from the 2026 vantage point. First ask whether PROMPT, given the inputs CBO had at the time, reproduces what CBO found. Converge on a scorecard of strengths and weaknesses across the CBO estimates we hold, then build the grid. No more open-ended D34 diagnostics.

What we can and cannot claim from 60437 (June 2024, permanent extension), agreed with an adversarial reviewer:
- **Coverage is not a test.** Insured +3.4M and employer -3.5M are fitted (`beta`, `kappa`). Marketplace +6.9M is mostly forced by the coverage identity; only the split among marketplace, Medicaid and outside-marketplace nongroup is informative.
- **Cost and entrant composition are held out:** PTC cost, the FY deficit path (Table 2), new enrollees and credits by FPL band (Table 3).
- **Our 2026 inputs contaminate the comparison:** the 2026 current-law schedule (9.96% cap vs CBO's 8.65-9.11%), 2026 premiums, the Feb 2026 baseline (P.L. 119-21), and 2026 microdata mapped to the post-expiration CMS pool.
- **Allowed claim after a pass:** "Given approximations to CBO's June 2024 schedule, premium level and baseline (2026 microdata), and with its coverage totals fitted, PROMPT's FY2028-34 net federal cost is within X% of 60437 and its entrant composition within Y." Never "replicated CBO's methodology."

## Now

**Done: 60437 static vintage test (`c4d4b67`, results `docs/research/results/vintage60437_static_results.md`).** Stop rule failed on all three items, as predicted. At CBO's June 2024 schedule and premium level with `beta`/`kappa` refit to +3.4M insured and -3.5M employer: below-400% entrants 4.09M (CBO 3.40M), 400%+ entrants 2.20M (CBO 3.47M), share 35% (CBO 51%), 400%+ credit per entrant $4,204 (CBO $2,692, 1.56x). The schedule vintage explains the old below-400% excess only before the refit; hitting CBO's insured total at CBO's inputs needs 61% more `beta`, which brings it back. Net federal $29.2B ($27.2-31.2B over the premium band) is near CBO's roughly $31B through partly offsetting gaps. Not tested: microdata vintage and alignment to CBO's June 2024 baseline. Refit parameters are vintage-specific (beta +61%, kappa +36%, theta +63%; kappa and theta confounded by claims scaling). Alignment arm (`11e4ca5`): raising the base marketplace +2.0M barely moves composition; the refit hit the theta box. D34c (owner): bounded, not resolved; misses are stated limitations.

**Done: 2026-34 path (`cda8617`, results `docs/research/results/vintage60437_path_results.md`).** Level indeterminate (low), growth pass. Gross credit change 2028-34 $302B against CBO's $346B (deficit allocation, 0.87) or $334B (outlay allocation, 0.90); CBO lies above the whole premium-knob range. Growth 5.7%/yr against CBO's 4.8-5.1%. Insured +3.3M and employer -3.1M on the path without refitting. The low level is the predicted, signed effect of not imposing the 2024 vintage's marketplace level (about 3M higher); closing it needs parameters fit to an aligned base, which do not exist (A3 hit the theta box). Base R jumps to about 1.10 from 2027 (registered surprise).

**Done: 61734 path, `d72` as is (`d6f365f`, results `docs/research/results/vintage61734_path_results.md`, with the scorecard so far).** 2028-35: insured +3.75M vs 3.66M (pass), benchmark -7.3% vs -8.2% (pass; both registered surprises), gross credit $496B vs $363-365B inferred (fail, 1.36 high), growth 7.1% (pass; 5.4% net of the base-level channel, at CBO's rate). Level sources named, not sized: 2026 premiums, the P.L. 119-21 eligibility gap, insured rising to +4.0M. The two cost levels bracket CBO (0.87-0.90 at 2024 inputs, 1.36 at 2026 inputs); growth is right in both.

**Done: P.L. 119-21 sec. 71301 bar (`cdb1731`, default OFF, `ptc_bar_71301_from`; OHSS cell shares, 3.62M barred).** On the aligned 61734 path it moves insured -0.07M and gross credit by -0.1%: alignment to CBO's post-2025 marketplace level replaces the barred enrollees, so the eligibility gap is not a source of the 1.36 level gap. Sec. 71302 not modeled. **Premium arms (`1a15598`):** gross falls about 1.6% per 1% of benchmark (1.25 at 0.95, 1.12 at 0.89), but CBO's own January 2025 to February 2026 revision (62380) points to a matched 61734 scale of about 1.0-1.03, so premiums explain little or none. The 61734 level gap is most likely the D34 composition miss in dollars (credit per 400%+ entrant 1.6x CBO's) plus the insured gain rising to +4.0M; model 2026 baseline credits ($102B) match CBO's ($105B).

1. **Done: CBO comparison (item 3, `091c541`, `docs/research/results/cbo_comparison_results.md`).** 61734 net FY2028-35 $405B vs $294B (fail, 1.37; same factor as gross, so the gap is the credit level); S.3385 2028 insured 4.06 vs 4.0 and benchmark -8.9% vs -9.0% pass, marketplace 5.50 vs 6.2 fail narrowly, net CY2027-28 indeterminate. All expectations held. **CBO-style letter** for the permanent extension with comparison and strengths/weaknesses annexes: `docs/research/results/cbo_style_memo_permanent_eptc.md` (ten-year deficit $475B vs CBO's $350B). Grid done (`grid_results.md`).
0. **Current project (owner, 2026-12-08): public option as a plan people choose.** Model on main (`dc3f378`, full gates passed); rulings `docs/research/decisions/public_option_design_rulings.md`; pre-registration `ccf1073` (`public_option_score_decisions.md`, `_expectations.md`); reporting outputs `79804c9` (current gates passed). **Registered batch not run: stopped by the owner to run later** (about 8 h, one R process). To run: `bash choice_model/ops/run_po_score.sh all`, then `choice_model/analysis/po_score_tables.R`, then the results memo against the registered ranges and the letter. An unregistered 2028 smoke (H1, current-law pairing) saved more than the registered ranges (convention -$14.5B, bound -$6.3B): expect a miss, report it, do not tune. Finish line items 4-6 follow.
2. **Gate issue, diagnosed (`docs/research/results/ident_d72_locale_diagnosis.md`, uncommitted):** `ident_d72` fails only in shells without a UTF-8 locale (the serialize header records the encoding); no model output changed. Owner to rule on the fix (recommended: normalize the header in `mat_md5()`). Until then run gates with `LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8`.
3. **Latent defect:** `proj_align()` changes only `F$cal$shift`; a delta-based rebuild (offer_two_way, `build_scenario_state` modifiers, MediKids family alt) would drop the family alignment. Not hit by the default path or the sec. 71301 bar (applied to the person file before each year's build). Fix by adding the constant to `F$cal$delta`.

## Model version

Current: **PROMPT v0.1.10** = preset `d72` (D73, adopted 2026-12-06). Previous: v0.1.9 = `s14` (`aa74f84`). First release will be 0.2 or 0.3. Cite the version in every result. No git tags until release (D75).

## Goal

Get PROMPT to a state where it makes sense to bring in an outside human reviewer and funders: an experimental model that scores a family of enhanced-credit options, with honest ranges and a CBO comparison tested at CBO's own vintage.

## Finish line: the "human-ready" enhanced-credit package

Done when all six exist, from one named commit with a version number:

1. **Vintage test and scorecard.** 60437 at June 2024 inputs (static and path done), 61734 (path done) at 2026 inputs, one row per CBO estimate: what was fitted, what was held out, hit or miss.
2. **Scenario grid.** Current law vs low, medium and high extensions plus full ARPA/IRA. Insured, marketplace, Medicaid, employer, uninsured, benchmark premium, gross PTC and net federal cost by FPL band. Static 2026 and a 2026-34 path.
3. **CBO comparison** of the full-extension arm against 61734 and S.3385 on matched windows.
4. **Ranges.** `beta` target vintage (D40), 2021 log utility, `v5_notrim` base, vintage-fit parameter shift from item 1.
5. **Methods note and limitations**, including the D34 misses stated as limitations.
6. **Reproducibility:** one commit and version number, config file, no environment variables.

## Owner decisions still open

- **D34:** closes when the vintage test reports; remaining misses become limitations.

## What the model already shows (v0.1.10, static 2026, 2026 inputs, full enhanced vs expired)

| Outcome | PROMPT | CBO | Status |
|---|---:|---:|---|
| Insured | +3.39M | +3.4M (60437) | Fitted (`beta`) |
| Employer coverage | -3.50M | -3.5M | Fitted (`kappa`) |
| Marketplace | +6.66M | +6.9M | Mostly forced by the identity; at CBO's inputs +6.28M (9% low) |
| Medicaid | +0.48M | +0.5M | Held out, hit (partly via `kappa`) |
| Outside-marketplace nongroup | about -0.25M (derived) | -0.5M | Held out, miss |
| Insured, temporary (S.3385) | +3.89M | about +4.0M | Held out, narrow miss |
| Benchmark premium | -5.1% | -7.6% | Held out, short |
| Gross PTC | $48.6B | about $39.4B | Held out, high, 2026 inputs |
| 400%+ entrants (premium scale 0.89) | 1.98M | 3.85M | Held out, miss; credits 1.6x CBO's |

## Parked

MediKids, Medicare Buy-In at 55, D34 hypothesis queue (`docs/research/results/d34_working_notes/`), ICHRA and exclusion caps.

## Gates

- Default `d72` must stay bit-identical: `GATE_SCOPE=current bash choice_model/ops/run_gates.sh <scratch>`.
- Full suite before a release or re-baseline (about 45 min). Last full run: D73, all IDENTICAL.

## Where things are

Rules: `AGENTS.md`. Rulings: `DECISIONS.md`. Model code: `choice_model/README.md`. Results: `docs/research/results/`. Owner's view: `path.html`.
