# Cracking HISIM2: where we've been and where we are

Written 2026-11-27 (end of session 15d). This is the narrative. `PROGRESS_PLAN.md` is the living handoff (current state, decisions D1-D29, next steps, commands, log); read it first if you are picking up the work. Read this to understand how we got here and what we learned.

## 1. The goal

CBO scores health legislation with HISIM2, a microsimulation of health coverage for people under 65. CBO has not released it. We are rebuilding it from what CBO has published (documentation, partial SAS code, related repos, outputs) so we can estimate coverage effects before CBO scores a proposal and explain why CBO's numbers land where they do.

There are two standards of success. **Exact replication** where CBO published code and outputs. **A close replica** where it published structure but not parameters: build the documented structure, fit the free parameters to CBO's published scores, and judge the result on scores it was not fitted to.

## 2. How the work went

| Phase | Dates | What happened |
|---|---|---|
| Foundations | Nov 24-25 | Source library; CBO's premium growth model, CPS age/sex index and tax filing units replicated **exactly**; base file (CPS ASEC 2026 with taxes and eligibility from PolicyEngine, legal status, health spending, Medicaid undercount adjustment, CBO's population). |
| First choice model | Nov 25 | Singles (nested logit) and families (generalized nested logit); premium loop. First joint fit of price sensitivity (beta) and uninsured cost (theta). Found: almost no adverse selection under a MEPS-fitted uninsured cost, so the premium response was far too small. |
| Calibrating to reality | Nov 25 | Marketplace calibrated to CMS (base file v4): level to CBO's baseline, income mix to CMS. Credits then matched CMS to within 1%. CBO's 2021 utility form built; it did not fix the premium or employer misses. Premium-gap decomposition: the model's response is entry of entrants at about 0.8 of the pool's loss ratio. |
| Employer offers, real plans | Nov 26 | Employer offer response built (fitted to CBO's employer decline); silver-only cost-sharing loading; real 2026 plan prices and designs from CMS; wealth-based uninsured cost tried (not the lever). Joint refit made these the defaults. |
| Projection years, Medicaid | Nov 26 | Projection 2027-2036 built and aligned to CBO's Medicaid and marketplace paths. Medicaid and off-exchange misses diagnosed, then fixed together (Medicaid appeared closed; off-exchange improved, not closed). **Update 2026-11-28 (D36r): CBO counts coverage changes from legislation by primary source; on that count the model's +0.50M Medicaid gain equals CBO's, but it rests on compensating errors (the family-glitch test misses 4.7x on the same count), so it is unvalidated, not a match.** |
| Cost, held-out scores, drift (session 15) | Nov 26-27 | Five parallel agents: cost matching, two more held-out scores (family glitch, premium-index rule), a transition layer for temporary policies, projection drift, a plan-generosity adjustment. |
| Diagnostics and targeted tests (15b, 15c) | Nov 27 | Why cost, premiums, glitch and the outside-marketplace path miss; then four tests (comparator, price vintage, family segment, consistent cost-sharing rule). |
| Joint refit under a protocol (15d) | Nov 27 | A refit with its fit targets and held-out scores fixed in writing before the run. All four fit targets converged together. |

## 3. What we can claim now

- **Exact:** the premium growth model, tax filing units, CPS age/sex index, and our choice formulas against CBO's SAS code in unit tests.
- **Fitted (matches by construction):** the 2026 coverage baseline; insured and employer effects of the permanent extension (60437); the employer effect of the extension through 2028 (S.3385); insurers' base loss ratio.
- **Out-of-sample matches:** S.3385's insured, marketplace and Medicaid effects; 60437's marketplace; Medicaid/CHIP in both (closed by a consistency fix, not a fit; **downgraded 2026-11-28, D36r: equal to CBO on CBO's primary-source count, but unvalidated because it depends on compensating errors**); credits per enrollee against CMS data; the year-by-year insured path of the permanent extension.
- **Misses, with diagnosed causes:**
  - *Credit cost per person:* part price vintage (CBO's baseline predates the 2026 premium jump), part entrant mix (too many entrants under 400% FPL, too few above).
  - *Benchmark premium response:* short of CBO by 2 to 3 points at the defaults; the joint refit closed most of it.
  - *Family glitch response:* too large, because the base misfits the exposed family segment.
  - *Outside marketplace:* the model has no channel moving marketplace losers into outside plans; the sign is wrong in the projection years and in the latest refit.
  - *Medicaid gain from the glitch fix:* a labeling channel for children flagged as public-coverage eligible (2026-11-28: confirmed as a counting artifact for children with both ESI and Medicaid; +0.05M vs CBO +0.1M on CBO's any-source count, D35).

Where the latest numbers are and what they are against: `PROGRESS_PLAN.md` section 0 and the "Latest version" and "Match charts" tabs of `checkpoint_2026-11-26.html`.

## 4. What we learned about the problem

1. **The premium response is a selection-structure question.** All of the model's premium response comes from the uninsured cost (theta); state pools, age bands, the 2021 utility form and the income shape of the debt cost do not change it.
2. **CBO's employer decline is mostly employers dropping offers**, not households switching. The household model alone gets about a third of it.
3. **Medicaid and outside-marketplace misses were code-level inconsistencies**, not structure: singles' credit test differed from families', and outside plans were not dominated by on-exchange plans for credit-eligible units.
4. **Plan generosity does not replace the 11% spending scale-down.** With the federal induced-utilization factors verified from CMS (the values we recalled were wrong), the base loss ratio goes up, not down, because most silver enrollees are in the 94% cost-sharing variant. Any rule that returns it to insurers' 1.03 needs a tuned reference plan, which is another stand-in.
5. **The 2021 utility form does not fit better** than the 2019 form, even with real plans and silver loading.
6. **Cost misses were credit size per person, not who enrolls**, and price vintage explains part but not all of it.
7. **Which comparator you use moves conclusions.** CBO's cost table is annual averages over ten years; dividing the decade by 9 or 10 changes the miss from 31% to 45%.

## 5. What is soft, and what to be careful about

- **Held-out scores are not as independent as they look.** We designed the segment calibration and the vintage test after seeing the glitch and cost misses. A good result there is weaker evidence than a prediction made blind. The premium-index rule is within rounding, so it carries little weight.
- **The latest cost match is partly offsetting errors** (too many cheaper entrants, too few expensive ones). Do not read it as solved.
- **The latest refit's price was large:** the uninsured-cost dial rose 76% and the temporary employer dial halved; marketplace got slightly worse and outside marketplace flipped sign.
- **The 0.89 price-vintage scale is a judgment** from CBO's benchmark growth, because CBO's June 2024 baseline is not in the repo.
- **CBO's internals are not replicated.** Where CBO's inputs are private we fit parameters. We replicate its results, not its code.
- **Owner-fixed stand-ins remain:** `spend_scale` 1/1.1253 (D1), the reference plan generosity, the 2026 start of the transition layer (an input matched to CBO).

## 6. How we worked (what to keep, what to avoid)

**Keep**
- Every new piece is a switch that is off by default, with a bit-identical identity check against the committed code before and after.
- Fit targets and held-out scores written down before a fit runs (D28), so no score migrates into the fit mid-run.
- Parallel agents with one report each and a shared rules file; the lead verifies reports against the CSVs and merges the docs.
- Diagnose before building: most fixes that worked were found by decomposition first.
- Report both comparators when a document is ambiguous.

**Avoid (costs we paid)**
- Quoting remembered constants (CBO factors and a benchmark figure were wrong or unverified): verify against the source.
- Launching long runs twice, or leaving a non-converging calibration running (about an hour lost by one agent).
- Editing a script while a run reads it; running more than about three model processes on the 16 GB machine (it swaps).
- Treating an agent's early hand-back as completion: several handed back while their runs were still going.

## 7. Where we go from here

**Immediate (in `PROGRESS_PLAN.md` section 0, next steps):** the entrant mix (under and above 400% FPL), the outside-marketplace channel, the Medicaid channel for flagged children, refit of the transition layer and projection baseline under the new configuration, and an outside review.

**Decisions that are the owner's:**
1. Whether the latest configuration (config A: premium scale 0.89, spending scaled with it, segment calibration, theta 0.0528) becomes the default.
2. Whether to republish the write-up to the existing artifact.
3. Continue the replica or fork the choice module with external calibration. The current evidence favors continuing; revisit after the entrant mix and outside-marketplace work.

**A suggestion:** test the model in the other direction (policies that remove coverage, such as Medicaid losses and work requirements, with CBO scores in `references/cost_estimates/`). Every strong match so far is about extending the enhanced credits. A structure that holds in both directions is a stronger result than another refit on the same policy.

## 8. Where things are

| What | Where |
|---|---|
| Living handoff, decisions D1-D29, commands, gotchas, log | `PROGRESS_PLAN.md` |
| Model description, fits, validations, session-by-session tables | `choice_model/README.md` |
| Time and cost log | `timeline.md` |
| Write-up with charts (tabs: Latest version, Match charts, others) | `checkpoint_2026-11-26.html` (published earlier at the artifact link in `PROGRESS_PLAN.md`; the latest edits are not republished) |
| Per-agent reports for sessions 15-15d | `choice_model/output/session15*_report.md` |
| Which CBO scores to match next | `references/score_matching_inventory.md` |
| Other models' estimates (Urban, RAND, KFF) | `references/other_model_estimates.md` |
| The two handoff lists written for other AIs | `second_next_steps.md`, `DeepSeek_second_round.md`, `session15_agent_rules.md` |
