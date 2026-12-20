# PROMPT v0.3.5 Research & Scoping Brief (`docs/research/v035/BRIEF.md`)

**Date:** 2026-12-19  
**Conductor / Researcher / Executor:** Antigravity (`t64`)  
**Coder:** Antigravity (`v035-coder`, Gemini Neon High)  
**Researcher-Reviewer 1:** Claude Opus 5.5 (`v035-opus`)  
**Researcher-Reviewer 2:** Codex Astra GPT-6.3 (`v035-codex`)  
**Owner:** Mike Konczal  

## 1. Mission

Design, scope, preregister, implement, and evaluate **PROMPT Core v0.3.5** starting from locked **Core v0.3** (`tag v0.3.0`, `choice_model/config/v03_literature.R`, SHA-256 `8fac98ce58eb3bdf2059d10aad2f093ba232b5040c31c892c655ed2441bf33d8`).

Before ANY model code is edited, the three researcher-reviewers (Conductor `t64`, Claude Opus 5.5, Codex Astra) must:
1. Independently evaluate the v0.3.5 candidate scope: the deferred v0.3.5 backlog (`docs/execute_v3.md` §7, `results/scorecard_v03/RESULTS.md` "Remaining misses & v0.3.5 backlog", `docs/v03_decisions.md` V10) AND the new literature synthesis & structural proposals in `esi_research.html`.
2. Evaluate how to model **non-frictionless ESI / employer offers** (the core architectural question for v0.3.5), comparing explicit concrete options, their empirical anchors, econometric traps, public-data feasibility, and firewall compliance.
3. Cross-review each other's independent memos, resolve disagreements (or sharpen genuine trade-offs), and produce a concise consensus recommendation + sharp "grilling" decision questions for Mike Konczal before any v0.3.5 coding begins.

## 2. Non-Negotiable Scientific & Engineering Rules (from `AGENTS.md`)

1. **Zero fitting to CBO, Urban, RAND, or held-out Tier 2 targets.** Every behavioral parameter or structural friction must be anchored to published empirical estimates (in their own estimand and real 2026 CPI-U dollars), statutory law (e.g., IRC §4980H), or public microdata (e.g., MEPS-IC, SIPP, BDS, CPS). Never choose or tune a mechanism because it moves ePTC, Public Option, or silver loading closer to an outside score.
2. **Watch for search asymmetry.** Remember that `esi_research.html` was written *after* observing Core v0.3's misses (Public Option `+1.47M` / `-3.91M` ESI, 2018 silver loading `+47.6%` / `-13.1 pp` bronze, >400% cliff `-28.5%`, Arkansas `72.2%`, MediKids `+20.4M` duals, Tebaldi row 4). Treat every proposal with strict skepticism: demand a genuine structural/statutory/data defect or well-identified published estimand, not a post-hoc fix dressed up as theory.
3. **Never alter `base_file/R/06_taxes_eligibility.R`** (MD5 triggers a ~35-min PolicyEngine rerun).
4. **Verify claims against code and files on disk.** Do not assume a paper's number in `esi_research.html` or a local dataset exists without checking `references/`, `data/`, `choice_model/`, and `docs/`. Flag any unverified citations or missing local data explicitly.
5. **Compute safety:** If running any read-only diagnostic R scripts, prefix with `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1` and `data.table::setDTthreads(1)`. During Round 0/1 scoping, **do not modify any model code, configs, or existing results.**

## 3. Roles & File Ownership During Scoping (Rounds 0–1)

- **Claude Opus 5.5 (`v035-opus`):** Read-only on repo; writes ONLY `docs/research/v035/r0_opus.md` (Round 0) and `docs/research/v035/r1_opus.md` (Round 1). Do not start subagents.
- **Codex Astra (`v035-codex`):** Read-only on repo; writes ONLY `docs/research/v035/r0_codex.md` (Round 0) and `docs/research/v035/r1_codex.md` (Round 1). Do not start subagents.
- **Antigravity Coder (`v035-coder`):** Read-only on repo during scoping; writes ONLY `docs/research/v035/code_inventory.md` (code hooks & local data availability audit). Do not edit model code until instructed after owner approval. Do not start subagents.
- **Conductor (`t64`):** Writes `docs/research/v035/r0_conductor.md` (Round 0, independently before reading `r0_opus.md` / `r0_codex.md`), coordinates Round 1 cross-review, synthesizes `docs/research/v035/consensus_memo.md`, and presents the consensus + grilling questions to Mike.

## 4. Round 0 Deliverables (Independent — Do NOT read sibling `r0_*.md` files!)

