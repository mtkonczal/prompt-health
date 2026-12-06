/*
** Program    keep_ind_vars_about_wtp.sas
**
** Purpose    Keep individual-level variables related to WTP and marginal utility in the
**            calibration routine. The dataset of those kept variables,
**            wtp_mu_to_mrg_&dsetname, are used to produce diagnostic statistics
**            in the output routine.
**
** Inputs     Data file "syn_firm_calib_a_&dsetname.": an individual-level dataset
**            containing variables employees use to make decisions about their health
**            insurance coverages such as their HIU characteristics, eligible coverage
**            types, plan characteristics, their demand for specific coverage types, etc.
**
** Outputs    In the calibration routine, data file "wtp_mu_to_mrg_&dsetname.";
*/

%macro keep_ind_vars_about_wtp;

%include "list_vars_synthetic_firm.sas";
  /*
  ** Keep individual-level variables related to WTP and marginal utility
  ** in the calibration routine.
  */
  %if (%lowcase(&shell_type.) = shell_calibration
   and &firm_plan_assignment. = no) %then
    %do;

      proc sort data = tempx.syn_firm_calib_a_&dsetname. (where = (pid = coworker_pid))
                out = tempx.wtp_mu_to_mrg_&dsetname. (keep = &list_vars_synthetic_firm.) nodupkey;
      by pid;
      run;

    %end;

%mend keep_ind_vars_about_wtp;
