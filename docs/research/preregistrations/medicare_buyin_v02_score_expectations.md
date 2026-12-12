# Medicare buy-in score, v0.2: expectations (D28)

Registered December 12, 2026, before any v0.2 buy-in run. Companion: `medicare_buyin_v02_score_decisions.md`. Ranges are the drafter's judgment.

## Already seen (not blind)

v0.1.10, 55–64, CY2026, 2019 utility, no offer response (`mbi_55_results.md`, v2 batch):

| Design, standalone, PTC on | Premium / cost of all eligible | Take-up | ACA factor |
|---|---|---|---|
| `ffs_medigap` | 1.02 | 2.53M | −4.1% |
| `ma_integrated` | 0.78 | 2.04M | +0.1% |
| `ffs_bare` | 0.58 | 3.25M | +2.7% |

Without credits, medigap and MA standalone pools unraveled. dESI was −0.54M (registered 0 to −0.4M).

## Mechanism

1. **Age rating cuts the other way from the memo.** Under the ACA's 3:1 age band, 55–64 enrollees cost more than their premiums cover relative to younger enrollees, so removing an average 55–64 enrollee lowers the ACA pool's average cost per age-rated unit. The memo's reason for a premium rise ("older enrollees net pool contributors") has the sign backwards. A rise can only come from **health selection**: the buy-in draws healthier 55–64s and leaves sicker ones in the ACA pool.
2. **Design sets the selection.** A bare FFS plan with no cap repels people expecting high costs (large variance penalty), so its pool is favorable and the ACA pool gets worse: premium falls in the buy-in, rises in the ACA. Medigap, with a wrap, attracts high-cost people and does the reverse. v0.1.10 shows exactly this split.
3. **Who enrolls.** Unsubsidized nongroup enrollees above 400% FPL at ages 60–64 face the steepest ACA premiums and gain most; then the uninsured; few active workers leave ESI unless offers drop.
4. **Ages 50–54.** Their ACA premiums are lower (age curve), so the community-rated buy-in is worth less to them; adding them lowers the buy-in's average cost, which helps 55–64 take-up.
5. **Merged 65+ pool.** Medicare beneficiaries' average cost is well above 55–64 commercial-priced costs at Medicare rates, so the merged premium rises and take-up falls.
6. **Offers (new in v0.2).** A buy-in priced near early-retiree costs lets some small firms and retiree plans drop coverage; dESI is larger than v0.1.10's.

## Expected results (comparator design chosen by the AV rule; which design it picks is not predicted)

| Item | L | A | Envelope (UNVERIFIED) | Expected grade |
|---|---|---|---|---|
| S55 take-up | 2.0M to 4.0M | 1.7M to 3.6M | 1.5M to 5.0M | pass |
| S50 take-up | 3.0M to 6.0M | 2.6M to 5.4M | 2.1M to 7.0M | pass |
| S50 ACA benchmark, no-wrap design | +1% to +5% | +1% to +5% | rises (gate PENDING OWNER RULING) | reported |
| S50 ACA benchmark, wrapped design | −2% to −6% | similar | rises (pending) | would fail if the sign test is kept |
| M65 take-up / S55 | 0.15 to 0.50 | similar | below 0.5 | reported only |
| S55 dUN | −1.0M to −2.2M | −0.8M to −2.0M | RAND about −1M (50–64) | reported |
| S55 dESI | −0.4M to −1.2M | −0.3M to −1.0M | none | reported |
| S50 insured under 50 | small loss, −0.05M to −0.3M | similar | Urban −110k | reported |

Which design the AV rule picks decides the spillover sign: a design without a cap selects favorably and raises ACA premiums; a wrapped design selects adversely and lowers them. That is why the sign test is pending a ruling. A's take-up is 5% to 15% lower: lower β shrinks the dollar gain from switching relative to the shifters, but much of the gain is to the uninsured, where θ and wealth caps (held at L's values) also matter.

**Design arms.** A wrapped FFS design: take-up 1.5M to 3.0M; ACA benchmark falls 2% to 6% (sicker enrollees leave the ACA pool). `ma_integrated` at payment factor 1.14 (UNVERIFIED factor): premium about 14% above the 1.00 case, take-up 10% to 30% lower; ACA change near zero.

**Federal cost.** Standalone: buy-in nets to zero by construction; the PTC line rises (credits applied to buy-in premiums exceed the benchmark saving, more so under a no-wrap design, whose ACA benchmark rises); ESI exclusion revenue rises with offer drops. Net cost positive, $1B to $8B a year (Urban's +$95M, UNVERIFIED, would be a miss low for us; the difference would be our PTC-on-buy-in rule).

## What would surprise us

- ACA premiums rising under `ffs_medigap`: selection into the wrapped design would be favorable, against v0.1.10.
- Take-up above 7M in S50, or unraveling of the comparator design's standalone pool with credits on.
- dESI beyond −1.5M: offer drops larger than the employer literature allows.
- Large L versus A differences in the spillover sign.

## Addendum (December 12, 2026): sources filed

Urban (Feb 2021), RAND RR-4246 (2019) and MedPAC (March 2026, Ch. 12) are filed (see the decisions addendum of the same date). If that addendum is committed before the first buy-in run, the S55 and S50 take-up rows are graded against 1.5M to 5.0M and 2.1M to 7.0M; the expected grades (pass) do not change. The spillover sign stays pending an owner ruling and M65 stays reported only. The `ma_integrated` line above ("payment factor 1.14") should be read with the decisions correction: 1.14 is MedPAC's total payment ratio, 99% plus coding (+4) and favorable selection (+11), so the premium effect stated for it reflects a payment ratio, not a cost-of-care difference. The arm now runs at 0.99 (central), 1.03 and 1.14 (decisions addendum); it is reported only, and at 0.99 its premium sits about 13% below the 1.14 case. No other expectation changes.
