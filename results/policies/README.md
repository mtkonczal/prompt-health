# Draft policy tables

None of these can be cited. They come from different versions:

| Files | Version |
|---|---|
| `mandate*.csv`, `medikids.csv`, all `m4a_stage*.csv` | 0.4.4 |
| Everything else, including `all.csv`, `buyin.csv`, `choice_act*.csv`, `choice_recursive*.csv` and `generic_to_choice.csv` | 0.3.15 to 0.4.0, kept as the record |

The current public option and CHOICE table is `results/v044/generic_to_choice.csv`. In it, the generic option with no insurer price match and offers held fixed is flagged: prices settled beside a jump of 0.002%, and its results are in line with the cases around it. The current buy-in score is in `choice_model/tests/expected_answers.csv`.
