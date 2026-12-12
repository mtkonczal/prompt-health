# PROMPT v0.2 release roadmap (Phase 4)

[Index](README.md) · [Phase 3](prompt-rebaseline-03-calibration-and-backcasts.md) · [Phase 4 memo text](prompt-rebaseline-04-triangulation-and-release.md) · [Owner rulings](../DECISIONS.md)

**Adopted December 11, 2026 under D84 to D86.** This file governs the remaining v0.2 work. Where it conflicts with the Phase 4 memo text, this file wins. The memo text still supplies the five policy debates, their benchmarks and pass criteria, the stress tests and the release package.

## Where we are

Phase 3 is closed (D84). Tier 1 passed 6 of 6. The Tier 2 misses stand as graded fails in the record and are not refit in the literature calibration. Exploratory work found why: the model reproduces its two literature studies, and those studies are about four times as price sensitive as 2026 enrollees were (A1). The θ map ruled out the cost of going uninsured as a fix: θ = 0.25 made the 2026 response larger, and at θ = 1 no β reproduces CommCare ([memo, addendum](../docs/research/results/expiration_mechanisms_2026-12-11.md)).

## What v0.2 is

- **A steady-state model.** Its behavioral fit comes from responses that are mostly long run. Year-one responses to a large price shock are out of scope. The methods note says so and shows the 2026 miss.
- **Two named calibrations, reported side by side (D85):**
  - **L, literature.** `choice_model/config/v02_literature.R`, SHA-256 `9ce8923c...d079`, β = 58.62. Fit to CommCare and Tebaldi.
  - **A, 2026-anchored.** Same config except β, which is solved so Backcast 1 gives the observed −18% individual-market change. θ, κ and the nest parameters stay at L's values. A fails CommCare by design (expected near −22% against the −27% to −24% band) and the record says so.
- Every reported coverage and cost score shows both L and A. For the enhanced-credit extension, A is the headline and L is the high end of the coverage effect. Each other debate names its headline in its preregistration.

## Order of work

Do these in order. Each step names what closes it. Don't start a step before the one above it closes, except where marked parallel.

### Step 1. Housekeeping (hours)

- Commit the Phase 3 exploratory work with explicit pathspecs: scripts 08 to 10, their CSVs in `results/validation_v2/exploratory/`, the expiration mechanisms memo, and the θ map addendum.
- **Closes when** the working tree has no Phase 3 files left uncommitted.

### Step 2. Family Medicaid/CHIP fix (D86; target 1 to 2 days)

- **Problem.** When enhanced credits expire, family Medicaid/CHIP mass falls 0.42M, mostly at 100–200% FPL. Families leaving the Marketplace move to the all-uninsured alternative (`UN` in `fm_member_cover()`, `choice_model/R/08_family_utility.R`), which takes Medicaid-eligible children off Medicaid. Eligible-but-uninsured children do exist, so this is a design question as much as a bug.
- **Do first:** a one-page design note in `docs/research/designs/` that states the fix, why it is behaviorally defensible, and the test. Owner approves the note before code changes.
- **Then:** implement, add a test to `choice_model/ops/run_gates.sh`, run all gates, and rerun Backcast 1 and 2 side by side with the graded record. The graded record does not change. The D81 2027 forecasts stay graded as frozen.
- **Time box, same ruling:** spend at most one day confirming the `fm_observed_alt` zero-score tie (0.83M assigned uninsured; [memo](../docs/research/results/base_composition_diagnostic_2026-12-11.md)). Fix it in the same change if confirmed. Otherwise document it and move on.
- **Closes when** gates pass, the side-by-side table is written, and expiration no longer cuts Medicaid/CHIP mass among eligible members by more than 0.05M. *Amended under D88: eligible members' uninsured mass within families with an enrolled child rises by no more than 0.01M; the total change is reported with its decomposition.*

### Step 3. Lock L on the fixed code and create the v0.2 fixture (hours)

- Record the post-fix commit as L's model version. Create the single v0.2 regression fixture for L (D78). Replacing it later requires an owner ruling.
- **Closes when** the fixture is committed and the gates pass against it.

### Step 4. Build and lock calibration A (D85; about 1 day)

