# Roadmap

Version 0.4.0 is a public beta. The enhanced credits and work requirements scores can be cited. Everything else is a draft. [Results and known problems](results_and_known_problems.md) says what's wrong today.

## Rules for every version

- Nothing is fit to CBO, Urban or RAND.
- Cleanup never changes results. Changes that move results get their own commits.
- The 2027 forecasts stay exactly as made, so they can be checked against what happens.
- The fast and slow tests pass before a version is tagged.

The rest are in `AGENTS.md`.

## Next: cost

Permanent credits cost about 40% more here than at CBO, with similar coverage. The best lead is the credit per new enrollee. Most of the gap is above 400% of poverty.

## Next: the draft policies

- **Medicare for America:** a smaller response to cost, and an illustrative path for years 1, 5 and 10.
- **Individual mandate and Medicare buy-in:** the gradual employer response.
- **MediKids:** a range that shows ages 19 to 25 separately.

## Open questions

- Medicare for America: coverage at offering firms with 1,000 or more workers is 5.2 points too high in stage 4. Is that acceptable for a draft?
- Medicare buy-in: how should supplemental coverage be treated? It flips the effect on premiums.
- Two saved Medicare for America tables, `m4a_stage3_cases.csv` and `m4a_stage3_stop_rule.csv`, have an out-of-date "Employee-plus-one tier" row. It was saved before an engine fix (`6e11bab`).

## Getting the data

`get_data.R` fetches the finished population files from the GitHub release `data-v1`, or rebuilds them from public data in about half an hour. If the release isn't available, use `--from=FOLDER`.
