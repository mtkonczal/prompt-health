# =============================================================================
# 04_models.R
# Spending groups, estimation sample, and the models behind each person's
# discrete distribution of health spending (CBO 2019 data paper, pp. 24-27).
#
# Model structure (per age/sex group, CBO Figure 9 groups):
#   (a) logit for any spending (group 1 = zero spending);
#   (b) ordered logit for the positive groups 2..14 among people with spending,
#       where group 14 is "more than $25,000";
#   (c) one extra ordered logit, pooled across age/sex groups, for which
#       sub-group a person over $25,000 falls in (CBO: "a regression model of
#       spending conditional on spending more than $25,000"). With 16 groups
#       the top is split at $50,000 and $100,000.
#   (d) multinomial logit for prior-year spending (ages 1+), used to impute it to the
#       CPS (CBO footnote 44: a cold-deck imputation from MEPS on all other
#       regressors).
# Estimation sample: MEPS respondents under 65 with private coverage in all 12
# months, as CBO specifies, and present in the prior year's file (the panel's
# second year) so prior-year spending is observed. Infants: see
# build_estimation_sample().
# =============================================================================

# CBO Figure 8 boundaries (2015 dollars there; base-year aligned dollars here).
cbo_base_edges <- c(0, 500, 1000, 1500, 2000, 3000, 4000, 5000, 7500, 10000, 15000, 20000, 25000)

# Upper boundaries of groups 1..n. Group 1 is exactly zero. n = 14 reproduces
# Figure 8; n = 16 (the released 2019 code's array length) splits ">$25,000"
# at $50,000 and $100,000. Other n >= 15 split the top at quantiles of aligned
# spending above $25,000 (see spending_group_edges(top_spend = ...)).
spending_group_edges <- function(n_groups, top_spend = NULL, top_w = NULL) {
  if (n_groups < 14) stop("n_groups must be >= 14 (CBO's Figure 8 groups, optionally with the top split).", call. = FALSE)
  extra <- n_groups - 14
  top_cuts <- if (extra == 0) numeric(0) else if (extra == 2) c(50000, 100000) else {
    if (is.null(top_spend)) stop("Need top_spend to place quantile cuts.", call. = FALSE)
    o <- order(top_spend); cw <- cumsum(top_w[o]) / sum(top_w)
    round(sapply(seq_len(extra) / (extra + 1), function(q) top_spend[o][which(cw >= q)[1]]), -3)
  }
  c(cbo_base_edges, top_cuts, Inf)   # length n_groups: upper bound of each group
}

assign_group <- function(x, edges) {
  g <- findInterval(x, edges, left.open = TRUE) + 1L   # (0, 500] -> 2, ..., (25000, Inf] -> 14 or further
  g[x <= 0] <- 1L
  pmin(g, length(edges))
}

model_group <- function(age, female) {
  factor(data.table::fcase(age <= 18, "kids_0_18", female == 0 & age <= 39, "male_19_39", female == 1 & age <= 39, "female_19_39",
                           female == 0, "male_40_64", default = "female_40_64"),
         c("kids_0_18", "male_19_39", "female_19_39", "male_40_64", "female_40_64"))
}

age_cat <- function(age) {
  factor(as.character(cut(age, c(-Inf, 0, 5, 12, 18, 25, 34, 39, 49, 54, 59, 64), labels =
    c("0", "1-5", "6-12", "13-18", "19-25", "26-34", "35-39", "40-49", "50-54", "55-59", "60-64"))),
    c("0", "1-5", "6-12", "13-18", "19-25", "26-34", "35-39", "40-49", "50-54", "55-59", "60-64"))
}

# Prior-year total spending (raw MEPS dollars of the prior year), in bins.
# Infants have no prior year; they are coded "0" and their difference is
# carried by the age-0 dummy (a separate "infant" level would be collinear
# with it).
prior_levels <- c("0", "1-1000", "1001-3000", "3001-8000", "8001-20000", "20000+")
prior_bin <- function(x, age) {
  b <- as.character(cut(x, c(-Inf, 0, 1000, 3000, 8000, 20000, Inf), labels = prior_levels))
  b[age == 0] <- "0"
  factor(b, prior_levels)
}

prior_coarse <- function(pb) {
  factor(data.table::fcase(pb %in% c("0", "1-1000", "1001-3000"), "le3000",
                           pb %in% c("3001-8000", "8001-20000"), "3001-20000", default = "gt20000"),
         c("le3000", "3001-20000", "gt20000"))
}

