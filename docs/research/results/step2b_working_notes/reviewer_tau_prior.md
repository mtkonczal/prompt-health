# Reviewer independent prior: family tau normalization size check (before any run)

## Mechanism
In families, shift = N·delta + tau per HIU. Calibration matches cell member counts, and the Jacobian weights each family by P(1-P)·N, so delta is pinned at an effective N_cal of about 1.5-1.9 (mostly marketplace enrollee families). If a constant c moves out of tau, delta rises by about c/N_cal, and a family of size N gains c·(N/N_cal - 1). In the no-offer state, ESI-holder families have N around 2.4 or more, above N_cal, so their marketplace utility, P(MKT | no offer) and the ePTC gain |dW| all rise. That means more drops.

Size of the shift, from A3's family tau (B 3,743, G 2,115):
- **B=0** moves c of about $3,700.
- **Sum-to-zero** moves about $1,860, the tier-share-weighted mean.
- **Per-member** gives each tier tau·(N/N_cal - 1). Its tier-weighted effect on the marketplace inclusive value is about $1,860·(N/N_cal - 1), the same as sum-to-zero, but it is spread differently across tiers.

So I expect sum-to-zero and per-member to land within about 30% of each other on the marketplace-vs-other margins, with B=0 about twice either. For scale, the trim moved holder families by about +$700 per HIU and raised offers lost by 1.27M.

## ePTC predictions, vs current S=0 (v4+s14 and A3 alike; confidence about 70% on sign)

| Spec | Offers lost | dESI | dUN | dPTC |
|---|---|---|---|---|
| Sum-to-zero | +0.4 to +1.2M | -0.4 to -1.3M | -0.2 to +0.1M | +$2B to +$7B |
| Per-member | about the same as sum-to-zero | same | same | same |
| B=0 | +0.8 to +2.5M | -0.9 to -2.6M | -0.3 to +0.1M | +$4B to +$14B |

All three would cross the materiality threshold. The `kappa` fit (-3.5M) would then fail under the new spec without a refit, which is an owner ruling.

## MediKids Stage 1, vs current
- **Fed Medicaid cost:** |change| < $1.5B. Take-up runs through PUB/MCD shifters, which carry no tau.
- **dESI:** |change| < 0.15M.
- **Adult 19+ uninsured: larger rise.** When children leave, the parents' marketplace N falls, and under B=0 they lose c·(N_before - N_after)/N_cal of marketplace value instead of a smaller current-spec loss. B=0: +0.05 to +0.25M on top of +0.27M. Sum-to-zero and per-member about half that. This is the most likely MediKids output to be material.

## Singles invariance: PARTLY
- **Singles calibration is invariant.** With N=1, B vs S is a pure relabel (delta + c, tau - c), so it is identical up to `calib_tol`. Expect `calib_tol` level, not 1e-8, because the Newton path differs.
- **Singles' scenario outputs are NOT invariant.** Single and family holders share coworker cells in `dWbar`, so single holders' drops move. The premium loop (`dphi`, benchmark) also couples singles to families. Report singles calibration invariance as the code check, not singles outcomes.

## Validation to add (cheap, decisive)
Run per-member under both S=0 and B=0. It must be invariant to `calib_tol` on every output. If it is not, the switch is mis-coded.

## Materiality threshold
Agree with >0.1M coverage or >$1B dPTC, applied to each output separately. Also report base-fit invariance: every target is matched under every spec, and R0 moves by less than 0.002.
