# Tier 2 v0.1.10 comparison: expectations

Registered December 11, 2026, before any v0.1.10 run on these inputs.

**Mechanism.** v0.1.10 d72 fit `beta` and `kappa` jointly to CBO 60437's +3.4M net insured and −3.5M employer coverage for restoring enhanced credits on the 2026 base. In that setup, its Marketplace response of +6.66M was "mostly forced by the identity" and included moves driven by employer offers. Its 400%+ entrants (1.98M) were a held-out miss against CBO's 3.85M, so v0.1.10 under-responded above 400% relative to CBO (all from the pre-rebaseline project state).

Two features matter here. First, D80 holds offers fixed, so a beta fit to net insured after offer-driven ESI losses overstates exit from individual coverage. Second, d72's 2019 utility is linear in dollars, with no wealth-dependent debt cost, so it does not damp responses at higher incomes. v0.2 uses the 2021 form, fit to small local price shocks (CommCare, Tebaldi).

**Expectations.**

1. **Feasibility.** About an even chance that v0.1.10's calibration or premium solve errors on the 2025 file, most likely on zero-target shifter cells. Not predicted with confidence.
2. **Individual market (Backcast 1).** v0.1.10's percent decline is larger in magnitude than v0.2's −26.5%, for the offer-fixed reason above. It fails [−22%, −10%] below the floor.
3. **Marketplace above 400% FPL (Backcast 1).** Weakly expected to be larger in magnitude than v0.2's −31.4%, because linear-in-dollars utility responds to the full dollar loss of the credit at higher incomes. The CBO miss above 400% points the other way, so the direction is held with low confidence. Whether it falls inside [−55%, −35%] is not predicted.
4. **First stage.** The benchmark net-premium changes by cohort are within 5% across models, because both use the same schedules, file and state-median benchmarks. Any larger gap comes from the premium solve.
5. **Silver loading, 250–400% FPL (Backcast 2).** v0.1.10 also overshoots [8%, 14%]. Both models share the silver fixed point and the pass-through of the benchmark increase into credits, which drive the overshoot more than the fitted demand parameters do. Metal signs: the same 2 of 3 as v0.2.
6. **Overall.** Neither model passes all three graded Tier 2 magnitudes.
