# Opus 5.5 code review: β(age) plumbing (2026-12-14)

Read-only review of `6d22ba0` plus the W12 working-tree fixes. **No live bug found.** Every reader of the scale and every constructor that subsets or drops `mem` was checked; the list is in the session record. Latent hazards to close before installing v0.2.5:

1. **A stale `hiu$beta_hiu` in prebuilt variants.** A variant built under one set of knots, form or family rule and then evaluated under another would silently use the first scale. No current caller does this. Fix: stamp a signature and stop on a mismatch.
2. **Scalar β overrides are silently ignored under knots.**
   - The `--beta` and `--d89-arm beta:X` options in `02_backcast_real_world.R` become no-ops.
   - `08_explore_expiration_mechanisms.R:244` and `01_validate_phase2_shifters.R:19-21` value money at 58.50.
   - Logs print "beta 58.50".
   - Fix: when knots are set, `cm_params` stops on explicit `beta_*_2021` overrides; L drops the inert scalars; exploratory scripts refuse to run with knots.
3. **Knots are ignored outside the 2021 utility form.** Fix: `cm_params` stops.
4. **Design note.** HIUs with no modeled member aged 19 or older (for example, adults held constant) get β(26), the top of the profile. Report the weighted share.
5. **Test gap.** No test runs the employer CV or the composites with knots set. Fix: add a slow test that flat knots reproduce the scalar run exactly (moments and firm signal).
