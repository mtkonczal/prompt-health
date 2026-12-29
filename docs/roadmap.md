# Roadmap

Version 0.4.2 is a public beta. The enhanced credits scores can be cited. Work requirements is under review, and everything else is a draft. [Results and known problems](results_and_known_problems.md) says what's wrong today.

## Rules for every version

- No behavioral setting is fit to CBO, Urban or RAND. Starting enrollment and the ten-year Marketplace and Medicaid trends do follow CBO's baseline.
- Cleanup never changes results. Changes that move results get their own commits.
- The 2027 forecasts stay exactly as made, so they can be checked against what happens.
- The fast and slow tests pass before a version is tagged.

The rest are in `AGENTS.md`.

## Next: fixes from the code review

- **0.4.3:** errors that move results but don't need a new fit: price sensitivity in the ten-year scores, the Basic Health Program credit, tax on dropped employer plans, and the draft policies.
- **0.4.4:** rebuild the population files, charge couples the right premium when they choose coverage, and fit the model once more.

## Next: cost

Permanent credits cost about 43% more here than at CBO, with similar coverage. Higher premiums in PROMPT than in CBO's 2025 baseline explain about 57% to 69% of the gap ([memo](cbo_and_our_number.html)). The best lead on the rest is the tax recovered when people leave employer plans, where we appear to count much less than CBO. CBO publishes only the net, so that's an inference.

## Next: the draft policies

- **Medicare for America:** a smaller response to cost, and an illustrative path for years 1, 5 and 10.
- **Individual mandate and Medicare buy-in:** the gradual employer response.
- **MediKids:** a range that shows ages 19 to 25 separately.

## Open questions

- Work requirements: rerun the Arkansas test on enrolled people only, and handle missing survey values in the SNAP check.
- Medicare for America: coverage at offering firms with 1,000 or more workers is 5.2 points too high in stage 4. Is that acceptable for a draft?
- Medicare buy-in: how should supplemental coverage be treated? It flips the effect on premiums.

## Getting the data

`get_data.R` fetches the finished population files from the GitHub release `data-v1`, or rebuilds them from public data in about half an hour. If the release isn't available, use `--from=FOLDER`.
