# Step 6 handoff (December 12, 2026)

Resume point for a fresh session. Read `PROJECT_STATE.md`, then this file, then the [Step 6 plan](step6_policy_modules_design.md).

## Committed on `v0.2-rebaseline` today (not pushed)

| Commit | What |
|---|---|
| `7291038` | Wave 0: shared flags, employer-offer composite registry, D88 hook |
| `d99f9ce` | Urban, RAND, MedPAC sources filed (`references/MANIFEST.md`, text extracts; PDFs gitignored) |
| `e7a36b1` | Step 5 addenda "sources filed": PO insured gain and ESI exit graded; buy-in take-up graded; RAND off-Marketplace scenario reported beside the PO band; Urban OBBBA comparisons reported only; MA ratio MedPAC 0.99/1.03/1.14 |
| `a17da0b` | Wave 1 G1 (`30_d88_hold.R`) and G2 (`29_pl119_switches.R`), reviewed; gates 45/45 before review fixes, both tests and the L fixture pass after |

## Uncommitted work in the tree (finish, review, gate, commit)

**G3, Medicare buy-in port** (`26_medicare_buyin.R`, `00_params.R` merged_65p lines, `test_params.R`, new `choice_model/tests/test_mbi_v02.R`, `run_gates.sh` line after the loop, addendum in `medicare_buyin_v02_score_decisions.md`). Reviewed; three fixes were requested and may be partly done (see status below):
1. Addendum provenance: disclose the exploratory single-pass run on L (2.55M take-up at a $13,189 loaded cost, 55+; one offer pass lost 0.81M offers); add a freeze rule (nothing set or changed after that run); compute and record the comparator design with `mbi_av_5564` under the committed AV rule; state the `mbi_lambda` value the run used (if not 0.1 in choice-index units, that needs the owner).
2. With offers on, ESI and net federal lines return NA with the note "offer/voluntary split not built".
3. Family bisection CV solver: stop if any row is unconverged after 200 iterations; add a hand-checked family with the composite to the test.
Before any buy-in score: run and test the full two-pass `mbi_solve` with offers on.

**G4, public option employer arm** (`28_public_option.R`, `15_transition.R`, new `choice_model/tests/test_po_v02.R`, `test_po_v02` in the `run_gates.sh` loop). Built by an agent; not yet reviewed. Status below.

### Status at handoff

- **G3:** all three review fixes done ([status note](step6_g3_status.md)). Comparator design `ma_integrated` (AV 0.808; ffs_bare 0.786, ffs_medigap 0.870); the exploratory run used `mbi_lambda` 0.1 in choice-index units. test_params, test_mbi_v02, test_mbi_member pass; fixture IDENTICAL. Logs in `choice_model/output/step6_g3/`. Next: reviewer confirms the fixes, full gates, commit.
- **G4:** built, NOT reviewed, NOT fully tested ([status note](step6_g4_status.md)). Parts 1 and 2 of `test_po_v02.R` pass on L; Part 3 (three full `score_policy` runs) was still running at handoff (log copied to `choice_model/output/step6_g4/` when it ends). Not yet rerun after the edits: `check_v02_fixture.R`, `test_public_option_choice.R`, `test_po_report.R`. Open items: gainers' base offer value includes the plan (one-line fix in `16_scenario.R`, serial); public employer coverage priced at private premiums in the exclusion line; the κ fix in `run_projection.R` is deferred to Wave 2.
- **Disclosure needed before any PO score:** a fixed-factor exploratory check on L showed about 16.4M people taking public employer coverage under `small_group`. The PO addendum must record that this number was seen, with a freeze rule like G3's. The number also looks implausibly large: diagnose it before scoring.

## Remaining Step 6 work

- **G5, MediKids** (after G3/G4 commit).
- **Wave 2 (serial edits):** `16_scenario.R` score_policy stop when `attr(elig_modifier, "needs_force_full")` is TRUE and `force_full` is not, plus the `chg_h` fix for families changed only through `mkt_sub_adj` (TODO in `29_pl119_switches.R`); §71302 in the projection; §71303/§71304 frictions in `04`/`08` (sizes fixed before any MKT run; units in the pl119 addendum); `run_projection.R:321` → `eo_kappa(prm_t, "perm")` plus gain universe for the PO.
- **Wave 3:** MediKids Route S with offers.
- **Scores:** five debates under L and A, envelope comparison, explain every miss; never refit.

## Owner rulings still open

1. Medicare buy-in "positive spillover" sign test (memo reason is backwards under 3:1 age rating).
2. MediKids memo crowd-out gate (25–55%): fail or not applicable (a universal program gives 0.8–0.9 by arithmetic).
3. Conditional: MediKids with offers off, only if the fallback triggers.

## Known results to carry

- G1 exploratory (default preset): the D88 hold shifts held members' ESI +0.156M against an expected under 0.03M; reported as a miss in the extension addendum.
- G2: the §71302 repeal reaches 0.12M against CBO's 0.2M; RD on L loses 1.03M (0.72M procedural).

## Process notes

- Owner allows two R processes at once. Agents share them through `bash <scratch>/rslot.sh Rscript ...` (two mkdir locks); recreate the wrapper in the new session's scratchpad if needed.
- Gates re-source `choice_model/R` for every test: no model-file edits while gates run.
- The owner has a staged rename (`docs/explainers/prompt_v0110_vs_v02.html` → repo root) and other uncommitted files (scorecard, Tier 2 comparisons memo). Leave them; commit through a temporary index (`GIT_INDEX_FILE=... git read-tree HEAD`, add files, commit, then `git reset -q -- <paths>`).
- Review loop: an Opus implementer per group, an Opus critical reviewer, owner rulings only where the two disagree.
- Speed (owner question): do not change calibrations for speed. Candidate work for Step 8 or before scoring: cache the calibrated base per calibration, make the fast scoring path safe (the §71302 gap), run L and A in parallel, split gates into quick and full tiers. The L fixture must stay identical.

### G4 Part 3 result (finished after handoff, 18:13)

`test_po_v02.R` passed in full (rc 0; log `choice_model/output/step6_g4/test_po_v02_run2_dev.log`). Its `small_group` score run on L (6,130 s) showed: benchmark −18.18%, employer offers lost 2.835M, firms buying the public plan for 14.52M of 101.98M holders. These numbers were seen before any graded PO score; the graded ESI-exit threshold is under 0.5M. Disclose them in the PO addendum with a freeze rule, and diagnose the employer arm (gainers' base value includes the plan; private-premium pricing in the exclusion line) before scoring. Do not tune anything to these numbers. One warning in the run: the silver CSR load loop missed 60 iterations at gap 7.3e-08.
