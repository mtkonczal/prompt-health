# Independent Prior: Family `tau` Size Check (Gemini 4 Neon)

## Mechanism
In families (`09_family_calibrate.R:134, 140`), `Sh = N_t * delta_t + tau_t` with `tau_S = 0`. On untrimmed bases (`A3`), `tau_B = +$3,743` and `tau_G = +$2,115` (`posthoc_findings.md:96`). Shifting all tiers by `k < 0` (`B=0`: `k = -$3,743`; tier-weighted sum-to-zero: `k = -$1,857`) lifts `delta_MKT` and `delta_OFF` by roughly `-k/N_bar`, giving each family `dSh approx k*(1 - N/N_bar)`. Large families (`N>=2`, 52.7M of 64.4M family ESI holders) gain nongroup utility; `N=1` loses.
- **Per-member `tau`** (`N_ng * tau_t`, Newton step `/ nbar`) restores gauge invariance and moves the same direction as sum-to-zero: replacing flat `+$3,743`/`+$2,115` with `N*tau_pm` adds `+$1,857*(N/N_bar - 1)` tier-weighted, concentrated on `B`/`G` (dominant above 250% FPL), landing slightly above sum-to-zero and below `B=0`.
- **ePTC:** higher `P(MKT|no offer)` for `N>=2` ESI families (with larger multi-member credits) raises `|dW|`, offers lost, `|dESI|`, and `dPTC`. `v4+s14` and `A3` (`v5_notrim+p4`) move similarly (`T2a` and `T2c` roughly offset).
- **MediKids Stage 1 (`v4+s14`, offers off):** smaller effect, since 80%+ of moves stay on zero-`tau` options (`EF`/`ECD`/`EPO`/`SPO`/`PUB`). Higher base `MKT`/`OFF` utility for `N=3-4` families shifts some base children from ESI to nongroup, making `dESI` less negative and nudging `Fed MCD` up (nongroup kids cannot take $0-cost dual `ECD1`). Once kids enter Medicaid, parents' `N_MKT` drops to 1-2, penalizing `SM1*`/`m*` and pushing some adults into uninsured `SPO1`/`PUB`.

## Predicted changes vs. current `S = 0`

| Spec | ePTC (`v4+s14` & `A3`): offers / dESI / dUN / dPTC | MediKids Stg 1 (`v4+s14`): Fed MCD / dESI / 19+ UN |
|---|---|---|
| `B=0` | +0.8..2.2M / -1.0..-2.7M / -0.4..+0.1M / +$5..14B | +$0.5..2.5B / +0.2..0.8M / +0.05..0.25M |
| Sum-to-0 | +0.35..1.0M / -0.45..-1.3M / -0.25..+0.05M / +$2..7B | +$0.2..1.5B / +0.1..0.4M / +0.02..0.12M |
| Per-mem | +0.45..1.3M / -0.6..-1.7M / -0.3..+0.05M / +$3..9B | +$0.3..1.8B / +0.1..0.5M / +0.02..0.15M |

## Singles invariance and materiality threshold
- **Singles:** invariant to calibration tolerance (`~1e-7`, `00_params.R:450`) at base (`phi=1`) and fixed `phi` across all specs (`N=1`). In joint ePTC solves, singles shift slightly only through shared `phi` and shared coworker `dWbar`.
- **Threshold (`>0.1M` coverage or `>$1B`):** **Agree.** Detectable at fixed seed; ePTC breaches it widely, while MediKids is a clean test.