# Right-hand side by model group. Children's model: no own education; sex enters
# as a regressor. Disability for children only exists at ages 15-18 (CPS universe).
rhs_terms <- function(mg, with_prior = TRUE) {
  base <- c("agec", "race", "health", "disabled", "famsize", "pov")
  if (mg == "kids_0_18") base <- c(base, "female") else base <- c(base, "educ")
  if (with_prior) base <- c(base, "prior")
  base
}

# Level maps that merge rare categories (fewer than `min_n` sample members in
# the fitting sample, or in its positive-spending subset) into a neighbor, so
# each logit is identified. Ordered variables merge into the adjacent level;
# race merges into "other". The same map is applied at prediction time.
level_maps <- function(x, xp, terms, min_n = 25L) {
  maps <- list()
  for (v in terms) {
    if (!is.factor(x[[v]])) next
    lev <- levels(x[[v]]); map <- stats::setNames(lev, lev)
    repeat {
      cur <- unique(map)
      n <- sapply(cur, function(l) min(sum(map[as.character(x[[v]])] == l), sum(map[as.character(xp[[v]])] == l)))
      rare <- cur[n < min_n]
      if (!length(rare) || length(cur) <= 2) break
      r <- rare[1]; k <- match(r, cur)
      to <- if (v == "race" && r != "other") "other" else if (k > 1) cur[k - 1] else cur[k + 1]
      map[map == r] <- to
    }
    maps[[v]] <- map
  }
  maps
}

apply_level_maps <- function(x, maps) {
  x <- data.table::copy(x)
  for (v in names(maps)) {
    val <- as.character(x[[v]])
    if (any(!val %in% names(maps[[v]]))) stop(sprintf("Unknown level of %s: %s", v,
                                                     paste(unique(val[!val %in% names(maps[[v]])]), collapse = ",")), call. = FALSE)
    data.table::set(x, j = v, value = factor(maps[[v]][val], unique(maps[[v]])))
  }
  x
}

fit_weighted_polr <- function(formula, data, w) {
  data$.w <- w / mean(w)
  # Survey weights are not integers; glm's starting-value fit inside polr warns
  # about that, which is harmless. Any other warning is passed through.
  withCallingHandlers(MASS::polr(formula, data = data, weights = .w, Hess = FALSE, method = "logistic"),
                      warning = function(w) if (grepl("non-integer", conditionMessage(w))) invokeRestart("muffleWarning"))
}

# ---- Estimation sample ----------------------------------------------------------
# `cohorts`: list of list(cur = aligned data.table for year t, prior = raw data
# for t-1, panel = the panel in its second year, to_base = dollar factor that
# puts year-t aligned spending in base-year dollars).
build_estimation_sample <- function(cohorts) {
  data.table::rbindlist(lapply(cohorts, function(co) {
    pr <- co$prior[, .(DUPERSID, prior_exp = TOTEXP)]
    # Infants have no prior year and few are privately covered for all 12
    # months (most are born mid-year), so for age 0 we take both panels and
    # require private coverage in every month they are in scope (any private,
    # never Medicaid/CHIP).
    x <- co$cur[(PANEL == co$panel & age < 65 & full_year_private == TRUE) |
                (age == 0 & any_private == TRUE & MCDEV != 1)]
    x <- merge(x, pr, by = "DUPERSID", all.x = TRUE)
    x <- x[!is.na(prior_exp) | age == 0]
    x[, spend := tot_al * co$to_base]
    x[, w := w_al / mean(w_al)]
    x[, cohort := co$label]
    x
  }), fill = TRUE)
}