Required reading:
- `AGENTS.md`
- `docs/v03_decisions.md`
- `docs/calibration_and_evidence.md`
- `results/scorecard_v03/RESULTS.md`
- `docs/execute_v3.md` (§7 backlog)
- `esi_research.html` (full text; inspect carefully and critically!)
- Relevant code files as needed (`choice_model/R/11_employer_offers.R`, `15_transition.R`, `17_switches.R`, `18_esi_contrib.R`, `20_kids_switch.R`, `21_kids_family_alt.R`, `02_nested_logit.R`, `04_utility.R`, `08_family_utility.R`, `choice_model/data_build/build_synthetic_firms.R`, `hisim2_spec/02_employer_offers.md`).

Each Round 0 memo (`r0_opus.md`, `r0_codex.md`, `r0_conductor.md`) must cover five parts concisely and rigorously:

1. **Critical Audit of `esi_research.html`:**
   - What does `esi_research.html` get right?
   - Where does it overreach, double-count, rely on weak/unverified citations, or risk breaching PROMPT's firewall (e.g., parameter-free hand-waving, conflating establishment vs. enterprise or short-run vs. long-run, or mistaking a structural assumption for an identified parameter)?
   - Check key code claims in `esi_research.html` against actual `choice_model/R/` source (e.g., `11_employer_offers.R`, `08_family_utility.R`, `21_kids_family_alt.R`, `18_ledger.R`).

2. **Employer Friction & Large-Firm ESI Architecture (Core Question):**
   - Evaluate the concrete options for making ESI non-frictionless and fixing employer-offer flaws in v0.3.5:
     - **Base hygiene:** Unmatched `COW 0/6-8` retired/NILF (`PEMLR 5/7`) holders; `P0` alignment / `sum(w*P0)` vs. observed offers (`98.15M` vs. `84.53M`).
     - **Statutory IRC §4980H(a)/(b) employer mandate** (pre-tax corporate equivalent, 30-FTE disregard, compliance/salience anchoring to Lennon 2021 / Sommers et al. 2018 vs. statutory full weight).
     - **Large-firm (1,000+) elasticity & establishment-vs-enterprise mapping** (AFG 500+ vs. Gruber-Lettau vs. SUSB decomposition vs. parsimonious monotonic/single-$\kappa$).
     - **Firm-side adjustment frictions:** Compare the 4 paradigms in `esi_research.html` (Asymmetric switching costs $C_{\text{drop}} > C_{\text{add}}$, Calvo re-optimization hazard $\lambda_s$, Discounted cross-price pass-through $\gamma_{\text{out}}$, Dynamic option value / Bellman) — specifically distinguishing **steady-state** vs. **Year-1 / 10-year transition** roles, and flagging where parameters are genuinely identified vs. unanchored!
   - Present 2–3 crisp, concrete candidate **ESI packages** (e.g., Conservative/Statutory, Structural-Friction, Ambitious/Dynamic) and state which one you recommend and how strongly.

3. **v0.3.5 Scope Triage (What's IN v0.3.5, What's DEFERRED to v0.4, What's REJECTED):**
   - Triage every item from BOTH the existing v0.3.5 backlog AND `esi_research.html` (P1–P8):
     - Unmatched `COW 0/6-8` / retired-NILF + `P0` alignment
     - IRC §4980H + 1,000+ elasticity + non-frictionless ESI choice
     - `$0`-premium discontinuity / billing friction & plan-count metal differentiation (plus fixing `21_v03_heldout.R:60` `SM1S/SM2S` bug)
     - Year-1 auto-renewal inertia (`15_transition.R`)
     - SIPP monthly hours volatility (`17_switches.R`)
     - MediKids dual-coverage stacking (`20_kids_switch.R`, `21_kids_family_alt.R`) & family shifter scaling
     - `budget_frac = 0.30` audit
     - Deferred W19 held-out checks (CMS OEP 2025-26 by age, ACS >400% age share, etc.)
     - Provenance / minor cleanups (`mbi_lambda`, orphan tests, `18_ledger.R` employer OASDI cap, `run_projection.R` drift)
     - P6–P8 items (`k(fpl)` piecewise high-income OOP, `R0` narrow-network/moral-hazard, multi-insurer nesting, minimum-wage pass-through)
   - Keep v0.3.5 **cohesive, preregisterable, and clean to attribute** (avoid turning v0.3.5 into an unattributable kitchen sink).

4. **Firewall, Identification & Refit Traps:**
   - Which v0.3.5 changes require re-running Tier 1 calibration (`beta(age, fpl)` and/or `kappa`) vs. staying orthogonal to household Tier 1?
   - What attribution ladder and preregistered stop rules / Tier 2 expectations must be locked before running any policy score?
   - What are the **3 strongest objections** an external health economist (or referee) would raise against your recommended v0.3.5 package?

5. **Sharp "Grilling" Questions for Mike Konczal:**
   - List 3–6 crisp decision questions where owner judgment is genuinely required (trade-offs between scope/cleanliness, structural assumptions without a tight literature anchor, or timeline/release boundary between v0.3.5 and v0.4).

## 5. Communication Protocol

When your task is done (or if you hit a blocker), report back to Conductor `t64` with:
```bash
hc send t64 "<short status and file path>"
```
