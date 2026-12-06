/*
** Program   calc_employer_wtp_taxbenefit.sas
**
** Purpose   Calculate firm-level average willingness to pay (WTP) and tax benefit of
**           offering employer-sponsored insurance (ESI).
**
** Inputs    "decision_maker_calib": an HIU-level dataset with variables used by Health
**           Insurance Units (HIUs) to make decisions on the health insurance coverage.
**           "synth_firms_x": a firm-level dataset with variables used by firms to make
**           decisions on offering ESI plans;
**           "ind_file_for_synth_firm_setup": an individual-level dataset with variables
**           that are used to set up synthetic firms.
**
** Outputs   In the preparation routine, data file "firm_surplus_base"
**           In the calibration routine, data files "firm_surplus_base" and "firm_surplus_&shock."
**           In the simulation routine, data file "firm_surplus_&dsetname."
**
** Notes     This program is called in each of the preparation, calibration and simulation
**           routines.
*/

/*
** %calc_employer_wtp_taxbenefit() PARAMETERS:
** calibration           Calculate firms' WTP and tax benefit of offering ESI in the data
**                       preparation and calibration routines of %run_employer_behavior();
** firm_plan_assignment  Assign insurance plans to synthetic firms in the data preparation
**                       routine;
** simulation            Calculate firms' WTP and tax benefit of offering ESI in the
**                       simulation routine of %run_employer_behavior().
*/

