# Scenario grid: results (static 2026 and 2026-34 path)

December 8, 2026. PROMPT v0.1.10 (`d72`), registered at `b304bec` (`docs/research/decisions/grid_decisions.md`, `docs/research/preregistrations/grid_expectations.md`; reviewed). Nothing refit. Gates before the runs (`GATE_SCOPE=current`): `ident_d72` and `projid_d72` IDENTICAL, all tests pass. Tables: `results/grid/` (`grid_static_totals.csv`, `grid_static_bands.csv`, `grid_static_ledger.csv`, `grid_path_2026_34.csv`).

Arms (owner, 2026-12-08): **low** = 2014 percentages reset and frozen, 400% cap, affordability kept at 9.96%; **medium** = halfway to ARPA, 600% cap; **high** = ARPA/IRA, no cap. All arms are fixed over the path, all with the permanent employer-offer response. Changes are against current law.

**Registered check passed:** the static high arm reproduces the `d72` enhanced run (insured +3.39M, employer -3.50M, gross credit $48.55B, net federal $40.79B). Band sums reproduce the totals to 1e-12.

## Static 2026 (millions of people; $B a year, 2026 dollars)

| | Low | Medium | High |
|---|---:|---:|---:|
| Insured | +0.22 | +1.70 | +3.39 |
| Marketplace | +0.30 | +3.60 | +6.66 |
| Medicaid/CHIP | +0.02 | +0.25 | +0.48 |
| Employer | -0.14 | -2.05 | -3.50 |
| Outside-marketplace nongroup | +0.03 | -0.10 | -0.25 |
| Benchmark premium | -0.4% | -2.9% | -5.1% |
| Employer offers lost | 0.08 | 1.63 | 2.62 |
| Gross credit | +2.1 | +25.7 | +48.6 |
| Medicaid/CHIP federal | +0.05 | +0.8 | +1.5 |
| Employer-exclusion revenue gain | -0.4 | -5.4 | -9.2 |
| **Net federal cost** | **+1.8** | **+21.0** | **+40.8** |

By band (annual MAGI FPL): insured gain / gross credit / net federal cost (net apportioned: credit, plus Medicaid by the band's Medicaid gain, minus the exclusion revenue by the band's employer loss).

| Band | Low | Medium | High |
|---|---|---|---|
| 0-138 | +0.01M / $0.0B / $0.0B | +0.08M / $0.7B / $0.5B | +0.26M / $2.3B / $2.1B |
| 138-200 | +0.03 / 0.3 / 0.3 | +0.30 / 4.3 / 3.9 | +0.61 / 8.8 / 8.1 |
| 200-400 | +0.14 / 1.3 / 1.2 | +0.67 / 9.9 / 8.1 | +1.45 / 19.6 / 16.8 |
| 400-600 | +0.03 / 0.3 / 0.2 | +0.60 / 8.5 / 7.4 | +0.69 / 10.7 / 8.9 |
| 600+ | +0.01 / 0.2 / 0.1 | +0.04 / 2.4 / 1.1 | +0.39 / 7.2 / 5.0 |

Bands use annual MAGI; credit eligibility uses projected income. That is why low (400% cap) shows $0.4B above 400% and medium (600% cap) shows $2.4B above 600%: those units' projected income is under the cap. Employer offer drops also move higher-income coworkers into the marketplace. Under medium, 600%+ loses 0.49M employer coverage and gains 0.41M marketplace, so the insured change there is near zero.

## Path 2026-34 (aligned to CBO's February 2026 projections; high = `perm_offers`)

| | Low | Medium | High |
|---|---:|---:|---:|
| Insured, 2026 | +0.22 | +1.70 | +3.39 |
| Insured, 2034 | +0.62 | +2.25 | +3.93 |
| Insured, 2028-34 average | +0.49 | +2.02 | +3.72 |
| Benchmark, 2034 | -1.5% | -4.4% | -6.6% |
| Gross credit, nominal, 2026-34 sum ($B) | 40 | 275 | 513 |
| Gross credit, nominal, 2034 ($B) | 7.3 | 40.1 | 73.0 |

No bands on the path.

### Net federal cost on the path (ledger addendum, December 8, 2026)

Registered in `docs/research/preregistrations/grid_addendum_2026-12-08_path_ledger.md` (`358a4f7`, reviewed and cleared), run with `run_projection.R ... --ledger`. Medicaid/CHIP is priced at CBO 62539 Table A-1/A-2 federal outlay per enrollee by group for each year. The employer-exclusion offset grows with JCT's exclusion value per ESI enrollee (+54% from FY2026 to FY2034). Nominal $B, calendar years (the headline); table `results/grid/grid_path_ledger_2026_34.csv`.

