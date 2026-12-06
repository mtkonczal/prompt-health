from .constants import WEEKS_PER_MONTH, MONTHS_PER_YEAR
from .medicaid_eligibility import mdcd_calc

# Calculates monthly household income = wage earnings + value of health insurance.
#
# Health insurance value depends on Medicaid eligibility:
#   - Eligible: receives Medicaid value (mdcd_val_dict)
#   - Not eligible: receives alternative coverage value scaled by take-up
#     probabilities (alt_cov_rates_dict) and coverage valuation factors
#     (value_alt_coverage_mktpl, value_alt_coverage_esi)
#
# Alternative coverage rates differ by:
#   - Income level (FPL bracket) 
#   - Reason for loss: work requirement failure (marketplace_wr, esi_wr)
#     vs. other reasons (marketplace_ee, esi_ee)
#
# income_calc routes to one of five sub-functions based on policy type
# and subgroup:
#   _calculate_current_law_income               — cl=1 (any subgroup)
#   _calculate_work_requirement_policy_income   — wr=1, subgrp="adults"
#   _calculate_adult_eligibility_loss_income    — wr=0, subgrp="adults"
#   _calculate_child_eligibility_loss_income    — wr=0, subgrp="children"
#   _calculate_disabled_eligibility_loss_income — wr=0, subgrp="disabled"

def calculate_annual_fpl(family_size, fpl_dict):
    """Calculate annual FPL for given family size."""
    return (
        fpl_dict["first_person"] + 
        (family_size - 1) * fpl_dict["additional_person"]
    )

def calculate_family_medicaid_value(adults, adults_mdcd, kids, mdcd_val_dict):
    """
    Calculate monthly Medicaid value for kids and adults in family.
    
    Returns
    -------
    float : Monthly dollar value of Medicaid for adults on Medicaid
    float : Monthly dollar value of Medicaid for adults not on Medicaid
    float : Monthly dollar value of Medicaid for kids
    """
    adult_value = (adults_mdcd * mdcd_val_dict["Adults NE"]) / MONTHS_PER_YEAR
    adults_offmdcd_value = ((adults - adults_mdcd) * mdcd_val_dict["Adults NE"]) / MONTHS_PER_YEAR
    child_value = (kids * mdcd_val_dict["Children"]) / MONTHS_PER_YEAR

    return adult_value, adults_offmdcd_value, child_value

def calculate_disabled_family_medicaid_value(adults, adults_mdcd, kids, disabled_adults, disabled_kids, mdcd_val_dict):
    """
    Calculate monthly Medicaid value for disabled and nondisabled in family.
    
    Returns
    -------
    float : Monthly dollar value of Medicaid for adults
    float : Monthly dollar value of health insurance for adults not on Medicaid
    float : Monthly dollar value of Medicaid for kids
    float : Monthly dollar value of Medicaid for the disabled
    float : Monthly dollar value of Medicaid for non-disabled
    float : Monthly dollar value of health insurance for non-disabled not on Medicaid
    """
    # Check that number of adults on Medicaid is greater than or equal to the number of disabled adults 
    if adults_mdcd < disabled_adults:
        raise ValueError(
            f"Number of adults on Medicaid ({adults_mdcd}) cannot be less than number of disabled adults ({disabled_adults})"
        )

    disabled_value = ((disabled_adults + disabled_kids) * mdcd_val_dict["Disabled"]) / MONTHS_PER_YEAR
    
    nondisabled_onmdcd_value = (
        ((adults_mdcd - disabled_adults) * mdcd_val_dict["Adults NE"]) 
        + ((kids - disabled_kids) * mdcd_val_dict["Children"])
        ) / MONTHS_PER_YEAR
    
    nondisabled_offmdcd_value = (
        ((adults - adults_mdcd) * mdcd_val_dict["Adults NE"]) / MONTHS_PER_YEAR
    )

    adult_medicaid_value = (
        (adults_mdcd - disabled_adults) * mdcd_val_dict["Adults NE"]
        + disabled_adults * mdcd_val_dict["Disabled"]
        ) / MONTHS_PER_YEAR

    adult_offmdcd_value = (
        (adults - adults_mdcd) * mdcd_val_dict["Adults NE"]
        ) / MONTHS_PER_YEAR
    
    kids_medicaid_value = (
        (kids - disabled_kids) * mdcd_val_dict["Children"]
        + disabled_kids * mdcd_val_dict["Disabled"]
        ) / MONTHS_PER_YEAR

    return (adult_medicaid_value, 
            adult_offmdcd_value,
            kids_medicaid_value, 
            disabled_value, 
            nondisabled_onmdcd_value, 
            nondisabled_offmdcd_value)

