# =============================================================================
# 2d_rename_label.R   (translates CBO's 2d_rename_label.do)
#
# (a) Map Census FIPS state codes to SOI state codes (1-51, alphabetical with
#     DC = 9), dropping gestfips.
# (b) Rescale weights to millions of persons. The ASEC weights carry two
#     implied decimals, so weight/100 is persons and weight/10^8 is millions.
#
# Value labels for HHDFMX and PERRP (CBO defines them here) are kept as lookup
# tables at the bottom, used by the README and for readable output.
# =============================================================================

SOI_STATE_NAMES <- c("Alabama", "Alaska", "Arizona", "Arkansas", "California", "Colorado",
  "Connecticut", "Delaware", "DC", "Florida", "Georgia", "Hawaii", "Idaho", "Illinois",
  "Indiana", "Iowa", "Kansas", "Kentucky", "Louisiana", "Maine", "Maryland",
  "Massachusetts", "Michigan", "Minnesota", "Mississippi", "Missouri", "Montana",
  "Nebraska", "Nevada", "New Hampshire", "New Jersey", "New Mexico", "New York",
  "North Carolina", "North Dakota", "Ohio", "Oklahoma", "Oregon", "Pennsylvania",
  "Rhode Island", "South Carolina", "South Dakota", "Tennessee", "Texas", "Utah",
  "Vermont", "Virginia", "Washington", "West Virginia", "Wisconsin", "Wyoming")

rename_label <- function(d) {
  d <- data.table::copy(d)

  # FIPS codes skip 3, 7, 14, 43 and 52; SOI codes are consecutive.
  f <- d$gestfips
  state <- rep(NA_integer_, length(f))
  state[f >= 1  & f <= 2]  <- f[f >= 1  & f <= 2]
  state[f >= 4  & f <= 6]  <- f[f >= 4  & f <= 6]  - 1L
  state[f >= 8  & f <= 13] <- f[f >= 8  & f <= 13] - 2L
  state[f >= 15 & f <= 42] <- f[f >= 15 & f <= 42] - 3L
  state[f >= 44 & f <= 51] <- f[f >= 44 & f <= 51] - 4L
  state[f >= 53 & f <= 56] <- f[f >= 53 & f <= 56] - 5L
  if (anyNA(state)) stop("2d: unmapped gestfips value(s): ", paste(unique(f[is.na(state)]), collapse = ", "), call. = FALSE)
  d[, state := as.integer(state)]
  d[, gestfips := NULL]

  # Weights in millions (doubles, as in Stata with `set type double`).
  d[, hwt_mln := hsup_wgt / 10^8]   # household weight
  d[, fwt_mln := fsup_wgt / 10^8]   # family weight
  d[, pwt_mln := marsupwt / 10^8]   # person (ASEC supplement) weight
  d[]
}

# HHDFMX labels (SF = related subfamily, RP = reference person, UF = unrelated subfamily).
HHDFMX_LABELS <- c(
  `1` = "householder", `2` = "spouse",
  `3` = "YNG Chld sngl SF RP", `4` = "YNG Chld sngl no SF", `5` = "YNG Chld mrrd SF RP",
  `6` = "YNG Chld mrrd SP of SF RP", `7` = "YNG Chld mrrd no SF", `8` = "ADLT Chld sngl SF RP",
  `9` = "ADLT Chld sngl no SF", `10` = "ADLT Chld mrrd SF RP", `11` = "ADLT Chld mrrd SP of SF RP",
  `12` = "ADLT Chld mrrd no SF", `23` = "YNG GrChld sngl SF RP", `24` = "YNG GrChld sngl Child of SF",
  `25` = "YNG GrChld sngl no SF", `26` = "YNG GrChld mrrd SF RP", `27` = "YNG GrChld mrrd SP of SF RP",
  `29` = "YNG GrChld mrrd no SF", `30` = "ADLT GrChld sngl SF RP", `31` = "ADLT GrChld sngl no SF",
  `32` = "ADLT GrChld mrrd SF RP", `33` = "ADLT GrChld mrrd SP of SF RP", `34` = "ADLT GrChld mrrd no SF",
  `35` = "YNG OthRltv sngl SF RP", `36` = "YNG OthRltv sngl Child of SF", `37` = "YNG OthRltv sngl no SF",
  `38` = "YNG OthRltv mrrd SF RP", `39` = "YNG OthRltv mrrd SP of SF RP", `40` = "YNG OthRltv mrrd no SF",
  `41` = "ADLT OthRltv sngl SF RP", `42` = "ADLT OthRltv sngl no SF", `43` = "ADLT OthRltv mrrd SF RP",
  `44` = "ADLT OthRltv mrrd SP of SF RP", `45` = "ADLT OthRltv mrrd no SF",
  `46` = "Unrelated Family RP", `47` = "SP of UF RP", `48` = "YNG Child sngl of UF RP",
  `49` = "No FM householder", `50` = "Secondary Indiv", `51` = "In Group Qtrs")

PERRP_LABELS <- c(
  `40` = "RP with relatives", `41` = "RP no relatives", `42` = "Spouse",
  `43` = "Unmarried partner with relatives", `44` = "Unmarried partner no relatives", `45` = "Spouse (same sex)",
  `46` = "Unmarried partner with relatives (same sex)", `47` = "Unmarried partner no relatives (same sex)",
  `48` = "Child", `49` = "Grandchild", `50` = "Parent", `51` = "Sibling", `52` = "Other relative of RP",
  `53` = "Foster child", `54` = "Housemate with relatives", `55` = "Housemate no relatives",
  `56` = "Boarder with relatives", `57` = "Boarder no relatives",
  `58` = "Other nonrelative with relatives", `59` = "Other nonrelative no relatives")
