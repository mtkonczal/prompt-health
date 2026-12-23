# Moderate public option (Affordable CHOICE Act): draft spec

**Question.** What happens to federal cost, coverage and premiums if the government sells a plan on the Marketplaces that pays providers about what Medicare pays?

## The policy

This is the smaller of our two public options. The larger is [Medicare for America](medicare_for_america.md).

It follows the Affordable CHOICE Act ([S. 3599](https://www.congress.gov/119/bills/s3599/BILLS-119s3599is.htm), January 2026), which adds a public plan to the Marketplaces and changes little else. Medicare-X is the better-known moderate bill, but it also expands the premium credits, so its score would mostly show the credits. Running S. 3599 with and without enhanced credits covers most of that ground.

| | Proposed | In the bills |
|---|---|---|
| Who can buy | Anyone who can buy on the exchange, all areas | S. 3599: exchange only. [S. 3369](https://www.govinfo.gov/content/pkg/BILLS-119s3369is/html/BILLS-119s3369is.htm) (Medicare-X) adds small employers. [H.R. 3911](https://www.govinfo.gov/content/pkg/BILLS-119hr3911ih/html/BILLS-119hr3911ih.htm) (Choose Medicare) adds large ones too |
| Payment rates | Medicare rates for hospitals and doctors | S. 3599: negotiated, with Medicare as the default. S. 3369: Medicare, up to 50% more in rural areas. H.R. 3911: between Medicare and private rates |
| Plans | Bronze, silver, gold | S. 3599: all three. S. 3369: silver and gold. H.R. 3911: gold |
| Premium | Covers its own costs, with full risk adjustment | All three require premiums to cover costs. None mentions risk adjustment |
| Credit benchmark | Current law: second-lowest silver, counting the public plan | S. 3599 and S. 3369 leave it. H.R. 3911 moves it to gold |
| Enhanced credits | Not included | S. 3369 and H.R. 3911 also expand credits |
| Start | 2028 | S. 3599 says 2027, which leaves no time |

## First version

1. The public plan's price is the private price times one ratio, built from payment rates and administrative cost.
2. A fixed share of buyers takes the public plan, shown as a range. This replaces the current choice between near-identical plans, whose key setting has no source.
3. Private insurers don't respond. Show one alternative where they do.
4. Everything else, including employers, runs through the shared engine.

## What it will be compared with

| | Uninsured (M) | Employer coverage (M) | Federal |
|---|---:|---:|---|
| RAND 2020, on the Marketplace, for 2022 | -0.1 to -1.2 | -0.1 to -0.4 | Credits fall |
| RAND 2020, off the Marketplace | -2.8 | -0.6 | Credits fall |
| Urban 2020, nongroup only | -0.16 to -0.23 | not checked | Saves $7B to $15B in 2020 |
| Current PROMPT, one year | -1.5 | -3.6 | Saves $19B |

RAND's credit savings run from $7B to $24B across its four versions, and one of them extends credits to 500% of poverty. RAND's payment rates are 79% and 93% of private rates, not Medicare rates. CBO has published design considerations (57020) but no estimate in our files.

## The problem to solve first

The current version moves 3.6M people out of employer coverage, against 0.6M at most in RAND. It has two possible sources: employers dropping coverage (about 1.5M workers lose offers, plus their families) and workers leaving offers they still have. Split the loss into those two parts before rebuilding. The buy-in shows a similar pattern. If the shared employer response causes it, the fix belongs in the core model, and the credits score would move too.

## Reasons not to trust a result

- A public plan priced the same as private plans changes coverage by more than 0.05M.
- Employer losses are large among workers whose offer costs less than the public plan.
- The answer depends mainly on the fixed share in step 2.

## Decisions for you

The base bill is settled: the owner left the choice of a moderate bill to us (December 23, 2026), and we chose S. 3599.

1. **Payment rates.** Recommend Medicare rates as the main case, with 125% for hospitals and 110% for doctors beside it.
2. **Enhanced credits.** Recommend scoring the public option alone, then with them.

Small employers stay out, since S. 3599 sells only on the exchange.