def get_alt_coverage_rate(monthly_earnings, monthly_fpl_threshold, alt_cov_rates_dict):
    """
    Get alternative coverage rate based on income as % of FPL.
    
    Alternative coverage includes ESI and marketplace plans that people
    obtain after losing Medicaid, either by work requirements or ending eligibility. 
    Rates vary by income level.
    
    Parameters
    ----------
    monthly_earnings : float
        Household monthly earnings
    monthly_fpl_threshold : float
        Monthly FPL threshold for this household size
    alt_cov_rates_dict : dict
        Coverage rates by FPL bracket
    
    Returns
    -------
    dict : Probabilities (0-1) of obtaining different types of alternative coverage under 
        losing Medicaid due to work requirements vs ending eligibility
    """
    if monthly_earnings < (monthly_fpl_threshold * 0.5):
        # 0-50% FPL: Lowest alternative coverage rate
        return alt_cov_rates_dict["0-50% FPL"]
    
    elif monthly_earnings < (monthly_fpl_threshold * 2):
        # 50-200% FPL: Average of middle brackets (was calculated outside of program)
        return alt_cov_rates_dict["50-200% FPL"] 
    
    else:
        # 200%+ FPL: Highest alternative coverage rate
        return alt_cov_rates_dict["200+% FPL"]

def all_adults_eligible(adults, primary_elig, spouse_elig):
    """
    Check if all adults in household are Medicaid eligible.
    
    For households with 3+ adults, we only model the primary adult and
    one spouse. Remaining adults are assumed to follow the primary adult's
    eligibility outcome.
    """
    if adults == 1:
        return primary_elig
    elif adults >= 2:
        # For 3+ adult households, we only track primary + one spouse.
        # Additional adults are not modeled separately.
        return primary_elig and spouse_elig
    else:
        raise ValueError(f"adults must be >= 1, got {adults}")

def no_adults_eligible(adults, primary_elig, spouse_elig):
    """Check if no adults in household are Medicaid eligible."""
    if adults == 1:
        return not primary_elig
    elif adults >= 2:
        # For 3+ adult households, we only track primary + one spouse.
        # Additional adults are not modeled separately.
        return not primary_elig and not spouse_elig
    else:
        raise ValueError(f"adults must be >= 1, got {adults}")

def one_of_two_adults_eligible(adults, primary_elig, spouse_elig):
    """
    Check if exactly one of two adults is Medicaid eligible
    
    For 3+ adult households, this checks only the primary and spouse.
    Additional adults beyond the first two are not individually modeled.
    """

    if adults == 1:
        return False  # Can't have "one of two" with only one adult
    elif adults >= 2:
        return primary_elig != spouse_elig
    else:
        raise ValueError(f"adults must be >= 1, got {adults}")

 # --- Income Calculation by Scenario --- #

