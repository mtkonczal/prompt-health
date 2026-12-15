# Brief for referees: age-specific logit scale in PROMPT v0.2

Written 2026-12-14 by the Conductor (Claude Opus 5.5) for an independent Opus 5.5 referee and a Gemini Neon 4 referee. The owner (Mike Konczal) rules. Referee goal: agree, partly agree or disagree with each numbered item below, with reasons, and name anything wrong or missing. **Read-only: do not run R, do not edit or commit anything.**

Repo root: `/Users/mtkonczal/Documents/GitHub/prompt-health`. Sister repo: `/Users/mtkonczal/Documents/GitHub/hisim_py`.

## 1. Owner's position

- Tebaldi (2025) is a literature input, not a test. Under the v0.2 principle (behavioral parameters come from peer-reviewed estimates; validation happens only on held-out real-world backcasts, prospective 2027 data and outside-model comparisons), PROMPT should reproduce Tebaldi's age-specific responses by construction.
- Keeping a single logit scale β was a carry-over from CBO's HISIM2 structure. The owner calls it a mistake and wants it fixed inside v0.2, not deferred to v0.3.

## 2. Evidence

**Current model.** Utility is CBO's 2021 expected log consumption form: V_in = β · Σ_s p(s) ln(max(Y − C_n − OOP_n(s), floor)) + shifter (`choice_model/R/04_utility.R:11-40`, `08_family_utility.R:252`). There is one β for all ages (`choice_model/config/v02_literature.R`: β_single = β_family = 58.5008, θ = 0, μ_MKT = 0.5). Age enters only through the regularized level shifters.

**Why one β cannot fit the gradient.** For a uniform charge Δ on the whole Marketplace nest, d ln P_MKT,i ≈ −β · Δ · E_s[1/(Y − C − OOP(s))] · (1 − P_MKT,i). β scales every age bin the same way. The ratio between bins comes from income, OOP risk and baseline shares, all of which are data. Refit trace (`results/validation_v2/v021_refit/tier1_trace.csv`): the young (26–37) to old (56–64) response ratio is 1.45 at β = 35 and 1.42 at β = 58.5, against Tebaldi's 2.00. θ = 0.25 raises it to 1.76 (`theta025/tier1_elasticities.csv`), but it also raises the base claims ratio R0 from 1.017 to 1.25, against CMS's 0.87.

**Current misses at locked L** (`results/validation_v2/v021_refit/tier1_elasticities.csv`), % change in enrollment from +$120/yr:

| Age | 26–31 | 32–37 | 38–43 | 56–61 | 62–64 |
|---|---|---|---|---|---|
| Tebaldi | −7.43 | −6.82 | −6.55 | −3.83 | −3.14 |
| PROMPT | −5.82 | −5.34 | −5.58 | −4.03 | −3.83 |

**What Tebaldi estimates** (`references/external/tebaldi_2025_restud/…pdf`; RES 92:586–620):
- p. 598: u_ij = −α_t(z_i)·p_ij + β_t(z_i,θ_i)·AV + μ_t(z_i)·x_j + γ_t(ξ_j) + ε. The premium coefficient α varies with year and with observed characteristics z = (age, income, region).
- p. 599: all parameters vary by year and across seven six-year age bins (26–31 … 56–61, 62–64); 644 parameters in total.
- p. 593: the sample is subsidized adults 26–64 without dependent children, Covered California 2014–2017. Potential buyers come from ACS (uninsured or privately insured).
- p. 603, Table 3: the +$120/yr semi-elasticity is reported for **seven** bins, including 44–49 (−5.69, SE 0.136) and 50–55 (−4.86, SE 0.108). PROMPT's target spec uses only five.
- Back-of-envelope: take-up is about 0.24 under 40 and 0.36 at 60–64 (Fig. 2a), so (1 − q) explains a factor of about 1.2. The semi-elasticity ratio is 2.4, which implies α is roughly 2× higher for the young. In PROMPT the matching term is β·E[1/c], which is roughly flat or rising with age.
- p. 604: the model is static; the author notes that lower sensitivity at older ages may partly reflect inertia, or higher churn among the young.