%macro calc_employer_wtp_taxbenefit(calibration = no,
                                    firm_plan_assignment = no,
                                    simulation = yes);

  /*
  ****************************************************************************************
  ** (1) Prepare the coworkers' HIU-level dataset for parallel processing by merging the
  **     HIU-level dataset containing HIU information of coworkers onto the firm-level
  **     dataset.
  ****************************************************************************************
  */
  %prep_data_parallel_process;

  /*
  ** Sort synthetic firm and decision_makers (HIU-level) before merging
  */
  proc sort data = tempx.synth_firms_x
            out = longfile.syn_firm_sorted (where  = (coworker_pid ^= .)
                                            rename = (prem_convelig_inc = can_exclude_inc
                                                      prem_convelig_fic = can_exclude_fic)
                                           );
  by h_seq
     hiu_id;
  run;

  %include "list_vars_decision_maker.sas";
  proc sort data = tempx.decision_maker_calib
            out = longfile.decision_maker_sorted (keep = &list_vars_decision_maker.);
  by h_seq
     hiu_id;
  run;

  /*
  ** Merge coworkers' HIU information onto the firm dataset and split the merged dataset
  ** for parallel processing.
  ** The dataset longfile.firm_data_&i. is the input dataset to sim_er_PP.sas.
  */
  %macro split_firm;
    data %do i_process = 1 %to &num_parallel_processes.;
           longfile.firm_data_&i_process.
          %end;
          ;
      merge longfile.syn_firm_sorted (in = in_syn_firm_sorted)
            longfile.decision_maker_sorted
            ;
      by h_seq
         hiu_id;

      if in_syn_firm_sorted;

      retain process;

      if mod(_N_, 10) = 1 then process = ceil(&num_parallel_processes. * rand("Uniform"));

      if process = 1 then output longfile.firm_data_1;
      %do i_process = 2 %to &num_parallel_processes.;
        else if process = &i_process. then output longfile.firm_data_&i_process.;
      %end;

    run;
  %mend split_firm;

  %if &num_parallel_processes. ^= 0 %then
    %do;
      %split_firm;
    %end;

  /*
  ** (2) Calculate the variables firms use to make offer decisions
  */

  /*
  ** (2-1) Execute the program sim_er_PP.sas in parallel processing and create a dataset of
  **       all firms with each firm associated with its employees, syn_firm_CALa_&dsetname,
  **       containing variables employees use to make decisions about their health insurance
  **       coverages such as their HIU characteristics, eligible coverage types, plan
  **       characteristics, their demand for specific coverage types, etc.
  */

  /*
  ** Launch the parallel processing for employer decisions
  */
  %macro launch_er_pp(i, scenario_num);

    /*
    ** Use premium factors if they exist, otherwise set them to 1. Premium
    ** factors refer to non-group (NG) premium multiplication factors used
    ** to adjust premiums in the following year in the simulation routine.
    */
    %if &simulation. = yes and %symexist(prem_factor_b_on_model) = 1 %then
      %do;
        %let prem_factor_b_s_g_on = '&prem_factor_b_on_model._&prem_factor_s_on_model._&prem_factor_g_on_model.';
        %let prem_factor_b_s_g_off = '&prem_factor_b_off_model._&prem_factor_s_off_model._&prem_factor_g_off_model.';
      %end;

    %else
      %do;
        %let prem_factor_b_s_g_on = '1_1_1';
        %let prem_factor_b_s_g_off = '1_1_1';
      %end;

    /*
    ** Create a macro variable, which_shell to be used in parallel processing
    */
    %if &simulation. = yes %then
      %do;
        %let which_shell = shell_simulation;
      %end;

    %else %if &calibration. = yes %then
      %do;
        %let which_shell = shell_calibration;
        %let zz = 1;
      %end;

    /*
    ** Execute sim_er_PP.sas in parallel processing.
    ** For description of what sim_er_PP.sas does, see the document:
    ** docs\Overview_of_HISIM2_code.pdf
    */
    systask command "sas %str(%')&SandBox_Root.\modules\submodules\COMMON_firm_decisions\sim_er_PP.sas%str(%')
                    -log %str(%')&f_drive.\LOGS\ER_pp&i._scen&scenario_num..log%str(%')

                    -config '&sas_config_file.'

                    -sysparm &i

                    -set modsec Behavior
                    -set input &input_sheet_name.
                    -set scenario_num &scenario_num

                    -set suppressX &suppress_macro_vars_in_log.

                    -set FPAx &firm_plan_assignment.

                    -set sim &simulation.
                    -set cal &calibration.

                    -set noshift no

                    -set dimhiu &dim.
                    -set dimhc &dim_HC.

                    -set etthresh_s &et_thresh_s.
                    -set etthresh_f &et_thresh_f.

                    -set prem_factor_b_s_g_on &prem_factor_b_s_g_on.
                    -set prem_factor_b_s_g_off &prem_factor_b_s_g_off.

                    -set shock &shock.

                    -set els_run_els_er_behave '&elasticity_run..&elasticity_erbehavior.'

                    -set firm_extra_stats &firm_extra_stats.

                    -set location_base_data &location_dataprep_data.

                    -set first_year &first_year.
                    -set last_year &last_year.
                    -set base_year &base_year.
                    -set cps_base_year &cps_base_year.

                    -set shell_type_X &which_shell.

                    -set zz 1
                    "
                    taskname = sas&i.;

  %mend launch_er_pp;

  %do i = 1 %to &num_parallel_processes.;
    %launch_er_pp(&i., &scenario_num_concurrent_run.);
  %end;

  /*
  ** Create a macro variable that lists all the SAS tasks and instruct SAS to wait
  ** until all have finished
  */
  data _null_;
    %do i_process = 1 %to &num_parallel_processes.;
      sas&i_process. = "sas&i_process.";
    %end;

    call symput("sas_task_list",
                catx(" ",
                     %do i_process = 1 %to &num_parallel_processes.;
                       sas&i_process %if &i_process < &num_parallel_processes. %then %str(,);
                     %end;
                     )
               );
  run;

  waitfor _all_ &sas_task_list.;

  /*
  ** (2-2) Create the dataset, firm_surplus_&dsetname., with calculated
  **       variables that firms use to make decisions on offering ESI plans.
  */

  /*
  ** Create the dataset output.firm_surplus_base from the output datasets from
  ** the parallel processing and create other datasets related to firm behavior.
  ** -- Calculate firm-level average variables;
  ** -- Merge geographical information (state) to firm-level average variables
  **    and calculate (i) firms' average WTP of their employees and (ii) firms'
  **    tax benefit of offering ESI plans
  ** The data file "longfile.syn_firm_calib_a_&dsetname._&i_process." is output
  ** by sim_er_PP.sas.
  */
  data tempx.syn_firm_calib_a_&dsetname.;
    set
      %do i_process = 1 %to &num_parallel_processes.;
        longfile.syn_firm_calib_a_&dsetname._&i_process.
      %end;
      ;

   /*
   ** Create wage weights used to calculate the weighted average of WTP.
   */
   weight_wtp = ((1/3) + (1/3) * wage_pctile) * num_coworkers;

  run;

  /*
  ** Keep individual-level variables related to WTP and marginal utility
  ** for the calibration routine.
  */
  %keep_ind_vars_about_wtp;

  /*
  ** Calculate firms' average WTP of their employees, weighted by weight_wtp
  */
  %let plan_type_options = hdhp
                           hmo
                           ppo
                           hmohdhp
                           ppohdhp
                           ppohmo
                           all3;

    proc means data = tempx.syn_firm_calib_a_&dsetname. noprint nway;
    class pid;
    id lf_firmsize
       h_esi_firmoffers
       offerppo
       offerhmo
       offerhdhp
       prem_esi_hdhp_f
       prem_esi_hmo_f
       prem_esi_ppo_f
       prem_ee_esi_hdhp_f
       prem_ee_esi_hmo_f
       prem_ee_esi_ppo_f
       prem_er_esi_hdhp_f
       prem_er_esi_hmo_f
       prem_er_esi_ppo_f
       prem_esi_hdhp_s
       prem_esi_hmo_s
       prem_esi_ppo_s
       prem_ee_esi_hdhp_s
       prem_ee_esi_hmo_s
       prem_ee_esi_ppo_s
       prem_er_esi_hdhp_s
       prem_er_esi_hmo_s
       prem_er_esi_ppo_s
    ;
    weight weight_wtp;
    output out = work.firm_averages_wtp(drop = _freq_ _type_)
           %let i = 1;
           %do %while (%scan(&plan_type_options., &i.) ^= );
             %let plan_type = %scan(&plan_type_options., &i.);
             mean(wtp_hiu_&plan_type.) = wtp_&plan_type.
             %let i = %eval(&i + 1);
           %end;
           ;
    run;

    /*
    ** Calculate firm averages for other variables, weighted by num_coworkers
    */
    proc means data = tempx.syn_firm_calib_a_&dsetname. noprint nway;
    class pid;
    weight num_coworkers;
    output out = work.firm_averages_other(drop = _type_ _freq_)
           /*
           ** Routine variables
           */
           sum(num_fulltime) = lf_fulltime
           sum(wage_pctile) = wage_pctile
           mean(ee_taxprice) = ee_taxprice
           %let i = 1;
           %do %while (%scan(&plan_type_options., &i.) ^= );
             %let plan_type = %scan(&plan_type_options., &i.);
             mean(exp_taxsav_&plan_type.) = exp_taxsav_&plan_type.
             mean(penalty_unafford_&plan_type.) = penalty_unafford_&plan_type.
             %let i = %eval(&i + 1);
           %end;

           /*
           ** Additional variables for diagnostics
           */
           %if &firm_extra_stats.=yes %then
             %do;
               %let i = 1;
               %do %while (%scan(&plan_type_options., &i.) ^= );
                 %let alt = %scan(&plan_type_options., &i.);
                 mean(p_f_hdhp_&plan_type.) = p_f_hdhp_&plan_type.
                 mean(p_f_hmo_&plan_type.) = p_f_hmo_&plan_type.
                 mean(p_f_ppo_&plan_type.) = p_f_ppo_&plan_type.
                 mean(p_s_hdhp_&plan_type.) = p_s_hdhp_&plan_type.
                 mean(p_s_hmo_&plan_type.) = p_s_hmo_&plan_type.
                 mean(p_s_ppo_&plan_type.) = p_s_ppo_&plan_type.
                 mean(wtp_&plan_type._hiu1) = wtp_&plan_type._hiu1
                 mean(wtp_&plan_type._hiu2) = wtp_&plan_type._hiu2
                 mean(wtp_&plan_type._hiu3) = wtp_&plan_type._hiu3
                 %let i = %eval(&i + 1);
               %end;
               mean(afford_offer_hdhp) = afford_offer_hdhp
               mean(afford_offer_hmo) = afford_offer_hmo
               mean(afford_offer_ppo) = afford_offer_ppo
               mean(afford_offer_infam) = afford_offer_infam
               mean(neg_wtp) = neg_wtp
               mean(neg_wtp_fpl) = neg_wtp_fpl
               mean(neg_wtp_ercont_hdhps) = neg_wtp_ercont_hdhps
               mean(neg_wtp_ercont_hmos) = neg_wtp_ercont_hmos
               mean(neg_wtp_ercont_ppos) = neg_wtp_ercont_ppos
             %end;
           ;
    run;

    /*
    ** Count the number of workers with which to calculate firms' employer mandate
    ** penalties per employee
    */
    proc means data = tempx.syn_firm_calib_a_&dsetname. noprint nway;
    class pid;
    output out = work.n_workers (drop = _type_ _freq_)
                 sum(num_coworkers) = n_workers;
    run;

    /*
    ** Create sorted file with firm's state (gestfips)
    */
    proc sort data = tempx.ind_file_for_synth_firm_setup
               out = firm_state (keep = pid gestfips);
    by pid;
    run;

    data
      %if &calibration. = yes %then
        %do;
          %if &shock. = none %then
            %do;
              tempx.firm_surplus_base
            %end;

          %else
            %do;
              tempx.firm_surplus_&shock.
            %end;
        %end;

      %else %if &simulation. = yes %then
        %do;
          tempx.firm_surplus_&dsetname.
        %end;
      ;
      merge work.firm_averages_other (in = in_firm_averages_other)
            work.firm_averages_wtp
            work.n_workers
            work.firm_state
            /*
            ** Using a random variable generated in the data preparation routine ensures
            ** that the same firms see the employer mandate in each simulation year. The
            ** random variable is used to assign firms to different compliance levels.
            */
            source.randoms&cps_base_year (keep = pid
                                                 uniform_rand1
                                          rename = (uniform_rand1 = rand_apply_ermand)
                                         );
      by pid;

      /*
      ** Output data file must include records from firm_averages_other
      */
      if in_firm_averages_other;

      /*
      ** Create arrays for variables used to calculate firms' average WTP and
      ** tax benefit of offering ESI plans
      */
      %macro create_plan_type_arrays_char(var);
        array &var. (&NUM_PLAN_TYPE_OPTIONS.) &var._hdhp
                                              &var._hmo
                                              &var._ppo
                                              &var._hmohdhp
                                              &var._ppohdhp
                                              &var._ppohmo
                                              &var._all3
                                              ;
      %mend create_plan_type_arrays_char;

      %create_plan_type_arrays_char(taxbenefit);
      %create_plan_type_arrays_char(exp_taxsav);
      %create_plan_type_arrays_char(penalty_unafford);
      %create_plan_type_arrays_char(er_mandate);
      %create_plan_type_arrays_char(perceived_er_mandate);

      /*
      ** Calculate the statutory employer mandate penalty
      */
      fulltime_employees = lf_firmsize * (lf_fulltime / n_workers);
      subj_to_er_mandate = (fulltime_employees >= &er_mandate_size.);

      er_mandate_no = 0;

      do i_plan_type = 1 to &NUM_PLAN_TYPE_OPTIONS;
        er_mandate(i_plan_type) = 0;
      end;

      if subj_to_er_mandate = 1 then
        do;
          /*
          ** Firm average "no offer"  penalty per employee
          */
          er_mandate_no = &er_mandate_nooffer.
                        * (fulltime_employees - &er_mandate_disregard.) / lf_firmsize;

          /*
          ** Firm average "unaffordable offer" penalty per employee
          */
          do i_plan_type = 1 to &NUM_PLAN_TYPE_OPTIONS;
            er_mandate(i_plan_type) = min(penalty_unafford(i_plan_type), er_mandate_no);
          end;
        end;

      /*
      ** Employer compliance with the penalty is low. In the behavioral model, we assume
      ** that only &pct_er_respond_mandate. percent of employers act as if they are liable
      ** for the mandate penalty.
      */

      perceived_er_mandate_no = 0;

      do i_plan_type = 1 to &NUM_PLAN_TYPE_OPTIONS;
        perceived_er_mandate(i_plan_type) = 0;
      end;

      if (rand_apply_ermand <= &pct_er_respond_mandate.) then
        do;
          perceived_er_mandate_no = er_mandate_no;

          do i_plan_type = 1 to &NUM_PLAN_TYPE_OPTIONS;
            perceived_er_mandate(i_plan_type) = er_mandate(i_plan_type);
          end;

        end;

      /*
      ** Total tax benefit: Tax savings plus foregone penalty
      */
      do i_plan_type = 1 to &NUM_PLAN_TYPE_OPTIONS;
        taxbenefit(i_plan_type) = sum(exp_taxsav(i_plan_type),
                                    - perceived_er_mandate(i_plan_type),
                                      perceived_er_mandate_no
                                      );
      end;

      drop i_plan_type;

    run;

%mend calc_employer_wtp_taxbenefit;
