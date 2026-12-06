from tools.constants import WEEKS_IN_YEAR, MONTHS_PER_YEAR

def mdcd_calc(adults, kids, wkly_hrs, hhinc, policy_dict, fpl_dict, exempt):
    
    """This function calculates whether someone is eligible for Medicaid based on: 

        - Family size and FPL-based income threshold (elig_fpl_max)
        - Monthly hours worked relative to any work requirement (mthly_hrs_req)
        - Exemption status

    Parameters
    ----------
    adults : int 
        Number of adults in the household            
    kids : int
        Number of kids in the household            
    wkly_hrs : float
        Weekly hours worked
    hhinc : float
        Combined weekly household income of all adults            
    policy_dict : dict
        Set the policy rules to calculate eligibility under        
    fpl_dict : dict
        Federal poverty levels by family size
      
    Returns
    -------
    mdcd_elig : bool
        Whether that household is eligible for Medicaid
    
    """
     
    famsize = adults + kids
    threshold = (fpl_dict["first_person"] + (famsize-1)*fpl_dict["additional_person"])
    
    # Not eligible if above the income threshold 
    if (hhinc * WEEKS_IN_YEAR) >= (policy_dict["elig_fpl_max"] * threshold):
        mdcd_elig = False
        
    else:
        
        # Eligible if below the income threshold and working enough hours
        if (wkly_hrs * WEEKS_IN_YEAR / MONTHS_PER_YEAR) >= policy_dict["mthly_hrs_req"]:
            mdcd_elig = True

        # Eligible if below the income threshold, not working enough hours but exempt    
        elif (((wkly_hrs * WEEKS_IN_YEAR / MONTHS_PER_YEAR) < policy_dict["mthly_hrs_req"]) and exempt == 1):
            mdcd_elig = True    

        # Not eligible if below the income threshold but not working enough hours and not exempt     
        else:
            mdcd_elig = False   
        
    return mdcd_elig