def _calculate_current_law_income(
    monthly_earnings,
    mdcd_elig,
    alt_cov_rates,
    adult_medicaid_value,
    adults_offmdcd_value,
    kids_medicaid_value,
    general_dict,
):
    """
    Calculate income based on current law Medicaid eligibility rules 
    
    If main adult is eligible, all adults and kids on Medicaid receive Medicaid value, 
    and if there are more adults than adults on Medicaid (as may be true for child cases), 
    those adults get alternate coverage value. If main adult is not eligible, then 
    everyone gets alternate coverage value

    """
    if mdcd_elig:
        mdcd_value = kids_medicaid_value + adult_medicaid_value
        alt_cov_value = (
            ((alt_cov_rates["marketplace_ee"] * general_dict["value_alt_coverage_mktpl"]) 
            + (alt_cov_rates["esi_ee"] * general_dict["value_alt_coverage_esi"]))
            * adults_offmdcd_value
        )
        monthly_income = monthly_earnings + mdcd_value + alt_cov_value
    else:
        alt_cov_value = (
            ((alt_cov_rates["marketplace_ee"] * general_dict["value_alt_coverage_mktpl"]) 
            + (alt_cov_rates["esi_ee"] * general_dict["value_alt_coverage_esi"]))
            * (adult_medicaid_value + adults_offmdcd_value + kids_medicaid_value)
        )
        mdcd_value = 0
        monthly_income = monthly_earnings + alt_cov_value + mdcd_value

    return monthly_income, mdcd_value, alt_cov_value

def _calculate_work_requirement_policy_income(
    adults,
    monthly_earnings,
    mdcd_elig,
    spouse_mdcd_elig,
    policy_dict,
    alt_cov_rates,
    mdcd_val_dict,
    adult_medicaid_value, 
    kids_medicaid_value,
    monthly_fpl_threshold,
    general_dict,
    ):

    """
    Calculate income when analyzing work requirement policies

    """
    
    # ------------------------------------------------------------------------
    # CASE 1: All adults are eligible → Full Medicaid value
    # ------------------------------------------------------------------------
    if all_adults_eligible(adults, mdcd_elig, spouse_mdcd_elig):
        mdcd_value = adult_medicaid_value + kids_medicaid_value
        alt_cov_value = 0
        monthly_income = monthly_earnings + mdcd_value + alt_cov_value

    # ------------------------------------------------------------------------
    # CASE 2: No adults eligible
    # ------------------------------------------------------------------------
    elif no_adults_eligible(adults, mdcd_elig, spouse_mdcd_elig):
        
        # CASE 2A: Income below threshold, kids keep Medicaid
        if (monthly_earnings < (policy_dict["elig_fpl_max"] * monthly_fpl_threshold)) and policy_dict["kids_keep"]:
            adult_alt_cov_value = (
                ((alt_cov_rates["marketplace_wr"] * general_dict["value_alt_coverage_mktpl"]) 
                + (alt_cov_rates["esi_wr"] * general_dict["value_alt_coverage_esi"]))
                * adult_medicaid_value
            )
            mdcd_value = kids_medicaid_value
            alt_cov_value = adult_alt_cov_value
            monthly_income = monthly_earnings + mdcd_value + alt_cov_value

        # CASE 2B: All family on alternate coverage because kids 
        # don't keep Medicaid if parents not eligible, even though income
        # is below the threshold
        elif (monthly_earnings < (policy_dict["elig_fpl_max"] * monthly_fpl_threshold)) and not policy_dict["kids_keep"]:   
            alt_cov_value = (
                ((alt_cov_rates["marketplace_wr"] * general_dict["value_alt_coverage_mktpl"]) 
                + (alt_cov_rates["esi_wr"] * general_dict["value_alt_coverage_esi"]))
                * (adult_medicaid_value + kids_medicaid_value)
            )
            mdcd_value = 0
            monthly_income = monthly_earnings + mdcd_value + alt_cov_value

        # CASE 2C: All family on alternate coverage because income above threshold
        #   Use alternate coverate rates for ending eligibility here 
        else:
            alt_cov_value = (
                ((alt_cov_rates["marketplace_ee"] * general_dict["value_alt_coverage_mktpl"]) 
                + (alt_cov_rates["esi_ee"] * general_dict["value_alt_coverage_esi"]))
                * (adult_medicaid_value + kids_medicaid_value)
            )
            mdcd_value = 0
            monthly_income = monthly_earnings + mdcd_value + alt_cov_value


        
    # ------------------------------------------------------------------------
    # CASE 3: One of two adults eligible → One adult + kids get Medicaid, 
    # other adult gets alternative coverage
    # ------------------------------------------------------------------------
    elif one_of_two_adults_eligible(adults, mdcd_elig, spouse_mdcd_elig):
        
        # VALIDATION: If one adult eligible, must be below threshold
        if monthly_earnings >= (policy_dict["elig_fpl_max"] * monthly_fpl_threshold):
            raise ValueError(
                f"Inconsistent eligibility: One adult eligible but income "
                f"${monthly_earnings:.0f} >= threshold "
                f"${policy_dict['elig_fpl_max'] * monthly_fpl_threshold:.0f}"
            )

        one_adult_medicaid = mdcd_val_dict["Adults NE"] / MONTHS_PER_YEAR
            
        one_adult_alt_cov = (
                ((alt_cov_rates["marketplace_wr"] * general_dict["value_alt_coverage_mktpl"]) 
                + (alt_cov_rates["esi_wr"] * general_dict["value_alt_coverage_esi"]))
                * one_adult_medicaid
        )

        mdcd_value = kids_medicaid_value + one_adult_medicaid
        alt_cov_value = one_adult_alt_cov
        monthly_income = monthly_earnings + mdcd_value + alt_cov_value
    
    else:
        raise ValueError(
            f"Unhandled eligibility combination: adults={adults}, "
            f"primary_elig={mdcd_elig}, spouse_elig={spouse_mdcd_elig}"
        )
    
    return monthly_income, mdcd_value, alt_cov_value

