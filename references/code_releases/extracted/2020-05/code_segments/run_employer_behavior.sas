/*
** Program    run_employer_behavior.sas
**
** Purpose    Run one of three employer behavior routines:
**              preparation,
**              calibration, or
**              simulation.
**
** Inputs     See calc_employer_wtp_taxbenefit.sas and sim_employer_offers.sas
**
** Outputs    See calc_employer_wtp_taxbenefit.sas and sim_employer_offers.sas
**
** Notes      The following list shows the numerical shorthand for the employer-sponsored
**            insurance plan type options that firms have to choose from:
**              1   : HDHP
**              2   : HMO
**              3   : PPO
**              12  : HDHP/HMO
**              13  : HDHP/PPO
**              23  : HMO/PPO
**              123 : HDHP/HMO/PPO
*/

%let NUM_PLAN_TYPE_OPTIONS = 7;

/*
** %run_employer_behavior() PARAMETERS:
** routine  Specify routine to run:
**            preparation: Assign firms' employer-sponsored insurance offer status and
**                         plan types to synthetic firms in the preparation routine;
**            calibration: Estimate intercepts of firms' objective function in the
**                         calibration routine;
**            simulation:  Simulate firms' offer decisions in the simulation routine.
**
** shock    Specify whether to implement exogenous shocks used to set parameters of firms'
**          objective function.
**            taxprice: Implement exogenous shock to the tax price.
**                      When shock is specified as taxprice, the post-tax premiums that
**                      employees face reflect the shock in the taxprice.
**            none: No shocks
*/
%macro run_employer_behavior(routine = simulation,
                             shock = none);

  %if ^(&routine. = preparation
     or &routine. = calibration
     or &routine. = simulation) %then %abort;

  %if ^(&shock. = none
     or &shock. = taxprice) %then %abort;

  /*
  ** If the program is used for the preparation routine:
  **
  **   -- Create a dataset with the OBSERVED COMPONENT of the firms' objective functions.
  **      Firm offer decisions are imputed in the preparation routine because it allows
  **      us to make use of information about offers in the CPS.
  **      The type of plan a firm offers is also imputed during the preparation routine.
  **      Because HIU behavior and employer behavior are endogenous, employer decisions
  **      must be initialized so that the alternative-specific constants in the HIU model
  **      can be estimated.
  **      In this routine, willingness to pay (WTP) for employer-sponsored insurance does
  **      NOT depend on estimated HIUs' alternative-specific constants.
  **   -- Calculate target offer rates from MEPS-IC data.
  **   -- Estimate intercepts that align predicted offer rates with target offer rates.
  **   -- Randomly impute an alternative to all firms that offer ESI.
  */
  %if &routine. = preparation %then
    %do;

      /*
      ** Obtain variables that are needed to calclate WTP and tax benefit of offering ESI
      ** plans from output datasets of the preparation routine
      */
      %set_up_hiu_level(run_diagnostics = yes);
      %calc_u_hiu2p;

      /*
      ** Calculate firms' WTP for their employers and firms' tax benefit
      */
      %calc_employer_wtp_taxbenefit(calibration = yes,
                                    firm_plan_assignment = yes,
                                    simulation = no);

      /*
      ** Put together the firm-level data about the average WTP and tax benefit necessary
      ** to calibrate employer behavior model
      */
      %process_employer_values;

      /*
      ** Based on initial estimates of WTP, estimate the intercepts that align the
      ** predicted share of firms offering each type of plan with the MEPS-IC share of
      ** firms
      */
      %calc_employer_target_rates;
      %est_employer_intercepts_SASOR;

      /*
      ** For firms that were imputed to offer in the data preparation routine, assign the
      ** types of plans that they offer
      */
      %assign_employer_plans;

    %end;

  /*
  ** If the program is used for the calibration routine:
  **
  **   -- Create a dataset with the OBSERVED COMPONENT of the firms objective functions.
  **      In this routine, WTP depends on HIU's estimated alternative-specific constants
  **   -- Calculate target offer rates from MEPS-IC data.
  **   -- Estimate intercepts that align predicted offer rates with target offer rates.
  **   -- Randomly impute firm-specific disturbances that are consistent with the
  **      alternative from the from the data preparation routine.
  */
  %if &routine. = calibration %then
    %do;

      /*
      ** Calculate employee-level variables on WTP and tax benefit
      */
      %calc_employer_wtp_taxbenefit(calibration = yes,
                                    firm_plan_assignment = no,
                                    simulation = no);

      /*
      ** Put together the employer data on average WTP and tax benefit necessary to
      ** simulate employer behavior model
      */
      %process_employer_values;

      %if &shock. = none %then
        %do;

          /*
          ** Based on estimates of employees' WTP, estimate the intercepts that
          ** align the predicted share of firms offering each type of plan with the
          ** MEPS-IC share of firms
          */
          %calc_employer_target_rates;
          %est_employer_intercepts_SASOR;

          /*
          ** Generate firm-specific disturbances from a nested logit model such that they
          ** are consistent with the type(s) of plans employers are imputed to offer
          ** during calibration
          */
          %gen_employer_disturbances;

        %end;

    %end;

  /*
  ** If the program is used for the simulation routine:
  **
  **   -- Create a dataset with the OBSERVED COMPONENT of the firms' objective functions.
  **   -- Calculate the value of firms' objective function
  **   -- Find the alternative that maximizes each firm's objective function.
  */
  %else %if &routine. = simulation %then
    %do;

      /*
      ** Calculate firms' average  WTP for ESI and tax benefit
      */
      %calc_employer_wtp_taxbenefit(calibration = no,
                                    firm_plan_assignment = no,
                                    simulation = yes);

      /*
      ** Calculate the values of the firms' objective function for each alternative and
      ** determine what choices firms make
      */
      %sim_employer_offers;

    %end;

%mend run_employer_behavior;
