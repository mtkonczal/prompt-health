# `ident_d72` fails at HEAD: locale, not a model change

December 8, 2026. PROMPT v0.1.10 (`d72`), HEAD `5dfb81a`. Exploratory diagnostic (D28 does not apply). Serves PROJECT_STATE "Now" item 2.

**Bottom line.** No model output changed. The gate fails because it hashes `serialize(matrix, NULL)`, and R's serialization format 3 writes the session's native encoding into its header. The fixture was written in a UTF-8 session; the gate now runs in a shell with no `LANG` set (C locale), so the header says `US-ASCII` instead of `UTF-8` and every md5 differs. Run in a UTF-8 locale, `ident_d72` reports IDENTICAL at HEAD. This is the same artifact already diagnosed for `ident_legacy` and `ident_new` on 2026-12-06 (`step2_v5_p4_d34_results.md`, section 8), where the fix was left as an owner call and not made. It has now recurred.

## Evidence

1. **Gate under UTF-8.** `LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 Rscript choice_model/tests/check_defaults_identity.R --fixture=choice_model/tests/fixtures/defaults_d72.rds d72` at HEAD: all four cases `|dR| 0`, `sP_md5 MATCH`, `fP_md5 MATCH`, `IDENTICAL`. In the agent shell (`LANG` empty) the same command reports `DIFFERENT`.
2. **Objects are identical across locales.** I ran the gate's computation (sourced `choice_model/R`, `cm_params(preset = "d72")`, `eval_both` for the four cases) once in each locale and saved the outputs. For all eight matrices, `identical()` is TRUE, max |difference| is 0, attributes are `dim, dimnames` in the same order, and dimnames are identical. Source-file order from `sort(list.files())` is the same in both locales.
3. **Only the header differs.** For `current_law_2026_1` singles: the serialized length is 1,656,137 bytes in C and 1,656,134 bytes in UTF-8 (3 bytes: `US-ASCII` vs `UTF-8`). The UTF-8 md5 is `486956cb...`, which is the fixture value. With the header removed, both serializations have the same md5 (`142fb5cf...`).
4. **No input changed.** `asec2026_persons_v4.rds` (Nov 25), `asec2026_hiu_wealth_v4.rds` (Nov 26) and the `choice_model/data` plan files (Nov 26) all predate the fixture (Dec 6 20:17). R is 4.4.2. `projid_d72` passes because it compares CSV values, not serialized objects.

Why it recurs: Claude Code agent shells start without `LANG`, while the owner's Terminal sets a UTF-8 locale. Whether the gate passes depends on who launched it.

## Recommended fix (owner to rule)

Make the hash locale-independent so the gate means the same thing in any shell. Two options. Neither edits `choice_model/tests/fixtures/`.

- **A (recommended): normalize the header in `mat_md5()`** in `choice_model/tests/check_defaults_identity.R`. Before hashing, rewrite the format-3 encoding field (bytes 15 onward: a 4-byte big-endian length, then the name) to `UTF-8`. Existing md5s in `defaults_legacy.rds`, `defaults_new.rds` and `defaults_d72.rds` stay valid, so no re-baseline is needed. Checked in scratch (not in the repo): this function, applied to the C-locale matrices from step 2, matches all eight `defaults_d72.rds` md5s, and also matches them in a UTF-8 session. Before adopting it, run the full gate suite in a C shell to confirm `ident_legacy` and `ident_new` pass too.
- **B (minimal): export a UTF-8 locale in `choice_model/ops/run_gates.sh`** (`export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8` next to the thread pins). One line, but a direct `Rscript check_defaults_identity.R` call outside the gate script still fails in a C shell, and it assumes the locale exists on the machine.

A and B can be combined. Not recommended: switching to `serialize(..., version = 2)` or hashing values only, since either changes every stored md5 and requires a re-baseline of all three fixtures under a recorded decision.

Until a ruling, run gates with `LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8` and report the locale with the result.
