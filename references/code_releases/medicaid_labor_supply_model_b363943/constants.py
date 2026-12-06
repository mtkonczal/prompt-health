# Time conversions used throughout income and hours calculations.

# Time conversions  
WEEKS_PER_MONTH = 4
MONTHS_PER_YEAR = 12
WEEKS_IN_YEAR = 52

# Output columns returned from dhoursworked_calc (work_reseponse.py).
# Includes both channels, all four income scenarios, eligibility indicators,
# and intermediate Medicaid value variables for diagnostics.
HOURS_CALC_COLUMNS = [
        "dhrs",                         # Change in hours worked
        "income_option_imp",            # Income under policy option, imputed hours
        "income_option_obs",            # Income under policy option, observed hours
        "income_cl_imp",                # Income under current law, imputed hours
        "income_cl_obs",                # Income under current law, observed hours
        "eitc_obs",                     # EITC amount, observed income
        "eitc_imp",                     # EITC amount, imputed income
        "shours_imp",                   # Spouse hours, imputed
        "shours_obs",                   # Spouse hours, observed
        "mdcd_elig_cl_obs",             # Medicaid eligible, current law, observed
        "spouse_mdcd_elig_cl_obs",      # Spouse eligible, current law, observed
        "mdcd_elig_option_obs",         # Medicaid eligible, policy option, observed
        "spouse_mdcd_elig_option_obs",  # Spouse eligible, policy option, observed
        "mdcd_elig_cl_imp",             # Medicaid eligible, current law, imputed
        "spouse_mdcd_elig_cl_imp",      # Spouse eligible, current law, imputed
        "mdcd_elig_option_imp",         # Medicaid eligible, policy option, imputed
        "spouse_mdcd_elig_option_imp",  # Spouse eligible, policy option, imputed
        "mdcd_val_cl_obs", 
        "alt_cov_val_cl_obs",
        "mdcd_val_cl_imp", 
        "alt_cov_val_cl_imp", 
        "mdcd_val_option_obs", 
        "alt_cov_val_option_obs",
        "mdcd_val_option_imp", 
        "alt_cov_val_option_imp", 
        "income_channel",               # Income effect component
        "substitution_channel",         # Substitution effect component
]