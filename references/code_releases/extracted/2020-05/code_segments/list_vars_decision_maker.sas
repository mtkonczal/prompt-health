/*
** Program    list_vars_decision_maker.sas
**
** Purpose    Define a macro variable of variables to keep from the decision_maker_calib
**            dataset
*/

%let list_vars_decision_maker = /* HIU variables */
                                h_seq
                                old_h_seq
                                hiu_id
                                disp_inc
                                joint_filer
                                n_esi_f_offer

                                /* Individual variables */
                                pid_1 - pid_&dim.
                                age_1 - age_&dim.
                                fwgt_1 - fwgt_&dim.
                                undoc_1 - undoc_&dim.
                                citizen_1 - citizen_&dim.
                                hiu_member_type_1 - hiu_member_type_&dim.
                                worker_choice_1 - worker_choice_&dim.
                                lf_hrswk_1 - lf_hrswk_&dim.

                                /* Individual income and tax related variables */
                                mtr_inc_1 - mtr_inc_&dim.
                                mtr_fic_ee_1 - mtr_fic_ee_&dim.
                                mtr_fic_er_1 - mtr_fic_er_&dim.
                                tx_exch_unit_id_1 - tx_exch_unit_id_&dim.
                                magipov_1 - magipov_&dim.
                                magipov_&base_year._1 - magipov_&base_year._&dim.
                                agipov_1 - agipov_&dim.
                                magi_inc_1 - magi_inc_&dim.
                                agi_inc_1 - agi_inc_&dim.
                                caidpov_1 - caidpov_&dim.

                                /* Individual Medicaid and CHIP eligibility */
                                schip_elig_1 - schip_elig_&dim.
                                pub_elig_pe_kid_1 - pub_elig_pe_kid_&dim.
                                pub_elig_pe_adult_1 - pub_elig_pe_adult_&dim.
                                pub_elig_ne_1 - pub_elig_ne_&dim.
                                mcd_elig_disabled_1 - mcd_elig_disabled_&dim.

                                /*
                                ** Individual ESI premiums that can be excluded from
                                ** income and FICA tax
                                */
                                prem_convelig_inc_1 - prem_convelig_inc_&dim.
                                prem_convelig_fic_1 - prem_convelig_fic_&dim.

                                /* Individual ESI offers */
                                offer_single2_1 - offer_single2_&dim.
                                offer_family2_1 - offer_family2_&dim.
                                offer_PPO_1 - offer_PPO_&dim.
                                offer_HMO_1 - offer_HMO_&dim.
                                offer_HDHP_1 - offer_HDHP_&dim.

                                /*
                                ** Individual probability of being in a specific health
                                ** status and corresponding spending
                                */
                                &probspendkeep.

                                /*
                                ** Individual premium cap on the self-employment deduction
                                ** for the self-employed
                                */
                                prem_max_se_ins_deduct_1 - prem_max_se_ins_deduct_&dim.

                                /* Individual ESI premiums of the plans offered */
                                prem_esi_hdhp_s_1 - prem_esi_hdhp_s_&dim.
                                prem_esi_hdhp_f_1 - prem_esi_hdhp_f_&dim.
                                prem_esi_hmo_s_1 - prem_esi_hmo_s_&dim.
                                prem_esi_hmo_f_1 - prem_esi_hmo_f_&dim.
                                prem_esi_ppo_s_1 - prem_esi_ppo_s_&dim.
                                prem_esi_ppo_f_1 - prem_esi_ppo_f_&dim.

                                /* Individual ESI premiums of the plans offered: employee's share */
                                prem_ee_esi_hdhp_s_1 - prem_ee_esi_hdhp_s_&dim.
                                prem_ee_esi_hdhp_f_1 - prem_ee_esi_hdhp_f_&dim.
                                prem_ee_esi_hmo_s_1 - prem_ee_esi_hmo_s_&dim.
                                prem_ee_esi_hmo_f_1 - prem_ee_esi_hmo_f_&dim.
                                prem_ee_esi_ppo_s_1 - prem_ee_esi_ppo_s_&dim.
                                prem_ee_esi_ppo_f_1 - prem_ee_esi_ppo_f_&dim.

                                /* Individual ESI premiums of the plans offered: employer's share */
                                prem_er_esi_hdhp_s_1 - prem_er_esi_hdhp_s_&dim.
                                prem_er_esi_hdhp_f_1 - prem_er_esi_hdhp_f_&dim.
                                prem_er_esi_hmo_s_1 - prem_er_esi_hmo_s_&dim.
                                prem_er_esi_hmo_f_1 - prem_er_esi_hmo_f_&dim.
                                prem_er_esi_ppo_s_1 - prem_er_esi_ppo_s_&dim.
                                prem_er_esi_ppo_f_1 - prem_er_esi_ppo_f_&dim.

                                /* Individual ESI cost sharing characteristics of the plans offered */
                                prem_deduct_esi_ppo_s_1 - prem_deduct_esi_ppo_s_&dim.
                                prem_coins_pre_esi_ppo_s_1 - prem_coins_pre_esi_ppo_s_&dim.
                                prem_coins_post_esi_ppo_s_1 - prem_coins_post_esi_ppo_s_&dim.
                                prem_oopmax_esi_ppo_s_1 - prem_oopmax_esi_ppo_s_&dim.

                                prem_deduct_esi_ppo_f_1 - prem_deduct_esi_ppo_f_&dim.
                                prem_coins_pre_esi_ppo_f_1 - prem_coins_pre_esi_ppo_f_&dim.
                                prem_coins_post_esi_ppo_f_1 - prem_coins_post_esi_ppo_f_&dim.
                                prem_oopmax_esi_ppo_f_1 - prem_oopmax_esi_ppo_f_&dim.

                                prem_deduct_esi_hmo_s_1 - prem_deduct_esi_hmo_s_&dim.
                                prem_coins_pre_esi_hmo_s_1 - prem_coins_pre_esi_hmo_s_&dim.
                                prem_coins_post_esi_hmo_s_1 - prem_coins_post_esi_hmo_s_&dim.
                                prem_oopmax_esi_hmo_s_1 - prem_oopmax_esi_hmo_s_&dim.

                                prem_deduct_esi_hmo_f_1 - prem_deduct_esi_hmo_f_&dim.
                                prem_coins_pre_esi_hmo_f_1 - prem_coins_pre_esi_hmo_f_&dim.
                                prem_coins_post_esi_hmo_f_1 - prem_coins_post_esi_hmo_f_&dim.
                                prem_oopmax_esi_hmo_f_1 - prem_oopmax_esi_hmo_f_&dim.

                                prem_deduct_esi_hdhp_s_1 - prem_deduct_esi_hdhp_s_&dim.
                                prem_coins_pre_esi_hdhp_s_1 - prem_coins_pre_esi_hdhp_s_&dim.
                                prem_coins_post_esi_hdhp_s_1 - prem_coins_post_esi_hdhp_s_&dim.
                                prem_oopmax_esi_hdhp_s_1 - prem_oopmax_esi_hdhp_s_&dim.

                                prem_deduct_esi_hdhp_f_1 - prem_deduct_esi_hdhp_f_&dim.
                                prem_coins_pre_esi_hdhp_f_1 - prem_coins_pre_esi_hdhp_f_&dim.
                                prem_coins_post_esi_hdhp_f_1 - prem_coins_post_esi_hdhp_f_&dim.
                                prem_oopmax_esi_hdhp_f_1 - prem_oopmax_esi_hdhp_f_&dim.

                                /* Individual HSA amount contributed by the employer */
                                prem_hsa_esi_hdhp_s_1 - prem_hsa_esi_hdhp_s_&dim.
                                prem_hsa_esi_hdhp_f_1 - prem_hsa_esi_hdhp_f_&dim.
                                ;