**Checks passed:** the 2026 path net equals the static ledger in every arm (difference under 1e-12). The `--ledger` run matches the earlier path on all 864 existing rows. Gates stay IDENTICAL. Prices match the printed subtotals (`test_path_ledger.R`).

| | Low | Medium | High |
|---|---:|---:|---:|
| Gross credit, 2026-34 | 40.5 | 275.1 | 513.4 |
| Medicaid/CHIP federal | +0.6 | +6.4 | +12.6 |
| Employer-exclusion revenue gain | -7.5 | -57.5 | -99.1 |
| **Net federal cost, 2026-34** | **33.6** | **224.0** | **427.0** |
| Net, 2028-34 | 29.7 | 182.7 | 347.0 |
| Net, 2034 alone | 6.0 | 32.8 | 60.2 |
| Net/gross, 2026-34 | 0.83 | 0.81 | 0.83 |
| Net, fiscal years 2026-34 (conversion) | 32.1 | 215.8 | 412.0 |

**Against the addendum's expectations: every one held.** High 2034: net $60.2B (expected about $60B), exclusion gain $14.7B ($14-15B), Medicaid $1.8B (about $2B). 2026-34 sums are inside every registered range: high $427B ($410-440B), medium $224B ($215-235B), low $33.6B ($32-36B). Net/gross drifts down slightly over the path (high 0.84 to 0.82), because the exclusion value per enrollee grows faster than gross credits.

Limits (registered): no credit split into outlays and revenue on the path. Marginal tax rates are held at 2026, so only the exclusion index moves. Medicaid is priced at CBO's average cost by group (the P.L. 119-21 rise in ACA-adult cost per enrollee moves net by well under 1%). Calendar-year persons are priced at fiscal-year prices, about 1.4% low on growing lines.

## Against the expectations

**Held (inside the registered ranges):**
- **Low, static:** insured, marketplace, employer, Medicaid, benchmark, gross credit, and net cost in dollars.
- **Medium, static:** insured (50% of high), marketplace, Medicaid, benchmark, gross credit (53% of high), and net cost ($21.0B).
- **Path:** medium and high 2028-34 insured; the gross-credit shares (low 8% of high, medium 54%); low rising over time.

**Missed (reported, not smoothed):**
1. **400%+ is larger than I expected in every arm.** High's 400%+ credit is $17.8B (expected $10-14B). Medium's 400-600 band gets +1.30M marketplace and $8.5B (expected 0.6-1.1M and $3-6B). Medium does get most of high's 400-600 response (79% of the marketplace gain), as the mechanism said; my range was wrong because high's own 400-600 response is bigger than I assumed. This matches D34's known high credit per 400%+ entrant (about 1.6x CBO's). On that reading, the grid's upper-income dollars are where it is most likely to overstate.
2. **Medium's employer response is relatively strong.** Employer -2.05M (expected -1.3 to -2.0M; 59% of high, against 53% of the credit). Net/gross is 0.82, below the 0.84-0.92 registered, which is the stated surprise. The mechanism: the 400-600 eligibility, with a 9.0% cap close to high's 8.5%, triggers offer drops (1.63M offers lost, 62% of high's) out of proportion to the credit.
3. **Low's credit is not "nearly all below 400%":** 20% lands in the 400%+ bands, through the annual-versus-projected income split above. Low's net/gross is 0.84 (registered 0.85-0.95, a narrow miss).
4. **Low on the path rises faster than expected:** +0.49M on average over 2028-34 (registered +0.25 to +0.45M). Freezing at 9.50% while current law indexes up widens the gap each year, as registered. The miss is in the range I set, not in the mechanism: I did not size the index's growth when I set it.

## Reading

The grid is close to linear in generosity: medium buys about half of high's coverage for about half of its net cost ($21B vs $41B a year in 2026), and low buys 6% of high's coverage for 4% of its cost. The cost per newly insured person is about $8.2k (low), $12.4k (medium) and $12.0k (high). It is higher for medium and high because the 400%+ bands bring credits with a smaller insured gain (employer-to-marketplace switching). These are model scores at 2026 inputs. The high arm's path cost was 1.36x CBO's inferred level in the 61734 test, and the 400%+ credit excess is a known weakness. So treat the dollar figures, especially above 400%, as upper-leaning until the CBO comparison (item 3) and the ranges (item 4) are done.

## Not established

Net federal cost on the path by band; net by band as a true ledger (the band split is an apportionment); low with the affordability threshold reset (not supported per scenario); any uncertainty range.