def _calculate_adult_eligibility_loss_income(
    monthly_earnings,
    mdcd_elig,
    alt_cov_rates,
    adult_medicaid_value,
    kids_medicaid_value,
    general_dict,
):
    """
    Calculate income when adults lose eligibility but children can keep it.
    
    If primary adult meets income eligibility rules, kids get Medicaid, adults get 
    alternative coverage. If not, entire family gets alternate coverage

    """

    if mdcd_elig:
        adults_alt_cov_value = (
            ((alt_cov_rates["marketplace_ee"] * general_dict["value_alt_coverage_mktpl"]) 
            + (alt_cov_rates["esi_ee"] * general_dict["value_alt_coverage_esi"]))
            * adult_medicaid_value
        )
        alt_cov_value = adults_alt_cov_value
        mdcd_value = kids_medicaid_value
        monthly_income = monthly_earnings + mdcd_value + alt_cov_value 

    else:
        alt_cov_value = (
            ((alt_cov_rates["marketplace_ee"] * general_dict["value_alt_coverage_mktpl"]) 
            + (alt_cov_rates["esi_ee"] * general_dict["value_alt_coverage_esi"]))
            * (adult_medicaid_value + kids_medicaid_value)
        )
        mdcd_value = 0
        monthly_income = monthly_earnings + mdcd_value + alt_cov_value 

    return monthly_income, mdcd_value, alt_cov_value

def _calculate_child_eligibility_loss_income(
    monthly_earnings,
    mdcd_elig,
    alt_cov_rates,
    adult_medicaid_value,
    adults_offmdcd_value,
    kids_medicaid_value,
    general_dict,
):
    """
    Calculate income when children lose eligibility but adults keep it.
    
    This handles policies that end child eligibility while maintaining
    adult eligibility.
    """
    
    # Adults keep Medicaid, kids get alternative coverage
    if mdcd_elig:
        kids_and_othadults_alt_cov_value = (
            ((alt_cov_rates["marketplace_ee"] * general_dict["value_alt_coverage_mktpl"]) 
            + (alt_cov_rates["esi_ee"] * general_dict["value_alt_coverage_esi"]))
            * (kids_medicaid_value + adults_offmdcd_value)
        )
        alt_cov_value = kids_and_othadults_alt_cov_value
        mdcd_value = adult_medicaid_value
        monthly_income = monthly_earnings + mdcd_value + alt_cov_value
    
    # Adults also not eligible → Entire family on alternative coverage
    else:
        alt_cov_value = (
            ((alt_cov_rates["marketplace_ee"] * general_dict["value_alt_coverage_mktpl"]) 
            + (alt_cov_rates["esi_ee"] * general_dict["value_alt_coverage_esi"]))
            * (adult_medicaid_value + adults_offmdcd_value + kids_medicaid_value)
        )
        mdcd_value = 0
        monthly_income = monthly_earnings + mdcd_value + alt_cov_value 
    
    return monthly_income, mdcd_value, alt_cov_value

