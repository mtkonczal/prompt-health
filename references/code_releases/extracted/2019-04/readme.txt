readme.txt

## HISIM2 Code Segments, April 2019

This archive supplements the information provided in CBO’s April 2019 slide deck “HISIM2--The Health Insurance Simulation Model Used in Preparing CBO’s Spring 2019 Baseline Budget Projections” (April 2019), www.cbo.gov/publication/55097.

## Contents
There are ten files in this zipped archive file, six of which are computer code segments published in April 2019. To open the files without read-only access, save the zipped archive to a local file directory and extract the files to a new directory.

* readme.txt
This file.

* how_code_segments_used.pdf 
The document explains how the code segments are used within the model.

* hisim_dictionary_vars.csv
The file defines the variables used in the code segments.

* hisim_dictionary_macrovars.csv
The file defines the macro variables used in the code segments.

* prep_for_simulated_hiu_file.sas
The file contains a computer code segment from HISIM2 showing how prepared data and simulated firm offer information are combined to define coverage alternatives available for health insurance units (HIUs, the decisionmaking units in HISIM).

* simulate_multi_person_HIUs.sas
The file contains a computer code segment from HISIM2 showing how the probabilities of choices among the available coverage options are calculated by multiperson HIUs.

* simulate_single_person_HIUs.sas
The file contains a computer code segment from HISIM2 showing how the probabilities of choices among the available coverage options are calculated by single-person HIUs.

* simulate_HIUs_cvrg_held_const.sas
The file contains a computer code segment from HISIM2 that counts the number of people in HIUs in which all members’ coverage types are held constant because they are less likely to change their health insurance coverage status in response to the types of policy proposals that HISIM is designed to simulate.

* calc_U_ESI_Fpo_hiu2p.sas
The file contains a computer code segment from HISIM2 showing how multiperson HIUs calculate their utilities from choosing two alternative coverage combinations of public insurance and employment-based insurance (ESI) when the choice is which adult’s ESI family offer to take up.

* calc_U_nongroup_hiu1.sas
The file contains a computer code segment from HISIM2 showing how single-person HIUs calculate their utilities from choosing nongroup coverage alternatives.

## Disclosure Statement
The Congressional Budget Office strives to make its analyses accessible to the public and ensure the quality of the information available on its website. To more clearly illustrate the methodology CBO used to produce the spring 2019 health insurance baseline, CBO released several segments of computer code (and accompanying documentation for that code) used to generate those baseline estimates.

CBO may periodically publish updates to these code segments.

The computer code segments and documentation contained in this archive were created by CBO employees in their official capacity. 

***
Users may not use or modify the code segments and then present them as official government material.
***
