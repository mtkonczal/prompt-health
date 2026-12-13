# Step 6 handoff (December 12, 2026, end of day)

Resume point. Read `PROJECT_STATE.md`, `DECISIONS.md` row D90 (Step 6 scoped to a version 1 scorecard), then this file. The earlier version of this handoff is in git history (`92afc92`).

## Committed on `v0.2-rebaseline` (not pushed)

| Commit | What |
|---|---|
| `7291038` | Wave 0: shared flags, composite registry, D88 hook |
| `a17da0b` | G1 (D88 hold, Debate 1) and G2 (P.L. 119-21 switches, Debate 2) |
| `d441f80` | G3 (Medicare buy-in, Debate 4) and G4 (public option employer arm, Debate 3), with review fixes |
| `34ce5ea` | D90 and state update |
| this commit | G5 (MediKids evaluator, Debate 5) and Wave 2, each reviewed once; gates 49/49, v0.2 fixture IDENTICAL |

Status notes: [G3](step6_g3_status.md) · [G4](step6_g4_status.md) · [G5](step6_g5_status.md) · [Wave 2](step6_wave2_status.md).

## Where each debate stands

| Debate | Module | Before scoring |
|---|---|---|
| 1. Enhanced credits (A headline) | Done (G1) | Nothing blocking; Wave 2 leaves its baseline and scenario inputs identical |
| 2. P.L. 119-21 reversal | Done (G2, Wave 2) | Owner: §71303/§71304 sizes and the §71303 population; drift or aligned projection mode |
| 3. Public option | Done (G4, Wave 2 projection inputs) | Apply the speed fix; one end-to-end PO projection run |
| 4. Medicare buy-in | Done (G3) | Run and test the two-pass `mbi_solve` with offers on; M65 needs a 65+ cost source filed |
| 5. MediKids | Done (G5); Route S with offers deferred (D90) | Part 3 (`GATE_SCOPE=full` score run) once; no projection cost window yet |

## Results from this session

- **G4 employer arm diagnosis (exploratory).** The 16.4M public employer figure is design, not a bug: 31.9M ESI persons at firms under 100, about 54% choose the public variant (16.4% at equal price from s0, the rest from a 31% cheaper contribution under λ = 0.25). Disclosed with a freeze rule in the PO prereg.
- **Code errors fixed (disclosed by dated addenda):**
  - Gainers' base offer value included the policy in every eligibility and PO scenario on L and A. Now always the base world (no plan, no program, no eligibility change). On L, WR moves 1.245M weighted gainers by −$124 on average among those moved; RD 0.234M by −$262.
  - PO exclusion line priced public employer coverage at private premiums.
  - mBk did not build on L; the `neutral` and `donor_cell` brackets did nothing on L.
  - §71302 repeal alone silently dropped 11 family HIUs from targets.
- **Speed profile.** 94% of the slow PO runtime is family log utility computed for unavailable cells in `28_public_option.R`. Masking them was bit-identical in the profiler's tests and about 4.5x faster per evaluation. Patch copied to `choice_model/output/step6_profile/patch/po_evals.R` (untracked; if lost, the fix is to pass `A`/`Aq`/`AqE` and `active = w > 0` to the PO utility calls, lines ~236 to 327). Two further fixes (inner loop damping at ~:411; warm start of offer pass 2) change results only at solver tolerance and need a check on `small_group` first.

## Next steps, in order

1. Owner rulings: §71303/§71304 sizes and population; projection mode for the reversal.
2. Apply speed fix 1, fixture check, commit.
3. Wave 2 review should-fixes: make the force-full guard robust to wrappers that drop the attr (add `mkt_sub_adj` and `fpl_proj_mkt` to the fast-path comparison in `build_scenario_state`, `16_scenario.R:272`); extend the C2 changed-HIU check to WR and one MediKids modifier. Nits: `16_scenario.R:234` "TEST ONLY" comment; stale TODOs at `29_pl119_switches.R:166-170`.
4. End-to-end checks: MediKids Part 3, buy-in two-pass with offers, one PO projection.
5. Scores under L and A for all five debates; envelope comparison; explain every miss; never refit.
6. Version 1 scorecard, then the owner's reassessment.
7. Report earlier L and A results that combined an eligibility modifier with two-way offers old and new side by side (possibly the uncommitted Tier 2 comparisons memo).

## Process notes

- Two R processes at once, thread-pinned, through a two-slot mkdir lock (`choice_model/output/gates_2026-12-12/rslot.sh`; set `D` to the session scratchpad).
- Full routine gates take about one hour; no model-file edits while they run.
- The owner has uncommitted files (render_scorecard.R, validation scorecard files, Tier 2 memo) and a staged explainer rename. Commit through a temporary index and reset only the committed paths afterward.
- Per D90: one critical review per group; a second only for blocking fixes.