def _calculate_disabled_eligibility_loss_income(
    monthly_earnings,
    mdcd_elig,
    alt_cov_rates,
    disabled_medicaid_value,
    nondisabled_offmdcd_value,
    nondisabled_onmdcd_value,
    general_dict,
):
    """
    Calculate income when disabled individuals lose eligibility but everyone
    else in the household meets it

    """
    
    if mdcd_elig:
        alt_cov_value = (
            ((alt_cov_rates["marketplace_ee"] * general_dict["value_alt_coverage_mktpl"]) 
            + (alt_cov_rates["esi_ee"] * general_dict["value_alt_coverage_esi"]))
            * (nondisabled_offmdcd_value
               + general_dict["value_alt_coverage_disabled_factor"] * disabled_medicaid_value)
        )
        mdcd_value = nondisabled_onmdcd_value
        monthly_income = monthly_earnings + mdcd_value + alt_cov_value 
    
    else:
        alt_cov_value = (
            ((alt_cov_rates["marketplace_ee"] * general_dict["value_alt_coverage_mktpl"]) 
            + (alt_cov_rates["esi_ee"] * general_dict["value_alt_coverage_esi"]))
            * (nondisabled_onmdcd_value 
               + nondisabled_offmdcd_value
               + general_dict["value_alt_coverage_disabled_factor"] * disabled_medicaid_value)
        )
        mdcd_value = 0
        monthly_income = monthly_earnings + mdcd_value + alt_cov_value 
    
    return monthly_income, mdcd_value, alt_cov_value


# --- Main Income Calculation Function --- #

