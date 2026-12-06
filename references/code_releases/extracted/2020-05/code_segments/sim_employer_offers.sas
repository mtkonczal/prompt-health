/*
** Program Name  sim_employer_offers.sas
**
** Purpose       To find each firm's alternative that maximizes its objective function,
**               i.e. the alternative that it chooses in the simulation routine.
**
** Inputs        Data file "employer_behavior_final" from the calibration routine
**               Data file "firm_surplus_base" from calc_employer_wtp_taxbenefit.sas
**               Data file "hisim_cps&cps_base_year." from the preparation routine.
**
** Outputs       Data file "firm_offers_&dsetname" containing each firm's simulated offer
**               as well as its objective function and its components.
**
** Summary       (1) Assemble necessary variables.
**               (2) Calculate the value of objective function.
**               (3) Assign each firm the offer alternative that maximizes its objective
**                   function.
*/


%macro sim_employer_offers;

  /*
  ****************************************************************************************
  ** (1) Assemble necessary variables
  ****************************************************************************************
  */

  /*
  ** Estimated intercept variables and generated employer disturbance variables
  ** are from the output data made in the calibration routine run_employer_behavior.sas
  */
  data employer_behavior_final;
    set output.employer_behavior_final;
    length pid 5.;
    keep pid
         intercept:
         employer_disturbance:;
  run;

  /*
  ** Merge the datasets containing firm-level average willingness to pay (WTP), average
  ** tax benefit and employer mandate penalty, estimated intercepts, generated employer
  ** disturbance, and firm age variables.
  */
  data tempx.firm_offers_&dsetname.;
    merge tempx.firm_surplus_&dsetname. (keep = pid
                                                lf_firmsize
                                                wtp_:
                                                taxbenefit_:
                                                er_mandate:
                                         rename = (wtp_hdhp = wtp_1
                                                   wtp_hmo = wtp_2
                                                   wtp_ppo = wtp_3
                                                   wtp_hmohdhp = wtp_12
                                                   wtp_ppohdhp = wtp_13
                                                   wtp_ppohmo  = wtp_23
                                                   wtp_all3 = wtp_123
                                                   taxbenefit_hdhp = taxbenefit_1
                                                   taxbenefit_hmo = taxbenefit_2
                                                   taxbenefit_ppo = taxbenefit_3
                                                   taxbenefit_hmohdhp = taxbenefit_12
                                                   taxbenefit_ppohdhp = taxbenefit_13
                                                   taxbenefit_ppohmo = taxbenefit_23
                                                   taxbenefit_all3 = taxbenefit_123
                                                   )
                                         in = in_firm_surplus
                                        )

          employer_behavior_final
          source.hisim_cps&CPS_base_year. (keep = pid
                                                  lf_firmage
                                          )

      /*
      ** For years after the base year, merge the previous year's simulated firm offer in
      ** order to assign switching costs
      */

      %if &index_year. > &base_year. %then
        %do;
          tempx.firm_offers_&scenario_name.&index_year_minus1. (keep = pid
                                                                       offer_sim
                                                                rename = (offer_sim = offer_sim_lastyear)
                                                                )
        %end;
      ;

    by pid;
    if in_firm_surplus;

    /*
    ** Create array variables with each element reflecting the &NUM_PLAN_TYPE_OPTIONS.
    ** offer alternatives
    */
    %macro create_plan_arrays(var);
      array &var. (&NUM_PLAN_TYPE_OPTIONS.) &var._1
                                            &var._2
                                            &var._3
                                            &var._12
                                            &var._13
                                            &var._23
                                            &var._123;
    %mend create_plan_array;

    %create_plan_arrays(wtp);
    %create_plan_arrays(taxbenefit);
    %create_plan_arrays(intercept_plan);
    %create_plan_arrays(switch_cost);
    %create_plan_arrays(employer_disturbance);
    %create_plan_arrays(obj_function_value);

    /*
    **************************************************************************************
    ** (2) Calculate the value of objective function
    **************************************************************************************
    */

    /*
    ** Set switching costs for firms older than 1 year.
    */
    %if (&er_switch_costs. = yes and &index_year. > &base_year.) %then
      %do;
        do i_plan_type = 1 to &NUM_PLAN_TYPE_OPTIONS.;

          if lf_firmage > 1 then
            do;

              /*
              ** If a firm did not offer employment-based insurance in the previous year,
              ** then a switching cost gets subtracted from the value of the objective
              ** function for allinsurance options.
              ** Note: &switch_cost_offer_nonofferers. is positive in value.
              */
              if offer_sim_lastyear = 0 then
                do;
                  switch_cost(i_plan_type) = -&switch_cost_offer_nonofferers.;
                end;

              /* 
              ** Otherwise, if a firm offered employment-based insurance in the previous year,
              ** the value of not offering is diminished by a switching cost.
              ** Because the value of not offering employment-based insurance
              ** needs to normalized to zero, this switching cost (&switch_cost_offer_offerers)
              ** is represented as an increase in the value of the objective function
              ** for all insurance options.
              ** Note: &switch_cost_offer_offerers is positive in value.
              */
              else if offer_sim_lastyear = 1 then
                do;
                  switch_cost(i_plan_type) = &switch_cost_offer_offerers.;

                  /*
                  ** For the plan alternative selected last year, the value of the objective function
                  ** increases by this switching cost (&switch_cost_plantype), effectively reducing the
                  ** values of the objective function for other plan alternatives by that switching cost.
                  ** Note: &switch_cost_plantype is positive in value.
                  */
                  if offer_sim_lastyear = i_plan_type then
                    do;
                      switch_cost(i_plan_type) = switch_cost(i_plan_type)
                                               + &switch_cost_plantype.;
                    end;

                end; /* END of else if offer_sim_laster = 1 condition */

            end;  /* END of if lf_firmage > 1 condition */

          else switch_cost(i_plan_type) = 0;

        end;  /* END of do i_plan_type = 1 to &NUM_PLAN_TYPE_OPTIONS. loop */

      %end;   /* END of %if (&er_switch_costs. = yes and &index_year. > &base_year.) condition */

    %else
      %do;

        do i_plan_type = 1 to &NUM_PLAN_TYPE_OPTIONS.;
          switch_cost(i_plan_type) = 0;
        end;

      %end;

    /*
    ** Calculate the value of objective function
    */
    if lf_firmsize < 100 then beta_er = &beta_er_small.;
    else if lf_firmsize < 1000 then beta_er = &beta_er_medium.;
    else beta_er = &beta_er_large.;

    do i_plan_type = 1 to &NUM_PLAN_TYPE_OPTIONS.;
      obj_function_value(i_plan_type) = beta_er * &beta_er_wtp. * wtp(i_plan_type)
                                      + beta_er * taxbenefit(i_plan_type)
                                      + intercept_offer
                                      + intercept_offer_size
                                      + intercept_offer_industry
                                      + intercept_plan(i_plan_type)
                                      + employer_disturbance(i_plan_type)
                                      + switch_cost(i_plan_type)
      ;
    end;


    /*
    **************************************************************************************
    ** (3) Assign each firm a single alternative in its choice set that maximizes its
    **     objective function.
    **************************************************************************************
    */

    /*
    ** If the objective function value is negative for all plan types, then the value
    ** from not offering (0) is higher than the value from offering any type of plan.
    */
    if max(of obj_function_value[*]) < 0 then offer_sim = 0;
    else offer_sim = whichn(max(of obj_function_value[*]), of obj_function_value[*]);

    /*
    ** Create a simulated offer variable for each type of plan (HDHP, HMO amd PPO), using
    ** the alternatives chosen by firms.
    ** Note that firms can choose from &NUM_PLAN_TYPE_OPTIONS. different offer
    ** alternatives, which may be combinations of different plan types.
    ** (Refer to run_employer_behavior.sas about the shorthand for the plan type combination.)
    */
    h_esi_firmoffers = 0;
    offer_hdhp_sim = 0;
    offer_hmo_sim = 0;
    offer_ppo_sim = 0;

    if offer_sim ~= 0 then
      do;
        h_esi_firmoffers = 1;
        if offer_sim in(1, 4, 5, 7) then offer_hdhp_sim = 1;
        if offer_sim in(2, 4, 6, 7) then offer_hmo_sim = 1;
        if offer_sim in(3, 5, 6, 7) then offer_ppo_sim = 1;
      end;

    /*
    ** Label and format variables to be kept in the output data "firm_offers_&dsetname"
    ** and drop unnecessary variables.
    */
    label
      offer_sim = "Offer alternative chosen in current year: 0 means no offer. 1-7 means an offer of a plan or a plan combination"
      h_esi_firmoffers = "Whether any employment-based insurance is offered in current year"
      offer_hdhp_sim = "Whether HDHP Plan is offered in current year"
      offer_hmo_sim = "Whether HMO Plan is offered in current year"
      offer_ppo_sim = "Whether PPO Plan is offered in current year"
      wtp_1 = "Firm-level average willingness-to-pay: HDHP"
      wtp_2 = "Firm-level average willingness-to-pay: HMO"
      wtp_3 = "Firm-level average willingness-to-pay: PPO"
      wtp_12 = "Firm-level average willingness-to-pay: HDHP/HMO"
      wtp_13 = "Firm-level average willingness-to-pay: HDHP/PPO"
      wtp_23 = "Firm-level average willingness-to-pay: HMO/PPO"
      wtp_123 = "Firm-level average willingness-to-pay: HDHP/HMO/PPO"
      taxbenefit_1 = "Firm-level Tax Benefit: HDHP"
      taxbenefit_2 = "Firm-level Tax Benefit: HMO"
      taxbenefit_3 = "Firm-level Tax Benefit: PPO"
      taxbenefit_12 = "Firm-level Tax Benefit: HDHP/HMO"
      taxbenefit_13 = "Firm-level Tax Benefit: HDHP/PPO"
      taxbenefit_23 = "Firm-level Tax Benefit: HMO/PPO"
      taxbenefit_123 = "Firm-level Tax Benefit: HDHP/HMO/PPO"
      obj_function_value_1 = "Obj. function value incl. disturbance: HDHP"
      obj_function_value_2 = "Obj. function value incl. disturbance: HMO"
      obj_function_value_3 = "Obj. function value incl. disturbance: PPO"
      obj_function_value_12 = "Obj. function value incl. disturbance: HDHP/HMO"
      obj_function_value_13 = "Obj. function value incl. disturbance: HDHP/PPO"
      obj_function_value_23 = "Obj. function value incl. disturbance: HMO/PPO"
      obj_function_value_123 = "Obj. function value incl. disturbance: HDHP/HMO/PPO"
      switch_cost_1 = "Switching cost: HDHP"
      switch_cost_2 = "Switching cost: HMO"
      switch_cost_3 = "Switching cost: PPO"
      switch_cost_12 = "Switching cost: HDHP/HMO"
      switch_cost_13 = "Switching cost: HDHP/PPO"
      switch_cost_23 = "Switching cost: HMO/PPO"
      switch_cost_123 = "Switching cost: HDHP/HMO/PPO"

      %if &index_year. > &base_year. %then
        %do;
          offer_sim_lastyear = "Offer alternative chosen in previous year: 0 means no offer. 1-7 means an offer of a plan or a plan combination"
        %end;

      er_mandate_no = "Statutory employer mandate penalty: No offer"
      er_mandate_hdhp = "Statutory employer mandate penalty: HDHP"
      er_mandate_hmo = "Statutory employer mandate penalty: HMO"
      er_mandate_ppo = "Statutory employer mandate penalty: PPO"
      er_mandate_hmohdhp = "Statutory employer mandate penalty: HDHP/HMO"
      er_mandate_ppohdhp = "Statutory employer mandate penalty: HDHP/PPO"
      er_mandate_ppohmo = "Statutory employer mandate penalty: HMO/PPO"
      er_mandate_all3 = "Statutory employer mandate penalty: HDHP/HMO/PPO"
    ;

    format
      wtp: taxbenefit: dollar9.0
      obj_function_value: switch_cost: 9.2
    ;

    drop i_plan_type;

  run;

%mend sim_employer_offers;
