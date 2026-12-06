/*
** Program    list_vars_synthetic_firm.sas
**
** Purpose    Define a macro variable of variables to keep from the syn_firm_calib_a_&dsetname.
**            dataset
*/

%let list_vars_synthetic_firm = pid
                                disp_inc
                                fpl
                                fpl2017
                                hiu_size_full
                                lf_firmsize
                                age_:
                                exp_spend
                                wtp_hiu_all3
                                wtp_hiu_ppohmo
                                wtp_hiu_ppohdhp
                                wtp_hiu_hmohdhp
                                wtp_hiu_ppo
                                wtp_hiu_hmo
                                wtp_hiu_hdhp

                                /*
                                ** Premiums and expected spending for all choices
                                */

                                /* ESI Single in a single-person HIU */
                                prem_esi_s_ppo_hiu1
                                prem_esi_s_hmo_hiu1
                                prem_esi_s_hdhp_hiu1

                                es_esi_s_ppo_hiu1
                                es_esi_s_hmo_hiu1
                                es_esi_s_hdhp_hiu1

                                /* Exchange on-marketplace in a single-person HIU */
                                prem_exb_hiu1_all3_o
                                prem_exb_hiu1_ppohmo_o
                                prem_exb_hiu1_ppohdhp_o
                                prem_exb_hiu1_hmohdhp_o
                                prem_exb_hiu1_ppo_o
                                prem_exb_hiu1_hmo_o
                                prem_exb_hiu1_hdhp_o
                                prem_exb_hiu1_no

                                prem_exs_hiu1_all3_o
                                prem_exs_hiu1_ppohmo_o
                                prem_exs_hiu1_ppohdhp_o
                                prem_exs_hiu1_hmohdhp_o
                                prem_exs_hiu1_ppo_o
                                prem_exs_hiu1_hmo_o
                                prem_exs_hiu1_hdhp_o
                                prem_exs_hiu1_no

                                prem_exg_hiu1_all3_o
                                prem_exg_hiu1_ppohmo_o
                                prem_exg_hiu1_ppohdhp_o
                                prem_exg_hiu1_hmohdhp_o
                                prem_exg_hiu1_ppo_o
                                prem_exg_hiu1_hmo_o
                                prem_exg_hiu1_hdhp_o
                                prem_exg_hiu1_no

                                es_exb_hiu1_all3_o
                                es_exb_hiu1_ppohmo_o
                                es_exb_hiu1_ppohdhp_o
                                es_exb_hiu1_hmohdhp_o
                                es_exb_hiu1_ppo_o
                                es_exb_hiu1_hmo_o
                                es_exb_hiu1_hdhp_o
                                es_exb_hiu1_no

                                es_exs_hiu1_all3_o
                                es_exs_hiu1_ppohmo_o
                                es_exs_hiu1_ppohdhp_o
                                es_exs_hiu1_hmohdhp_o
                                es_exs_hiu1_ppo_o
                                es_exs_hiu1_hmo_o
                                es_exs_hiu1_hdhp_o
                                es_exs_hiu1_no

                                es_exg_hiu1_all3_o
                                es_exg_hiu1_ppohmo_o
                                es_exg_hiu1_ppohdhp_o
                                es_exg_hiu1_hmohdhp_o
                                es_exg_hiu1_ppo_o
                                es_exg_hiu1_hmo_o
                                es_exg_hiu1_hdhp_o
                                es_exg_hiu1_no

                                /* Public insurance (Medicaid) in a single-person HIU */
                                prem_pub_hiu1
                                es_pub_hiu1

                                /* Off-marketplace in a single-person HIU */
                                prem_ngb_hiu1_all3_o
                                prem_ngb_hiu1_ppohmo_o
                                prem_ngb_hiu1_ppohdhp_o
                                prem_ngb_hiu1_hmohdhp_o
                                prem_ngb_hiu1_ppo_o
                                prem_ngb_hiu1_hmo_o
                                prem_ngb_hiu1_hdhp_o
                                prem_ngb_hiu1_no

                                prem_ngs_hiu1_all3_o
                                prem_ngs_hiu1_ppohmo_o
                                prem_ngs_hiu1_ppohdhp_o
                                prem_ngs_hiu1_hmohdhp_o
                                prem_ngs_hiu1_ppo_o
                                prem_ngs_hiu1_hmo_o
                                prem_ngs_hiu1_hdhp_o
                                prem_ngs_hiu1_no

                                prem_ngg_hiu1_all3_o
                                prem_ngg_hiu1_ppohmo_o
                                prem_ngg_hiu1_ppohdhp_o
                                prem_ngg_hiu1_hmohdhp_o
                                prem_ngg_hiu1_ppo_o
                                prem_ngg_hiu1_hmo_o
                                prem_ngg_hiu1_hdhp_o
                                prem_ngg_hiu1_no

                                es_ngb_hiu1_all3_o
                                es_ngb_hiu1_ppohmo_o
                                es_ngb_hiu1_ppohdhp_o
                                es_ngb_hiu1_hmohdhp_o
                                es_ngb_hiu1_ppo_o
                                es_ngb_hiu1_hmo_o
                                es_ngb_hiu1_hdhp_o
                                es_ngb_hiu1_no

                                es_ngs_hiu1_all3_o
                                es_ngs_hiu1_ppohmo_o
                                es_ngs_hiu1_ppohdhp_o
                                es_ngs_hiu1_hmohdhp_o
                                es_ngs_hiu1_ppo_o
                                es_ngs_hiu1_hmo_o
                                es_ngs_hiu1_hdhp_o
                                es_ngs_hiu1_no

                                es_ngg_hiu1_all3_o
                                es_ngg_hiu1_ppohmo_o
                                es_ngg_hiu1_ppohdhp_o
                                es_ngg_hiu1_hmohdhp_o
                                es_ngg_hiu1_ppo_o
                                es_ngg_hiu1_hmo_o
                                es_ngg_hiu1_hdhp_o
                                es_ngg_hiu1_no

                                /* Uninsured in a single-person HIU */
                                prem_un_hiu1
                                es_un_hiu1

                                /* ESI Family Plan in a multi-person HIU */
                                prem_esi_f_ppo_1
                                prem_esi_f_hmo_1
                                prem_esi_f_hdhp_1

                                prem_esi_f_ppo_2
                                prem_esi_f_hmo_2
                                prem_esi_f_hdhp_2

                                es_esi_f_ppo_1
                                es_esi_f_hmo_1
                                es_esi_f_hdhp_1

                                es_esi_f_ppo_2
                                es_esi_f_hmo_2
                                es_esi_f_hdhp_2

                                /*
                                ** ESI Family plan with Medicaid double coverage
                                ** in a multi-person HIU
                                */
                                prem_esi_fdbl_ppo_1
                                prem_esi_fdbl_hmo_1
                                prem_esi_fdbl_hdhp_1

                                prem_esi_fdbl_ppo_2
                                prem_esi_fdbl_hmo_2
                                prem_esi_fdbl_hdhp_2

                                es_esi_fdbl_ppo_1
                                es_esi_fdbl_hmo_1
                                es_esi_fdbl_hdhp_1

                                es_esi_fdbl_ppo_2
                                es_esi_fdbl_hmo_2
                                es_esi_fdbl_hdhp_2

                                /* ESI Single Plan in a multi-person HIU */
                                prem_esi_s_ppo_1_1
                                prem_esi_s_hmo_1_1
                                prem_esi_s_hdhp_1_1

                                es_esi_s_ppo_1_1
                                es_esi_s_hmo_1_1
                                es_esi_s_hdhp_1_1

                                prem_esi_s_ppo_2_1
                                prem_esi_s_hmo_2_1
                                prem_esi_s_hdhp_2_1

                                es_esi_s_ppo_2_1
                                es_esi_s_hmo_2_1
                                es_esi_s_hdhp_2_1

                                prem_esi_s_ppo_2_2
                                prem_esi_s_hmo_2_2
                                prem_esi_s_hdhp_2_2

                                es_esi_s_ppo_2_2
                                es_esi_s_hmo_2_2
                                es_esi_s_hdhp_2_2

                                prem_esi_s_ppoppo_2_12
                                prem_esi_s_ppohmo_2_12
                                prem_esi_s_ppohdhp_2_12

                                prem_esi_s_hmoppo_2_12
                                prem_esi_s_hmohmo_2_12
                                prem_esi_s_hmohdhp_2_12

                                prem_esi_s_hdhpppo_2_12
                                prem_esi_s_hdhphmo_2_12
                                prem_esi_s_hdhphdhp_2_12

                                es_esi_s_ppoppo_2_12
                                es_esi_s_ppohmo_2_12
                                es_esi_s_ppohdhp_2_12

                                es_esi_s_hmoppo_2_12
                                es_esi_s_hmohmo_2_12
                                es_esi_s_hmohdhp_2_12

                                es_esi_s_hdhpppo_2_12
                                es_esi_s_hdhphmo_2_12
                                es_esi_s_hdhphdhp_2_12

                                /*
                                ** ESI Single Plan with Medicaid double coverage
                                ** in a multi-person HIU
                                */
                                prem_esi_sdbl_ppo_1_1
                                prem_esi_sdbl_hmo_1_1
                                prem_esi_sdbl_hdhp_1_1

                                es_esi_sdbl_ppo_1_1
                                es_esi_sdbl_hmo_1_1
                                es_esi_sdbl_hdhp_1_1

                                prem_esi_sdbl_ppo_2_1
                                prem_esi_sdbl_hmo_2_1
                                prem_esi_sdbl_hdhp_2_1

                                es_esi_sdbl_ppo_2_1
                                es_esi_sdbl_hmo_2_1
                                es_esi_sdbl_hdhp_2_1

                                prem_esi_sdbl_ppo_2_2
                                prem_esi_sdbl_hmo_2_2
                                prem_esi_sdbl_hdhp_2_2

                                es_esi_sdbl_ppo_2_2
                                es_esi_sdbl_hmo_2_2
                                es_esi_sdbl_hdhp_2_2

                                prem_esi_sdbl_ppoppo_2_12
                                prem_esi_sdbl_ppohmo_2_12
                                prem_esi_sdbl_ppohdhp_2_12

                                prem_esi_sdbl_hmoppo_2_12
                                prem_esi_sdbl_hmohmo_2_12
                                prem_esi_sdbl_hmohdhp_2_12

                                prem_esi_sdbl_hdhpppo_2_12
                                prem_esi_sdbl_hdhphmo_2_12
                                prem_esi_sdbl_hdhphdhp_2_12

                                es_esi_sdbl_ppoppo_2_12
                                es_esi_sdbl_ppohmo_2_12
                                es_esi_sdbl_ppohdhp_2_12

                                es_esi_sdbl_hmoppo_2_12
                                es_esi_sdbl_hmohmo_2_12
                                es_esi_sdbl_hmohdhp_2_12

                                es_esi_sdbl_hdhpppo_2_12
                                es_esi_sdbl_hdhphmo_2_12
                                es_esi_sdbl_hdhphdhp_2_12

                                /* Marketplace plans in a multi-person HIU */
                                prem_exb_hiu1p_all3_o
                                prem_exb_hiu1p_ppohmo_o
                                prem_exb_hiu1p_ppohdhp_o
                                prem_exb_hiu1p_hmohdhp_o
                                prem_exb_hiu1p_ppo_o
                                prem_exb_hiu1p_hmo_o

                                prem_exb_hiu1p_hdhp_o
                                prem_exb_hiu1p_no
                                prem_exs_hiu1p_all3_o
                                prem_exs_hiu1p_ppohmo_o
                                prem_exs_hiu1p_ppohdhp_o
                                prem_exs_hiu1p_hmohdhp_o
                                prem_exs_hiu1p_ppo_o
                                prem_exs_hiu1p_hmo_o
                                prem_exs_hiu1p_hdhp_o
                                prem_exs_hiu1p_no

                                prem_exg_hiu1p_all3_o
                                prem_exg_hiu1p_ppohmo_o
                                prem_exg_hiu1p_ppohdhp_o
                                prem_exg_hiu1p_hmohdhp_o
                                prem_exg_hiu1p_ppo_o
                                prem_exg_hiu1p_hmo_o
                                prem_exg_hiu1p_hdhp_o
                                prem_exg_hiu1p_no

                                es_exb_hiu1p_all3_o
                                es_exb_hiu1p_ppohmo_o
                                es_exb_hiu1p_ppohdhp_o
                                es_exb_hiu1p_hmohdhp_o
                                es_exb_hiu1p_ppo_o
                                es_exb_hiu1p_hmo_o
                                es_exb_hiu1p_hdhp_o
                                es_exb_hiu1p_no

                                es_exs_hiu1p_all3_o
                                es_exs_hiu1p_ppohmo_o
                                es_exs_hiu1p_ppohdhp_o
                                es_exs_hiu1p_hmohdhp_o
                                es_exs_hiu1p_ppo_o
                                es_exs_hiu1p_hmo_o
                                es_exs_hiu1p_hdhp_o
                                es_exs_hiu1p_no

                                es_exg_hiu1p_all3_o
                                es_exg_hiu1p_ppohmo_o
                                es_exg_hiu1p_ppohdhp_o
                                es_exg_hiu1p_hmohdhp_o
                                es_exg_hiu1p_ppo_o
                                es_exg_hiu1p_hmo_o
                                es_exg_hiu1p_hdhp_o
                                es_exg_hiu1p_no

                                /* Medicaid coverage in a multi-person HIU */
                                prem_pub_hiu1p
                                es_pub_hiu1p

                                /* Off-marketplace in a multi-person HIU */
                                prem_ngb_hiu1p_all3_o
                                prem_ngb_hiu1p_ppohmo_o
                                prem_ngb_hiu1p_ppohdhp_o
                                prem_ngb_hiu1p_hmohdhp_o
                                prem_ngb_hiu1p_ppo_o
                                prem_ngb_hiu1p_hmo_o
                                prem_ngb_hiu1p_hdhp_o
                                prem_ngb_hiu1p_no

                                prem_ngs_hiu1p_all3_o
                                prem_ngs_hiu1p_ppohmo_o
                                prem_ngs_hiu1p_ppohdhp_o
                                prem_ngs_hiu1p_hmohdhp_o
                                prem_ngs_hiu1p_ppo_o
                                prem_ngs_hiu1p_hmo_o
                                prem_ngs_hiu1p_hdhp_o
                                prem_ngs_hiu1p_no

                                prem_ngg_hiu1p_all3_o
                                prem_ngg_hiu1p_ppohmo_o
                                prem_ngg_hiu1p_ppohdhp_o
                                prem_ngg_hiu1p_hmohdhp_o
                                prem_ngg_hiu1p_ppo_o
                                prem_ngg_hiu1p_hmo_o
                                prem_ngg_hiu1p_hdhp_o
                                prem_ngg_hiu1p_no

                                es_ngb_hiu1p_all3_o
                                es_ngb_hiu1p_ppohmo_o
                                es_ngb_hiu1p_ppohdhp_o
                                es_ngb_hiu1p_hmohdhp_o
                                es_ngb_hiu1p_ppo_o
                                es_ngb_hiu1p_hmo_o
                                es_ngb_hiu1p_hdhp_o
                                es_ngb_hiu1p_no

                                es_ngs_hiu1p_all3_o
                                es_ngs_hiu1p_ppohmo_o
                                es_ngs_hiu1p_ppohdhp_o
                                es_ngs_hiu1p_hmohdhp_o
                                es_ngs_hiu1p_ppo_o
                                es_ngs_hiu1p_hmo_o
                                es_ngs_hiu1p_hdhp_o
                                es_ngs_hiu1p_no

                                es_ngg_hiu1p_all3_o
                                es_ngg_hiu1p_ppohmo_o
                                es_ngg_hiu1p_ppohdhp_o
                                es_ngg_hiu1p_hmohdhp_o
                                es_ngg_hiu1p_ppo_o
                                es_ngg_hiu1p_hmo_o
                                es_ngg_hiu1p_hdhp_o
                                es_ngg_hiu1p_no

                                /* Uninsured in a multi-person HIU */
                                prem_un_hiu1p
                                es_un_hiu1p

                                marginal_utility

                                /* Other variables of interest */
                                denom_s_all3
                                denom_s_ppohmo
                                denom_s_ppohdhp
                                denom_s_hmohdhp
                                denom_s_ppo
                                denom_s_hmo
                                denom_s_hdhp
                                denom_s_no

                                denom_f_all3
                                denom_f_ppohmo
                                denom_f_ppohdhp
                                denom_f_hmohdhp
                                denom_f_ppo
                                denom_f_hmo
                                denom_f_hdhp
                                denom_f_no

                                p_f_ppo_all3_from_er
                                p_f_hmo_all3_from_er
                                p_f_hdhp_all3_from_er

                                p_f_ppo_ppohmo_from_er
                                p_f_hmo_ppohmo_from_er

                                p_f_ppo_ppohdhp_from_er
                                p_f_hdhp_ppohdhp_from_er

                                p_f_hmo_hmohdhp_from_er
                                p_f_hdhp_hmohdhp_from_er

                                p_f_ppo_ppo_from_er
                                p_f_hmo_hmo_from_er
                                p_f_hdhp_hdhp_from_er

                                p_s_ppo_all3_from_er
                                p_s_hmo_all3_from_er
                                p_s_hdhp_all3_from_er

                                p_s_ppo_ppohmo_from_er
                                p_s_hmo_ppohmo_from_er

                                p_s_ppo_ppohdhp_from_er
                                p_s_hdhp_ppohdhp_from_er

                                p_s_hmo_hmohdhp_from_er
                                p_s_hdhp_hmohdhp_from_er

                                p_s_ppo_ppo_from_er
                                p_s_hmo_hmo_from_er
                                p_s_hdhp_hdhp_from_er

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

                                prem_hsa_esi_hdhp_s
                                prem_hsa_esi_hdhp_f

                                exch_subsidy_all3_o
                                exch_subsidy_ppohmo_o
                                exch_subsidy_ppohdhp_o
                                exch_subsidy_hmohdhp_o
                                exch_subsidy_ppo_o
                                exch_subsidy_hmo_o
                                exch_subsidy_hdhp_o
                                exch_subsidy_no

                                U_exb_hiu1_all3_o
                                U_exb_hiu1_ppohmo_o
                                U_exb_hiu1_ppohdhp_o
                                U_exb_hiu1_hmohdhp_o
                                U_exb_hiu1_ppo_o
                                U_exb_hiu1_hmo_o
                                U_exb_hiu1_hdhp_o
                                U_exb_hiu1_no

                                U_exs_hiu1_all3_o
                                U_exs_hiu1_ppohmo_o
                                U_exs_hiu1_ppohdhp_o
                                U_exs_hiu1_hmohdhp_o
                                U_exs_hiu1_ppo_o
                                U_exs_hiu1_hmo_o
                                U_exs_hiu1_hdhp_o
                                U_exs_hiu1_no

                                U_exg_hiu1_all3_o
                                U_exg_hiu1_ppohmo_o
                                U_exg_hiu1_ppohdhp_o
                                U_exg_hiu1_hmohdhp_o
                                U_exg_hiu1_ppo_o
                                U_exg_hiu1_hmo_o
                                U_exg_hiu1_hdhp_o
                                U_exg_hiu1_no

                                U_ngb_hiu1_all3_o
                                U_ngb_hiu1_ppohmo_o
                                U_ngb_hiu1_ppohdhp_o
                                U_ngb_hiu1_hmohdhp_o
                                U_ngb_hiu1_ppo_o
                                U_ngb_hiu1_hmo_o
                                U_ngb_hiu1_hdhp_o
                                U_ngb_hiu1_no

                                U_ngs_hiu1_all3_o
                                U_ngs_hiu1_ppohmo_o
                                U_ngs_hiu1_ppohdhp_o
                                U_ngs_hiu1_hmohdhp_o
                                U_ngs_hiu1_ppo_o
                                U_ngs_hiu1_hmo_o
                                U_ngs_hiu1_hdhp_o
                                U_ngs_hiu1_no

                                U_ngg_hiu1_all3_o
                                U_ngg_hiu1_ppohmo_o
                                U_ngg_hiu1_ppohdhp_o
                                U_ngg_hiu1_hmohdhp_o
                                U_ngg_hiu1_ppo_o
                                U_ngg_hiu1_hmo_o
                                U_ngg_hiu1_hdhp_o
                                U_ngg_hiu1_no

                                U_esi_s_ppo_hiu1
                                U_esi_s_hmo_hiu1
                                U_esi_s_hdhp_hiu1

                                U_pub_hiu1

                                U_un_hiu1

                                U_exb_hiu1p_all3_o
                                U_exb_hiu1p_ppohmo_o
                                U_exb_hiu1p_ppohdhp_o
                                U_exb_hiu1p_hmohdhp_o
                                U_exb_hiu1p_ppo_o
                                U_exb_hiu1p_hmo_o
                                U_exb_hiu1p_hdhp_o
                                U_exb_hiu1p_no

                                U_exs_hiu1p_all3_o
                                U_exs_hiu1p_ppohmo_o
                                U_exs_hiu1p_ppohdhp_o
                                U_exs_hiu1p_hmohdhp_o
                                U_exs_hiu1p_ppo_o
                                U_exs_hiu1p_hmo_o
                                U_exs_hiu1p_hdhp_o
                                U_exs_hiu1p_no

                                U_exg_hiu1p_all3_o
                                U_exg_hiu1p_ppohmo_o
                                U_exg_hiu1p_ppohdhp_o
                                U_exg_hiu1p_hmohdhp_o
                                U_exg_hiu1p_ppo_o
                                U_exg_hiu1p_hmo_o
                                U_exg_hiu1p_hdhp_o
                                U_exg_hiu1p_no

                                U_ngb_hiu1p_all3_o
                                U_ngb_hiu1p_ppohmo_o
                                U_ngb_hiu1p_ppohdhp_o
                                U_ngb_hiu1p_hmohdhp_o
                                U_ngb_hiu1p_ppo_o
                                U_ngb_hiu1p_hmo_o
                                U_ngb_hiu1p_hdhp_o
                                U_ngb_hiu1p_no

                                U_ngs_hiu1p_all3_o
                                U_ngs_hiu1p_ppohmo_o
                                U_ngs_hiu1p_ppohdhp_o
                                U_ngs_hiu1p_hmohdhp_o
                                U_ngs_hiu1p_ppo_o
                                U_ngs_hiu1p_hmo_o
                                U_ngs_hiu1p_hdhp_o
                                U_ngs_hiu1p_no

                                U_ngg_hiu1p_all3_o
                                U_ngg_hiu1p_ppohmo_o
                                U_ngg_hiu1p_ppohdhp_o
                                U_ngg_hiu1p_hmohdhp_o
                                U_ngg_hiu1p_ppo_o
                                U_ngg_hiu1p_hmo_o
                                U_ngg_hiu1p_hdhp_o
                                U_ngg_hiu1p_no

                                U_esi_f_ppo_1
                                U_esi_f_hmo_1
                                U_esi_f_hdhp_1
                                U_esi_fdbl_ppo_1
                                U_esi_fdbl_hmo_1
                                U_esi_fdbl_hdhp_1

                                U_esi_f_ppo_1_ofm
                                U_esi_f_hmo_1_ofm
                                U_esi_f_hdhp_1_ofm
                                U_esi_fdbl_ppo_1_ofm
                                U_esi_fdbl_hmo_1_ofm
                                U_esi_fdbl_hdhp_1_ofm

                                U_esi_f_ppo_2
                                U_esi_f_hmo_2
                                U_esi_f_hdhp_2
                                U_esi_fdbl_ppo_2
                                U_esi_fdbl_hmo_2
                                U_esi_fdbl_hdhp_2

                                U_esi_f_ppo_2_ofm
                                U_esi_f_hmo_2_ofm
                                U_esi_f_hdhp_2_ofm
                                U_esi_fdbl_ppo_2_ofm
                                U_esi_fdbl_hmo_2_ofm
                                U_esi_fdbl_hdhp_2_ofm

                                U_esi_s_ppo_1_1
                                U_esi_s_ppo_1_1_ofm
                                U_esi_s_ppo_2_1
                                U_esi_s_ppo_2_1_ofm
                                U_esi_s_ppo_2_2
                                U_esi_s_ppo_2_2_ofm
                                U_esi_s_ppoppo_2_12
                                U_esi_s_ppohmo_2_12
                                U_esi_s_ppohdhp_2_12

                                U_esi_s_hmo_1_1
                                U_esi_s_hmo_1_1_ofm
                                U_esi_s_hmo_2_1
                                U_esi_s_hmo_2_1_ofm
                                U_esi_s_hmo_2_2
                                U_esi_s_hmo_2_2_ofm
                                U_esi_s_hmoppo_2_12
                                U_esi_s_hmohmo_2_12
                                U_esi_s_hmohdhp_2_12

                                U_esi_s_hdhp_1_1
                                U_esi_s_hdhp_1_1_ofm
                                U_esi_s_hdhp_2_1
                                U_esi_s_hdhp_2_1_ofm
                                U_esi_s_hdhp_2_2
                                U_esi_s_hdhp_2_2_ofm
                                U_esi_s_hdhpppo_2_12
                                U_esi_s_hdhphmo_2_12
                                U_esi_s_hdhphdhp_2_12

                                U_esi_sdbl_ppo_1_1
                                U_esi_sdbl_ppo_1_1_ofm
                                U_esi_sdbl_ppo_2_1
                                U_esi_sdbl_ppo_2_1_ofm
                                U_esi_sdbl_ppo_2_2
                                U_esi_sdbl_ppo_2_2_ofm
                                U_esi_sdbl_ppoppo_2_12
                                U_esi_sdbl_hmoppo_2_12
                                U_esi_sdbl_hdhpppo_2_12

                                U_esi_sdbl_hmo_1_1
                                U_esi_sdbl_hmo_1_1_ofm
                                U_esi_sdbl_hmo_2_1
                                U_esi_sdbl_hmo_2_1_ofm
                                U_esi_sdbl_hmo_2_2
                                U_esi_sdbl_hmo_2_2_ofm
                                U_esi_sdbl_ppohmo_2_12
                                U_esi_sdbl_hmohmo_2_12
                                U_esi_sdbl_hdhphmo_2_12

                                U_esi_sdbl_hdhp_1_1
                                U_esi_sdbl_hdhp_1_1_ofm
                                U_esi_sdbl_hdhp_2_1
                                U_esi_sdbl_hdhp_2_1_ofm
                                U_esi_sdbl_hdhp_2_2
                                U_esi_sdbl_hdhp_2_2_ofm
                                U_esi_sdbl_ppohdhp_2_12
                                U_esi_sdbl_hmohdhp_2_12

                                U_pub_hiu1p
                                U_un_hiu1p

                                afford_offer_ppo
                                afford_offer_hmo
                                afford_offer_hdhp
                                afford_offer_infam
                                ;
