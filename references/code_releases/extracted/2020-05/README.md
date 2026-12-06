# HISIM2 Code Segments, May 2020

This zipped archive file supplements the information provided in CBO’s slide deck
“How CBO Models Firms' Behavior in HISIM2 in Its Baseline Budget Projections as of
March 6, 2020” (April 2020), www.cbo.gov/publication/56303.

The code segments in the archive file are used to produce firms’ decisions about whether
to offer employment-based insurance and which type of plans to offer among the
alternatives in their choice set.

The code is written in SAS, version 9.4.

## Directions
To open the files without read-only access, save the zipped archive to a local file
directory and extract the files to a new directory.

## Contents
The package contains 12 files, 6 of which are computer code segments published in May 2020.

The package contains three files in the root directory and two subdirectories:

* DISCLOSURES.md
  The file provides information about CBO's legal limitations related to the computer code
  segments, variable definition files, and documentation in this package.

* LICENSE.md
  The file provides license information about the computer code segments, variable
  definition files, and documentation contained in the package.

* README.md
  This file.

### docs
The docs subdirectory contains three files:

* HISIM2_macro_variable_descriptions.pdf
  The file contains the definitions of the macro variables used in the code segments.

* HISIM2_variable_descriptions.pdf
  The file contains the definitions of the variables used in the code segments.

* Overview_of_HISIM2_code.pdf
  The document explains how the code segments are used within the HISIM2 model.

### code_segments
The code_segments subdirectory contains six segments of HISIM2's code for firms'
decisions:

* calc_employer_wtp_taxbenefit.sas
  The file contains a program that calculates the following values:
    * Firms' employees' average willingness to pay (wtp) for employment-based insurance,
    * Firms' tax benefit of offering health insurance, and
    * Related variables that firms use to make offer decisions.

* keep_ind_vars_about_wtp.sas
  The file contains a computer code segment from HISIM2 that keeps individual-level
  variables related to willingness to pay and marginal utility in the calibration routine
  to be used in the output routine.

* list_vars_decision_maker.sas
  The file contains a computer code segment from HISIM2 that lists
  health insurance unit-level variables to be used to calculate willingness to pay
  in parallel processing in calc_employer_wtp_taxbenefit.sas.

* list_vars_synthetic_firm.sas
  The file contains a computer code segment from HISIM2 that lists
  individual-level variables to be kept in keep_ind_vars_about_wtp.sas.

* run_employer_behavior.sas
  The file contains the main shell program that calls other code segments to run the
  firms' behavior programs in the preparation, calibration, and simulation routines.

* sim_employer_offers.sas
  The file contains a computer code segment from HISIM2 showing how firms
  determine whether to offer employment-based insurance and, if so,
  the type of plans to offer among alternatives in firms' choice sets based on the
  calculated objective function values.

## Contact
Questions about the data and computer code in this zipped archive may be directed to
CBO's Office of Communications at communications@cbo.gov.

CBO will respond to such requests as its workload permits.