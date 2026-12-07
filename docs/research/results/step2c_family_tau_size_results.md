# Step 2c Results: Size of the Family Tier-Constant Normalization (2026-12-06)

Pre-registration: [step2c_family_tau_size_prereg.md](../preregistrations/step2c_family_tau_size_prereg.md) (`30d916c`). Switches `tau_norm` and `fam_tau_scale` committed in `42af7c3` (default-OFF; full gates clean, all identity checks IDENTICAL). Runner `choice_model/analysis/step2c_tau_size.R` (1,147 s, exit 0). Outputs `results/step2c_family_tau_2026-12/`.

**Bottom line.** The family tier-constant normalization is material. Under the current spec (silver constant fixed at zero, constants once per household), the arbitrary choice of base tier moves headline ePTC offers lost by `0.6M-1.2M` and dPTC by `$3B-$5B`. The per-member spec (`fam_tau_scale = "member"`) is the only one that does not depend on the base tier, and the validation confirms it is exactly invariant. Under every alternative spec, ESI falls by `4.0M-4.7M` under permanent ePTCs, so the `kappa` fit to CBO 60437's `-3.5M` no longer holds. MediKids moves less: federal Medicaid cost falls `$1.9B-$3.5B`, inside or near one seed standard deviation (`$2.66B`), and adult uninsured rises slightly more.

## 1. Checks (all pass)

- Current spec reproduces Step 2 `A1_v4_s14` (`3.7e-13`), `A3` (`3.6e-12`) and the MediKids `PhaseB_main_dual25` Stage 1 row (36 columns, `5.0e-14`).
- All 13 calibrations hit every target (max log error `9.9e-7`); the dual shifter `g_dual` re-solves per spec (`-$830` to `-$842`).
- Singles base probabilities are invariant across specs to the calibration tolerance (`<= 1.1e-7`).
- No untiered family alternative carries marketplace or off-marketplace members, so exact invariance is expected under `member`. Validation: `member` with silver base vs. bronze base agree on 24 of 24 outputs (worst `2.1e-5`M against a `3.8e-4`M tolerance).
- `R0` moves with the family spec: on `v4 + s14`, `1.0348` (current), `1.0284` (bronze base), `1.0311` (sum-to-zero), `1.0427` (per-member).

## 2. Changes against the current spec

| Output | Current level | Sum-to-zero | Per-member | Bronze base |
|---|---:|---:|---:|---:|
| ePTC `v4 + s14`: offers lost | 2.73M | +0.60M | +1.11M | +1.19M |
| dESI | -3.51M | -0.54M | -1.19M | -1.04M |
| dUN | -3.44M | +0.03M | -0.03M | +0.28M |
| dPTC | $50.2B | +$2.9B | +$4.3B | +$4.7B |
| ePTC `v5_notrim + p4`: offers lost | 2.73M | +0.74M | +1.39M | +1.52M |
| dESI | -3.65M | -0.66M | -1.45M | -1.34M |
| dPTC | $46.5B | +$2.9B | +$4.2B | +$5.0B |
| MediKids Stage 1: Fed Medicaid | $40.6B | -$1.9B | -$2.1B | -$3.5B |
| Net federal | $40.2B | -$1.1B | -$1.9B | -$2.5B |
| dUN | -1.76M | +0.13M | +0.20M | +0.15M |
| Adult 19+ uninsured | +0.27M | +0.04M | +0.09M | +0.02M |

Every ePTC offers, dESI and dPTC output is material (more than `0.1M` or `$1B`) under every alternative spec. For MediKids dollars, the pre-registered `$1B` threshold is crossed, but the Stage 1 seed standard deviation is `$2.66B`, so only the bronze-base change is clearly outside seed noise.

## 3. Mechanism

- **Offers.** Without an offer, holder families face no cost-sharing reductions and mostly choose bronze or gold, the tiers with the large family constants (bronze `$3,665`). Per-member scaling multiplies those constants by family size, so for holders it acts like moving the bronze constant (as the bronze-base spec does), not like the tier-weighted average. That is why `member` lands near bronze base (`1.85x` sum-to-zero), not near sum-to-zero.
- **MediKids.** Under each alternative spec, large nongroup families value marketplace coverage more per member. Moving a child from the family's marketplace plan to Medicaid gives up more, so fewer children go Medicaid-only, Medicaid cost falls, and the uninsured decline is smaller. The MediKids headline runs with offers off, so this comes from calibration, not `kappa`.

## 4. Pre-registered expectations: hits and misses

| Prediction | Result | Verdict |
|---|---|---|
| Offers lost: sum-to-zero +0.35M to +1.2M; per-member +0.4M to +1.3M; bronze +0.8M to +2.5M | +0.60/+0.74; +1.11/+1.39; +1.19/+1.52 | Hit, except per-member on `v5_notrim + p4` (+1.39M, just above) |
| Per-member within about 30% of sum-to-zero; bronze about twice sum-to-zero | Per-member 1.85x sum-to-zero; bronze 2.0x | Miss on per-member (mechanism in section 3); hit on bronze. Under the factor-of-two surprise line |
| dESI and dPTC ranges | All inside | Hit |
| dUN: -0.4M to +0.1M | Bronze +0.28M / +0.47M; sum-to-zero and per-member on `v5_notrim + p4` +0.12M / +0.17M | Miss for bronze; narrow misses otherwise |
| MediKids Fed Medicaid within +/-$1.5B (sum-to-zero), +/-$1.8B (per-member), +/-$2.5B (bronze); the two priors split on sign | -$1.9B, -$2.1B, -$3.5B | Miss on size; sign negative in every spec |
| MediKids adult 19+ uninsured: +0.02M to +0.12M, +0.02M to +0.15M, +0.05M to +0.25M | +0.04M, +0.09M, +0.02M | Hit, except bronze just below its floor |
| All alternative specs material on ePTC | Yes | Hit |

Nothing was refit.

## 5. Reviewer's view and the decision for the owner

The lead and Reviewer agree that `member` is the right family specification. It is the only one invariant to the base tier, and it treats families per person, as singles and the family shifter already are. Under the current spec, an arbitrary normalization drives headline offer responses and `kappa` partly absorbs that artifact.

Adopting it is an owner decision with three parts:

1. **Adopt `fam_tau_scale = "member"` as the default family specification.** Cost: re-baseline the frozen fixtures and identity gates (as for D66), and all earlier results (Step 2, Medicare Buy-In, Public Option, MediKids) become old-spec until rerun.
2. **Refit scope.** `member` moves `R0` (`1.035 -> 1.043`) as well as the employer response, and `beta`, `theta`, `offer_kappa` and `offer_kappa_temp` were fitted jointly (D17, D19). Options: a joint refit to `R0` and the CBO targets, or a `kappa`-only re-anchor with the `R0` drift disclosed.
3. **Target vintage.** CBO 60437's `-3.5M` is a diluted 10-year average on 2024 schedules (D40). Choose the target at the same time as the refit.

Any refit is pre-registered, with old and new parameters side by side.

## 6. Effect on Phase C

The artifact was suppressing the MediKids parent effect: under `member` the adult 19+ uninsured rise is `+0.36M`, not `+0.27M`. Phase C item 1 therefore has a larger number to explain. Phase C reports the current spec and `member` only (sum-to-zero and bronze base are dropped). The MediKids headline runs with offers off, so it can run under `member` now if the owner chooses a `kappa`-only re-anchor; under a joint refit it waits for the refit.