fit_spending_models <- function(est, edges) {
  n_groups <- length(edges); n_base <- 14L
  est[, grp := assign_group(spend, edges)]
  est[, grp_base := pmin(grp, n_base)]
  est[, prior := prior_bin(prior_exp, age)]
  est[, agec := age_cat(age)]
  est[, mg := model_group(age, female)]
  models <- list()
  for (mg_ in levels(est$mg)) {
    x <- est[mg == mg_]
    terms <- rhs_terms(mg_)
    maps <- level_maps(x, x[grp > 1], terms)
    x <- apply_level_maps(x, maps)
    f_any <- stats::as.formula(paste("any ~", paste(terms, collapse = " + ")))
    x[, any := as.integer(grp > 1)]
    m_any <- suppressWarnings(stats::glm(f_any, data = x, weights = w / mean(w), family = stats::binomial()))
    xp <- x[any == 1]
    xp[, y := factor(grp_base, 2:n_base, ordered = TRUE)]
    f_pos <- stats::as.formula(paste("y ~", paste(terms, collapse = " + ")))
    m_pos <- fit_weighted_polr(f_pos, xp, xp$w)
    # Prior-year spending imputation model (not for infants).
    xq <- x[age > 0]
    xq[, prior := droplevels(prior)]
    terms_q <- rhs_terms(mg_, with_prior = FALSE)
    f_q <- stats::as.formula(paste("prior ~", paste(terms_q, collapse = " + ")))
    xq[, .w := w / mean(w)]
    m_prior <- nnet::multinom(f_q, data = xq, weights = .w, trace = FALSE, maxit = 500)
    if (length(stats::coef(m_pos)) != ncol(stats::model.matrix(f_pos[-2], xp)) - 1)
      stop("Positive-spending model is rank deficient for ", mg_, call. = FALSE)
    models[[mg_]] <- list(any = m_any, pos = m_pos, prior = m_prior, terms = terms, terms_prior = terms_q,
                          maps = maps, n = nrow(x), n_pos = nrow(xp))
  }
  # Extra model for spending above $25,000, pooled across age/sex groups.
  top <- NULL
  if (n_groups > n_base) {
    xt <- est[grp >= n_base]
    xt[, y := factor(grp, n_base:n_groups, ordered = TRUE)]
    xt[, fairpoor := as.integer(health == "fairpoor")]
    xt[, priorc := prior_coarse(prior)]
    f_top <- y ~ mg + fairpoor + disabled + priorc
    # Two sub-groups (n_groups = 15) is a binary logit; three or more, ordered.
    top_fit <- if (nlevels(xt$y) == 2) {
      xt[, y2 := as.integer(y == levels(y)[2])]
      suppressWarnings(stats::glm(y2 ~ mg + fairpoor + disabled + priorc, data = xt, weights = w / mean(w),
                                  family = stats::binomial()))
    } else fit_weighted_polr(f_top, xt, xt$w)
    top <- list(fit = top_fit, n = nrow(xt))
  }
  list(models = models, top = top, edges = edges, n_groups = n_groups, n_base = n_base)
}

# Probabilities of each spending group for rows of `x` (which must carry the
# covariates and `prior`). Returns an n x n_groups matrix.
predict_group_probs <- function(fit, x) {
  # predict() methods for polr and multinom live in these namespaces; load them
  # explicitly because cached models are read back without refitting.
  loadNamespace("MASS"); loadNamespace("nnet")
  n_base <- fit$n_base; G <- fit$n_groups
  P <- matrix(NA_real_, nrow(x), G)
  mgv <- as.character(x$mg)
  for (mg_ in names(fit$models)) {
    i <- which(mgv == mg_)
    if (!length(i)) next
    m <- fit$models[[mg_]]
    xi <- apply_level_maps(x[i], m$maps)
    p_any <- stats::predict(m$any, newdata = xi, type = "response")
    p_pos <- stats::predict(m$pos, newdata = xi, type = "probs")
    if (is.null(dim(p_pos))) p_pos <- matrix(p_pos, nrow = 1)
    P[i, 1] <- 1 - p_any
    P[i, 2:n_base] <- p_any * p_pos
  }
  if (G > n_base) {
    xt <- data.table::data.table(mg = factor(mgv, names(fit$models)), fairpoor = as.integer(x$health == "fairpoor"),
                                 disabled = x$disabled, priorc = prior_coarse(x$prior))
    if (inherits(fit$top$fit, "glm")) {
      p2 <- stats::predict(fit$top$fit, newdata = xt, type = "response")
      pt <- cbind(1 - p2, p2)
    } else {
      pt <- stats::predict(fit$top$fit, newdata = xt, type = "probs")
      if (is.null(dim(pt))) pt <- matrix(pt, nrow = 1)
    }
    P[, n_base:G] <- P[, n_base] * pt
  }
  P
}

# Donor pools of aligned spending (base-year dollars) by model group x spending
# group, from all full-year-private MEPS people under 65 in the pooled years
# (not only the panel-linked estimation sample).
build_donor_pool <- function(pool, edges) {
  pool <- data.table::copy(pool)
  pool[, grp := assign_group(spend, edges)]
  pool[, mg := model_group(age, female)]
  pool[grp > 1, .(mg = as.character(mg), grp, spend, w)]
}