**Estimand mismatch in PROMPT's Tebaldi experiment** (`choice_model/validation_v2/tier1_household.R:4-31`). The age-bin weights cover every Marketplace member in the bin: unsubsidized people, and adults in HIUs with children. Only the CommCare column is restricted. The 2026 base is current law, with the 400% cliff in place.

**History.**
- The original Phase 3 preregistration had all five bins as fit targets (`git show d28c70a^:choice_model/validation_v2/tier1_target_spec.csv`). On 2026-12-10 the gate failed, with 4 of 5 bins missing (commit `d28c70a`).
- The same day, D82a (`537f17b`) kept "one shared 2021 beta", pooled the bins into a single moment within ±1 pp, turned the gradient into a sign test, and demoted the bins to diagnostics.
- v0.2.1 (`f321329`, `docs/v021_decisions.md` R1/R5) set θ = 0 because CommCare and pooled Tebaldi cannot pin θ.
- The rebaselining memo (`git show 01384a3^:rebaselining/prompt_rebaselining.md`, lines 76–81) assigned the "Marketplace Age Gradient" to "2021 log utility + OOP risk", with no free parameter, and its line 211 copied HISIM2's single/family β split.

**hisim_py, the abandoned clean-sheet Python reboot.**
- It is Phase 0/1 only; no estimation code exists.
- The spec (`docs/hisim_py_v1_spec.md`) uses the same CBO Pub. 57205 log form with one scalar β_1 (line 292). Tier 1 fits "exactly five free parameters" (line 404; four after D-0005/OD-8). Tebaldi enters only as coarse moments on β_2021 (">6% under 44; 3.0–3.7% over 55", line 415). The hard stop rule says "Never silently alter weights or add parameters" (line 427).
- The Conductor's reading: hisim_py is the same HISIM2 calibration plan ported to Python, not a from-scratch demand estimation. It would have hit the same wall.

## 3. Conductor's proposed path (v0.2.5, within v0.2)

1. **Fix the estimand first.** Restrict the Tebaldi experiment to subsidized (PTC > 0) Marketplace members aged 26–64 in HIUs without dependent children, add all seven bins, and refreeze the bin weights. Run the new experiment at locked L as a diagnostic only, to see how much of the miss is estimand.
2. **Age-bin β.** Replace scalar β with β(age bin) on Tebaldi's seven bins as the scale on the whole log-utility index. Extend the 26–31 value to ages 19–25 (flagged assumption). Families: one β per HIU, from a preregistered rule. Candidates: the oldest adult's bin, or the adult-weighted mean of the members' β.
3. **Fit by construction.** Solve the seven β values so the seven Tebaldi moments match exactly, holding θ = 0 and μ = 0.5 and recalibrating shifters at each step. Refit the three AFG offer slopes conditionally, because employer WTP (exact CV) depends on β. CommCare becomes a cross-literature diagnostic and is reported, not fit. Alternative: keep CommCare in a weighted joint fit.
4. **Firewall.** Rerun Tier 2 backcasts, the Medicare buy-in, ePTC and the scorecard, with none of them feeding the fit. The D81 2027 prospective forecasts were frozen under the old L (`c3ff448`). Keep them on record and freeze new ones under v0.2.5 before the 2027 data arrive.
5. **Record it.** Write an owner decision and preregistration before running. Keep log utility, because it values OOP risk across health states. Do not switch to Tebaldi's quasi-linear form.

## 4. Questions for referees

Answer each with agree / partly / disagree and reasons.

- (a) Is the diagnosis right: one β cannot reproduce the gradient under this utility form, the cause is inherited structure, and the target was weakened to fit that structure?
- (b) Is the owner right that Tebaldi should fit by construction? What should then serve as the test?
- (c) Is hisim_py equivalent to the proposed approach, or to the current one?
- (d) Should the estimand fix come first? Is it specified correctly?
- (e) Seven free β bins, or a smooth age function (for example log β linear or spline in age)?
- (f) What family β rule should be used?
- (g) CommCare: a diagnostic, or kept in a joint fit?
- (h) Identification and risks: how do the shifters interact with β, how near-diagonal is the Jacobian, how do the offer slopes interact, how does the Medicare buy-in move, and does it belong in v0.2?
- (i) What is missing, and what would a skeptical health economist attack first?

Keep the answer under about 900 words. End with a one-line verdict: proceed as proposed / proceed with changes (list them) / do not proceed.
