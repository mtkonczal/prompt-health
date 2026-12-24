# 2027 forecasts

Forecasts of 2027 coverage made in December 2026, before any 2027 data existed. **Never edit these files.** They'll be graded against 2027 enrollment data under the rules in `docs/research/preregistrations/prospective_2027_decisions.md`. The model has changed since, so running today's code gives different numbers. That's expected, and it isn't a reason to update these.

| File | Made | Git tag | Commit | SHA-256 |
|---|---|---|---|---|
| `prospective_2027_forecasts_addendum1.csv` (**the graded record**) | December 11, 2026 | `forecast-2027` | `f410b32` | `f7c50d04a65d1f8dcd2eb70ae75f2e4c56f6b21a2771dcfda4f11524c271ba2f` |
| `prospective_2027_forecasts.csv` (first version, replaced after code corrections; report it beside the graded one) | December 10, 2026 | `forecast-2027-original` | `c3ff448` | `82fec94b5ceb1c20eb9ac318b13b94a944831dd0321dd02c5ff0629cefff326d` |
| `prospective_2027_forecasts_A.csv` (a second calibration, since retired) | December 12, 2026 | none | `06c28ba` | `b05f16142e7e8b4e0f8a36dabe10adbd872737a68978ecc21e728ad1b4c3f38f` |

The decision documents give these files' old location, `results/validation_v2/`. They moved here on December 24, 2026, with their contents unchanged.

## Can they be reproduced?

Yes. On December 24, 2026, the code at the first two tags gave both files byte for byte, in about two minutes each. The third wasn't rerun.

Each tag holds the settings (`choice_model/config/v02_literature.R`) and the script (`choice_model/validation_v2/predict_2027.R`). The script also reads these files, which aren't in git:

- `data/processed/base_file/asec2026_persons_v6_areas.rds`, SHA-256 `6ea6924484ffc0ae79376baad5042ef5b5c90e9e9423e0c98a575f8496a65d71`
- `data/processed/base_file/synthetic_firms_M_v6.rds`, SHA-256 `aca5793142adc63d13b00073c4da00d66efdea2f8eb647e6f4deec7f3936660e`
- `data/processed/base_file/asec2026_hiu_wealth_v5.rds`, SHA-256 `56760f1cdb0bdf207564ebf5351e8b44afa86700f078995144b2f1f4f721708c`
- CBO's January 2026 demographic projections (publication 57059), under `data/raw/`
- CBO's premium growth model, with its `b251028i` macro forecast, under `references/code_releases/github/`
- CBO's spreadsheets under `references/baselines/`

To rerun one, from the top folder:

```bash
git worktree add ../forecast-2027 forecast-2027
cd ../forecast-2027
ln -s ../prompt-health/data data
mkdir -p references/code_releases
ln -s ../../../prompt-health/references/code_releases/github references/code_releases/github
cp ../prompt-health/references/baselines/*.xlsx references/baselines/
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/predict_2027.R /tmp/forecast_2027.csv
```