def income_calc(
    adults,
    adults_mdcd,
    kids,
    disabled_adults,
    disabled_kids,
    hhinc,
    hours, 
    spouse_hours,
    exempt,
    spouse_exempt,
    policy_dict,
    alt_cov_rates_dict,
    mdcd_val_dict,
    fpl_dict,
    subgrp,
    wr,
    cl,
    general_dict,
):   
    
    """
    Calculate household monthly income = earnings + health insurance value.

    Income varies based on Medicaid eligibility:
    - All eligible: earnings + Medicaid value
    - None eligible (above threshold): earnings + alt coverage value
    - None eligible (below threshold, kids keep): earnings + kids' Medicaid + adults' alt coverage
    - None eligible (below threshold, kids don't keep): earnings + alt coverage value
    
    Alternative coverage value = Medicaid value × alt_cov_factor × coverage_rate
    Coverage rate varies by income level
    
    Parameters
    ----------
    adults : int 
        Number of adults in household
    adults_mdcd : int 
        Number of adults on Medicaid in household
    kids : int
        Number of kids in household
    disabled_adults : int
        Number of disabled adults in household
    disabled_kids : int
        Number of disabled kids in household
    hhinc : float 
        Combined weekly income of all adults
    mdcd_elig : bool
        Whether primary adult is Medicaid eligible
    smdcd_elig : bool
        Whether spouse is Medicaid eligible
    policy_dict : dict
        Policy rules (eligibility threshold, work requirements, kids_keep)
    alt_cov_rates_dict : dict
        Alternative coverage rates by FPL bracket
    mdcd_val_dict : dict
        Dollar value of Medicaid by enrollment type
    fpl_dict : dict
        Federal poverty levels
    subgrp : str
        'adults' or 'children' - affects calculation logic
    wr : int
        1 if analyzing a work requirement policy, 0 otherwise (affects eligibility logic)
    cl : int
        1 if using current law income threshold and hours rules, 0 otherwise
    
    Returns
    -------
    mthly_income : float
        Monthly income including earnings and insurance value

    """  

    # ------------------------------------------------------------------------
    # Calculate household baseline values
    # ------------------------------------------------------------------------
    
    family_size = adults + kids
    monthly_earnings = hhinc * WEEKS_PER_MONTH

    # Calculate householder and spouse Medicaid eligibility 
    # Called separately for the primary adult and spouse so each can have
    # independent eligibility in two-adult households.
    mdcd_elig = mdcd_calc(adults, 
                        kids, 
                        hours, 
                        hhinc,
                        policy_dict, 
                        fpl_dict,
                        exempt)
    spouse_mdcd_elig = mdcd_calc(adults, 
                        kids, 
                        spouse_hours, 
                        hhinc,
                        policy_dict, 
                        fpl_dict,
                        spouse_exempt)
    
    # Calculate Medicaid value for family
    if subgrp != "disabled":
        adult_medicaid_value, adults_offmdcd_value, kids_medicaid_value = calculate_family_medicaid_value(
            adults, adults_mdcd, kids, mdcd_val_dict
        )

    # Calculate Medicaid value for family with disabled person
    if subgrp == "disabled":
        adult_medicaid_value, adults_offmdcd_value, kids_medicaid_value, disabled_medicaid_value, nondisabled_onmdcd_value, nondisabled_offmdcd_value = calculate_disabled_family_medicaid_value(
            adults, adults_mdcd, kids, disabled_adults, disabled_kids, mdcd_val_dict
        )
    
    # Calculate poverty income threshold
    monthly_fpl_threshold = calculate_annual_fpl(family_size, fpl_dict) / MONTHS_PER_YEAR

    # Get alternative coverage rate based on earnings level
    alt_cov_rates = get_alt_coverage_rate(
                monthly_earnings, monthly_fpl_threshold, alt_cov_rates_dict
            )

    # ------------------------------------------------------------------------
    # Route to appropriate calculation based on policy
    # ------------------------------------------------------------------------
    
    # For current law
    if cl == 1:
        monthly_income, mdcd_val, alt_cov_val = _calculate_current_law_income(
            monthly_earnings,
            mdcd_elig,
            alt_cov_rates,
            adult_medicaid_value, 
            adults_offmdcd_value,
            kids_medicaid_value,
            general_dict,
        )

    # For work requirement changes
    elif (subgrp == "adults") and (wr == 1):
        if policy_dict["mthly_hrs_req"] != 0:
            monthly_income, mdcd_val, alt_cov_val = _calculate_work_requirement_policy_income(
                adults,
                monthly_earnings,
                mdcd_elig,
                spouse_mdcd_elig,
                policy_dict,
                alt_cov_rates,
                mdcd_val_dict,
                adult_medicaid_value, 
                kids_medicaid_value,
                monthly_fpl_threshold,
                general_dict,
            )
        
        else:
            monthly_income, mdcd_val, alt_cov_val = _calculate_adult_eligibility_loss_income(
                monthly_earnings,
                mdcd_elig,
                alt_cov_rates,
                adult_medicaid_value, 
                kids_medicaid_value,
                general_dict,
        )

    # For adult eligibility loss while children keep coverage
    elif (subgrp == "adults") and (wr == 0):
        monthly_income, mdcd_val, alt_cov_val = _calculate_adult_eligibility_loss_income(
            monthly_earnings,
            mdcd_elig,
            alt_cov_rates,
            adult_medicaid_value, 
            kids_medicaid_value,
            general_dict,
        )
    
    # For child eligibility loss while adults keep coverage
    elif (subgrp == "children") and (wr == 0):
        monthly_income, mdcd_val, alt_cov_val = _calculate_child_eligibility_loss_income(
            monthly_earnings,
            mdcd_elig,
            alt_cov_rates,
            adult_medicaid_value, 
            adults_offmdcd_value,
            kids_medicaid_value,
            general_dict,
        )

    # For disabled eligibility loss while everyone else keep coverage
    elif (subgrp == "disabled") and (wr == 0):
        monthly_income, mdcd_val, alt_cov_val = _calculate_disabled_eligibility_loss_income(
            monthly_earnings,
            mdcd_elig,
            alt_cov_rates,
            disabled_medicaid_value, 
            nondisabled_offmdcd_value,
            nondisabled_onmdcd_value,
            general_dict,
        )    
    
    else:
        raise ValueError(f"Invalid subgroup: {subgrp}")
    
    return monthly_income, mdcd_elig, spouse_mdcd_elig, mdcd_val, alt_cov_val