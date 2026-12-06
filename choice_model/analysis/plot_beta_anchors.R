# =============================================================================
# plot_beta_anchors.R
# Put the two outside anchors for beta on one chart:
#   left:  take-up drop per +$40/month among credit-eligible singles at
#          100-300% FPL vs Finkelstein, Hendren and Shepard (2019): about 25%
#   right: enhanced-PTC reduction in uninsured singles vs a bridge from CBO
#          61734 (+3.6M insured in 2030, all ages) times the singles' share of
#          subsidized marketplace enrollment (0.39) or of lawfully present
#          uninsured at 100-400% FPL (0.53): 1.4M-1.9M. CBO's number includes
#          premium feedback (-7.6% benchmark premiums); this static model does not.
# Reads the latest fhs_comparison_*.csv and response_grid_*.csv.
#   Rscript choice_model/analysis/plot_beta_anchors.R
# =============================================================================
suppressPackageStartupMessages({ library(data.table); library(ggplot2) })
latest <- function(pat) tail(sort(Sys.glob(file.path("choice_model/output", pat))), 1)
fhs <- fread(latest("fhs_comparison_*.csv"))
grid <- fread(latest("response_grid_*.csv"))[mu == 0.5]

left <- fhs[, .(beta, value = pct_drop_per_40_month, series = "rho = 2e-04", panel = "A. Take-up drop per +$40/month (%)\n100-300% FPL credit-eligible singles")]
right <- rbind(
  grid[, .(beta, value = -eptc_un_m, series = sprintf("rho = %s", format(rho, scientific = TRUE)))],
  fhs[beta > max(grid$beta), .(beta, value = -eptc_uninsured_change_m, series = "rho = 2e-04")]
)[, panel := "B. Enhanced PTCs restored: fewer uninsured singles (millions)"]
pd <- rbind(left, right)
pd[, panel := factor(panel, levels = unique(c(left$panel[1], right$panel[1])))]

bands <- data.table(panel = factor(levels(pd$panel), levels = levels(pd$panel)),
                    ymin = c(24, 1.4), ymax = c(26, 1.9),
                    label = c("Finkelstein, Hendren & Shepard (2019): ~25%", "CBO 61734 bridged to singles: 1.4M-1.9M"))
g <- ggplot(pd, aes(beta * 1e4, value)) +
  geom_rect(data = bands, aes(xmin = -Inf, xmax = Inf, ymin = ymin, ymax = ymax), inherit.aes = FALSE, fill = "grey85") +
  geom_text(data = bands, aes(x = 0.3, y = ymax, label = label), inherit.aes = FALSE, hjust = 0, vjust = -0.5, size = 3.4, colour = "grey30") +
  geom_vline(xintercept = 6, linetype = "dashed", colour = "grey50") +
  geom_line(aes(colour = series), linewidth = 0.8) + geom_point(aes(colour = series), size = 1.6) +
  facet_wrap(~panel, scales = "free_y") +
  scale_colour_brewer(palette = "Dark2", name = "Risk aversion") +
  labs(title = "Price sensitivity in the singles model: two outside anchors disagree by about 2x",
       subtitle = "Single-person HIUs under 65, 2026, static. Shifters recalibrated at every beta. mu = 0.5. Dashed line: current default.",
       x = "beta, logit scale per $10,000 of annual cost", y = NULL) +
  theme_minimal(base_size = 12) + theme(panel.grid.minor = element_blank(), legend.position = "bottom")
out <- sub("fhs_comparison_", "beta_anchors_", sub("[.]csv$", ".png", latest("fhs_comparison_*.csv")))
ggsave(out, g, width = 12, height = 5, dpi = 150)
cat("Wrote", out, "\n")