1. **Preregister first:** `docs/research/preregistrations/calibration_a_decisions.md` and `_expectations.md`. State the target (Backcast 1 individual market = −18.0%, KFF June 2025 to June 2026), the root-finding rule (bracketed scalar search on β, tolerance 0.1 pp), what is held fixed, and expected values: β near 40, CommCare near −22% (fail), Marketplace above 400% FPL weaker than L's −31.4%.
2. Solve β on the 2025 base with premiums re-solved, as graded. Write `choice_model/config/v02_anchored_2026.R` with its own `.sha256`. L's config is never edited.
3. Report A's Tier 1 moments, Backcast 1 by FPL band, metals, and Backcast 2 next to L. A's Backcast 1 is a fit, not a test.
4. **Freeze A's 2027 forecasts** on the D81 targets (CMS Early 2027 effectuation, KFF June 2027, work-requirement states) before any 2027 data are published. Those and ARPA (when a pre-ARPA vintage exists) are the only places A gets graded.
- **Closes when** A's config is committed with its hash and its 2027 forecasts are frozen.

### Step 5. Preregister the policy scores (D28; hours per debate)

- For each of the five debates in the Phase 4 memo text, commit `*_decisions.md` and `*_expectations.md` before running: scenario definitions, L and A, the headline calibration, the institutional envelope it is compared against, and mechanism-level expectations.
- **Closes when** all five pairs are committed. A debate's runs may start once its own pair is committed.

### Step 6. Policy modules and scores (bulk of the phase)

- Build the structural additions the memo lists for each debate (Workstream D): the P.L. 119-21 reversal switches, employer-open Public Option with its three-year take-up ramp, Medicare Buy-In integration, and native MediKids projection. Each module is default-off and needs its own test before its scores are used.
- Score each debate under L and A. Compare against the CBO, Urban and RAND envelope without refitting either calibration. A miss gets a mechanistic explanation, not a parameter change.
- **Closes when** all five debates have L and A scores, the envelope comparison, and a written explanation for every miss.

### Step 7. Stress and uncertainty

- Premium fixed point converges to the same root (< 1e-6) from starting factors 0.80 and 1.20; full subsidy repeal runs without NaNs.
- The memo's five-arm fan runs around L (central, β ±20%, κ ×0.5 and ×1.5, structural variant). A is reported as its own named row, not folded into the fan.
- **Closes when** every headline score emits the fan plus the A row automatically.

### Step 8. Release

- `manifest_v0.2.json` with SHA-256 of every input and both configs; tag `v0.2.0`.
- Methods and validation note: the Tier 1 fit, every Tier 2 result as graded, the two calibrations and why, A1 as a documented transport limitation, and the stated limitations (400%+ base excess, results by income near the 400% cliff, metal switching, steady-state scope).
- **Closes when** the tag exists, the manifest verifies, and the note is committed.

### Parallel, not blocking: scope a v0.3 carry-over revision

Answer three literature questions, with no compute: how long CommCare's price cutoffs had been in place by fiscal 2011; whether Tebaldi's identifying variation is persistent or year to year; and how auto-renewed Marketplace enrollees pay after a premium increase. If the answers support a short-run versus long-run reading, write a v0.3 design. Nothing from this enters v0.2.

## Not in v0.2

- No change to θ, κ or nest parameters in either calibration.
- No carry-over, inertia or switching-cost mechanism.
- No further diagnostics on the 2026 response, the 400%+ base composition or metal switching. Each is a stated limitation.
- No third calibration. A new one needs an owner ruling.

## Rules that bind every step

- Name the step a task serves before starting it. A task that serves none needs the owner's approval.
- A diagnostic needs a stated stop rule and is labeled exploratory (D74). Never use it to change a parameter.
- Never refit to a held-out score (D28). After D85, the held-out tests are the D81 2027 forecasts and ARPA, for both calibrations.
- Report misses plainly, old and new side by side.
- One R process at a time, prefixed `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1`, with `data.table::setDTthreads(1)`. Never edit a running script.
- Never edit `base_file/R/06_taxes_eligibility.R` or run R in `references/code_releases/github/`.
- Commit with explicit pathspecs. Keep `PROJECT_STATE.md` under 80 lines and current.
