-- PROCEDURE: dbo.archive_rpt_info()

-- DROP PROCEDURE IF EXISTS dbo.archive_rpt_info();

CREATE OR REPLACE PROCEDURE dbo.archive_rpt_info(
	)
LANGUAGE 'plpgsql'
AS $BODY$
--==============================================================================================================
--   Process Name:  ARCHIVE_RPT_INFO
--
--   Author:  Rahul Thakur
--
--   Purpose: To archive old data from RPT_INFO
--			- RPT_ID should be suspended in RPT_CNTRL
--			- Archival date before which data will be archived, retrieved from PPS_PARMS
--
--   Change Log
--
--   Change Date   Person making change			CR Number			Description of Change
--   ------------------------------------------------------------------------------------------------------------
--   14-Feb-2024   Rahul Thakur					CHG2331663			Initial Development
--   19-Mar-2024   Rahul Thakur					CHG2351734			OffSprint 2 2024-
--																	GTR-6100: Archive RPT_Overrides Table
--																	GTR-6102: Updating RPT_CNTRL's ARCHIVE_STATUS
--																		to 'Archived by GTIT' for archived RPT_IDs
--===============================================================================================================

	DECLARE Var_ArchiveDate DATE := NULL;
	Var_RPT_INFO_Before_Count bigint := NULL;
	Var_RPT_INFO_After_Count bigint := NULL;
	Var_RPT_INFO_ARCHIVE_Before_Count  bigint= NULL;
	Var_RPT_INFO_ARCHIVE_After_Count bigint := NULL;
	Var_RPT_OVERRIDES_Before_Count bigint := NULL;
	Var_RPT_OVERRIDES_After_Count bigint := NULL;
	Var_RPT_OVERRIDES_ARCHIVE_Before_Count bigint := NULL;
	Var_RPT_OVERRIDES_ARCHIVE_After_Count bigint := NULL;
	Var_LowestRuleToRun char varying(50) := NULL;
	error_catch$ERROR_STATE TEXT;
   	error_catch$ERROR_MESSAGE TEXT;
BEGIN

	INSERT INTO dbo.masterrunlog (
		parentdesc
		,shortdesc
		,tablename
		,updatetime
		,database
		,addlinfo
		,processname
		,nbrrows
		,method
		)
	VALUES (
		'Achive RPT_INFO'
		,'Achive RPT_INFO'
		,NULL
		,current_timestamp
		,current_database()
		,'Process Started'
		,'dbo.ARCHIVE_RPT_INFO'
		,NULL
		,NULL
		);

		-- Begin transaction

		

		SELECT COUNT(1) INTO Var_RPT_INFO_Before_Count
		FROM dbo.RPT_INFO;
		
		SELECT COUNT(1) INTO Var_RPT_INFO_ARCHIVE_Before_Count
		FROM dbo.RPT_INFO_ARCHIVE;

		
		-- RPT_INFO and RPT_INFO_ARCHIVE before count
		INSERT INTO dbo.masterrunlog (
		parentdesc
		,shortdesc
		,tablename
		,updatetime
		,database
		,addlinfo
		,processname
		,nbrrows
		,method
		)
		VALUES (
			'Achive RPT_INFO'
			,'Achive RPT_INFO'
			,'RPT_INFO'
			,current_timestamp
			,current_database()
			,'RPT_INFO Before Count'
			,'dbo.ARCHIVE_RPT_INFO'
			,Var_RPT_INFO_Before_Count
			,NULL
			);

		

		INSERT INTO dbo.masterrunlog (
		parentdesc
		,shortdesc
		,tablename
		,updatetime
		,database
		,addlinfo
		,processname
		,nbrrows
		,method
		)
		VALUES (
			'Achive RPT_INFO'
			,'Achive RPT_INFO'
			,'RPT_INFO_ARCHIVE'
			,current_timestamp
			,current_database()
			,'RPT_INFO_ARCHIVE Before Count'
			,'dbo.ARCHIVE_RPT_INFO'
			,Var_RPT_INFO_ARCHIVE_Before_Count
			,NULL
			);

		

		SELECT   COUNT(1) into Var_RPT_OVERRIDES_Before_Count
		FROM dbo.RPT_OVERRIDES;

		SELECT  COUNT(1) into Var_RPT_OVERRIDES_ARCHIVE_Before_Count 
		FROM dbo.RPT_OVERRIDES_ARCHIVE;

		-- RPT_OVERRIDES and RPT_OVERRIDES_ARCHIVE before count
		INSERT INTO dbo.masterrunlog (
		parentdesc
		,shortdesc
		,tablename
		,updatetime
		,database
		,addlinfo
		,processname
		,nbrrows
		,method
		)
		VALUES (
			'Achive RPT_INFO'
			,'Achive RPT_INFO'
			,'RPT_OVERRIDES'
			,current_timestamp
			,current_database()
			,'RPT_OVERRIDES Before Count'
			,'dbo.ARCHIVE_RPT_INFO'
			,Var_RPT_OVERRIDES_Before_Count
			,NULL
			);

		INSERT INTO dbo.masterrunlog ( 		
			parentdesc 		
			,shortdesc 		
			,tablename 		
			,updatetime 		
			,database 		
			,addlinfo 		
			,processname 		
			,nbrrows 		
			,method 		
		)
		VALUES (
			'Achive RPT_INFO'
			,'Achive RPT_INFO'
			,'RPT_OVERRIDES_ARCHIVE'
			,current_timestamp
			,current_database()
			,'RPT_OVERRIDES_ARCHIVE Before Count'
			,'dbo.ARCHIVE_RPT_INFO'
			,Var_RPT_OVERRIDES_ARCHIVE_Before_Count
			,NULL
			);

		-- Reteriving LowestRuleToRun
		var_LowestRuleToRun := COALESCE(dbo.getlowestruletorun(CAST(inet_server_addr() AS VARCHAR)), '5-PRD');

		-- Reteriving ArchiveDate from PPS_PARMS for PARM_TYP = 'RPT_INFO Archiving Date'
		SELECT DATE_VAL INTO Var_ArchiveDate  
		FROM dbo.PPS_PARMS
		WHERE PARM_TYP = 'RPT_INFO Archiving Date'
			AND ENV_LVL = var_LowestRuleToRun;

		-- Insert Old data from RPT_INFO to RPT_INFO_ARCHIVE
		INSERT INTO dbo.RPT_INFO_ARCHIVE(rpt_rcrd_id, rpt_id, rpt_type, rpt_sbmsn_id, cust_id, cust_rcrd_typ_cd, spnd_id, status_cd, rptblty_cd, home_id, dest_rcrd_id, smry_rcrd_ind, agg_flg, agg_typ_cd, agg_typ_lst_updt_dt, agg_val, app_mfr_id, app_mfr_nm, ctgry_pmt_id, chrty_ind, clin_trials_gov_id, cnsnt_cd, ctxt_info, pmt_typ_desc, nature_of_pmt, nature_of_pmt_oth, non_cvrd_rcp_enty_nm, num_pmts, submit_dt_orig, pmt_dly_ind, pmt_typ, phys_ownrshp_ind, pre_clin_ind, pri_prps_cd, pri_prps_oth_cd, pi_npi_nbr, pi_st_lic_nbr_1, pi_st_lic_nbr_2, pi_st_lic_nbr_3, pi_st_lic_nbr_4, pi_st_lic_nbr_5, pi_frst_nm, pi_mdl_nm, pi_lst_nm, pi_sfx_nm, pi_adrs_ln1, pi_adrs_ln2, pi_adrs_city, pi_adrs_st_cd, pi_adrs_prvnc, pi_adrs_pstl_cd, pi_adrs_intl_pstl_cd, pi_adrs_cntry, pi_spclty, pi_pri_typ_cd, pi_cvrd_rcp_ind, prod_dvc_nm_1, prod_dvc_nm_2, prod_dvc_nm_3, prod_dvc_nm_4, prod_dvc_nm_5, prod_indctr, prod_nm_1, prod_nm_2, prod_nm_3, prod_nm_4, prod_nm_5, prod_ndc_1, prod_ndc_2, prod_ndc_3, prod_ndc_4, prod_ndc_5, prod_typ_cd_1, prod_typ_cd_2, prod_typ_cd_3, prod_typ_cd_4, prod_typ_cd_5, rcp_altrnt_id, rcp_altrnt_id_typ_desc, rcp_npi_nbr, rcp_state_id, rcp_sln_1, rcp_sln_2, rcp_sln_3, rcp_sln_4, rcp_sln_5, rcp_full_nm, rcp_frst_nm, rcp_mdl_nm, rcp_lst_nm, rcp_scnd_lst_nm, rcp_ttl_desc, rcp_sfx_nm, rcp_adrs_ln_1, rcp_adrs_ln_2, rcp_city, rcp_st_cd, rcp_prov, rcp_pstl_cd, rcp_intl_pstl_cd, rcp_cntry, rcp_crdntl_txt, rcp_crdntl_oth_txt, rcp_email, rcp_sln_typ_cd, rcp_non_indv_nm, rcp_pri_typ, rcp_prfsn_desc, rcp_spclty, rcp_tch_nm, rcp_tch_tax_id, rcp_typ_cd, rcp_typ_oth_cd, rpt_amt_1, rpt_amt_2, rpt_amt_3, rpt_amt_4, rpt_amt_5, rpt_amt_6, rpt_amt_7, rpt_amt_8, rpt_amt_9, rpt_amt_10, rpt_rcrd_cnt, rpt_srt_ordr, rsch_info_lnk, spnd_amt, spnd_amt_eur, spnd_amt_out_crncy, spnd_amt_usd, expnd_ctgry, spnd_crncy_cd, spnd_crncy_cd_out, spnd_pd_dt, study_nm, tgt_col_nm, thrd_prty_eq_cr_ind, thrd_prty_name, thrd_prty_rcp_ind, trnsp_cnsnt_sts, trvl_city, trvl_cntry, trvl_st, hco_tax_id, cst_cntr, natnl_rgstr_nbr, hco_enterprise_nbr, afltd_hco_id, wrkng_on_behalf_of_hco, rcrd_create_dt, lst_updt_dt, home_id_seq_nbr, scnd_afltd_hco_id, rltd_prod_ind, cvrd_prod_ind_1, cvrd_prod_ind_2, cvrd_prod_ind_3, cvrd_prod_ind_4, cvrd_prod_ind_5, prod_ctgry_1, prod_ctgry_2, prod_ctgry_3, prod_ctgry_4, prod_ctgry_5, nature_of_pmt_st, scnd_prps_cd, scnd_prps_oth_cd, rcp_sln_issue_dt, rcp_sln_exprtn_dt, cntrct_cd, cntrct_rsn_txt, spnd_cls_1, spnd_cls_2, spnd_cls_3, st_rptbl_status, rpt_yr, trd_scrt_flg, rcrd_err_smry_txt, rcrd_wrng_smry_txt, cntrct_sig_dt, cntrct_strt_dt, cntrct_end_dt, mtg_dt, mtg_nm, mtg_orgnzr_nm, rpt_mtg_id, rcp_adrs_ln_3, rcp_adrs_ln_4, rcp_assoc_inst_nm, rcp_assoc_inst_city, rcp_assoc_inst_pstl_cd, org_actvty_desc, value_pd_dt, geography_desc, mtg_prtcpnt_id, rcp_altrnt_id_2, rcp_altrnt_id_typ_desc_2, rcp_prfsn_cd, rcp_ttl_cd, rcp_typ_desc, cntrct_cd_desc, rcp_extrnl_id, glbl_id, thrd_prty_typ, prod_id, smpl_qty, prod_alt_id, prod_alt_id_typ, trnsctn_typ, rpt_smpl_qty, st_rgstry_id, rcrd_typ_cd, crdntl_cd, rcp_altrnt_id_3, rcp_altrnt_id_typ_desc_3, compl_status, po_num, gt_comment, nature_of_pmt_desc, pd_dt, rcp_altrnt_id_typ_desc_4, rcp_altrnt_id_4, conv_info, pi_cvrd_rcp_typ, evnt_mthd_cd, evnt_typ_cd, evnt_drtn_mnts, prim_dev_iden_1, prim_dev_iden_2, prim_dev_iden_3, prim_dev_iden_4, prim_dev_iden_5, new_home_id, rcp_tch_ref, smpl_val, previously_deleted_payment_record_id, previously_deleted_indicator)
		SELECT ri.rpt_rcrd_id,ri.rpt_id,ri.rpt_type,ri.rpt_sbmsn_id,ri.cust_id,ri.cust_rcrd_typ_cd,ri.spnd_id,ri.status_cd,ri.rptblty_cd,ri.home_id,ri.dest_rcrd_id,ri.smry_rcrd_ind,ri.agg_flg,ri.agg_typ_cd,ri.agg_typ_lst_updt_dt,ri.agg_val,ri.app_mfr_id,ri.app_mfr_nm,ri.ctgry_pmt_id,ri.chrty_ind,ri.clin_trials_gov_id,ri.cnsnt_cd,ri.ctxt_info,ri.pmt_typ_desc,ri.nature_of_pmt,ri.nature_of_pmt_oth,ri.non_cvrd_rcp_enty_nm,ri.num_pmts,ri.submit_dt_orig,ri.pmt_dly_ind,ri.pmt_typ,ri.phys_ownrshp_ind,ri.pre_clin_ind,ri.pri_prps_cd,ri.pri_prps_oth_cd,ri.pi_npi_nbr,ri.pi_st_lic_nbr_1,ri.pi_st_lic_nbr_2,ri.pi_st_lic_nbr_3,ri.pi_st_lic_nbr_4,ri.pi_st_lic_nbr_5,ri.pi_frst_nm,ri.pi_mdl_nm,ri.pi_lst_nm,ri.pi_sfx_nm,ri.pi_adrs_ln1,ri.pi_adrs_ln2,ri.pi_adrs_city,ri.pi_adrs_st_cd,ri.pi_adrs_prvnc,ri.pi_adrs_pstl_cd,ri.pi_adrs_intl_pstl_cd,ri.pi_adrs_cntry,ri.pi_spclty,ri.pi_pri_typ_cd,ri.pi_cvrd_rcp_ind,ri.prod_dvc_nm_1,ri.prod_dvc_nm_2,ri.prod_dvc_nm_3,ri.prod_dvc_nm_4,ri.prod_dvc_nm_5,ri.prod_indctr,ri.prod_nm_1,ri.prod_nm_2,ri.prod_nm_3,ri.prod_nm_4,ri.prod_nm_5,ri.prod_ndc_1,ri.prod_ndc_2,ri.prod_ndc_3,ri.prod_ndc_4,ri.prod_ndc_5,ri.prod_typ_cd_1,ri.prod_typ_cd_2,ri.prod_typ_cd_3,ri.prod_typ_cd_4,ri.prod_typ_cd_5,ri.rcp_altrnt_id,ri.rcp_altrnt_id_typ_desc,ri.rcp_npi_nbr,ri.rcp_state_id,ri.rcp_sln_1,ri.rcp_sln_2,ri.rcp_sln_3,ri.rcp_sln_4,ri.rcp_sln_5,ri.rcp_full_nm,ri.rcp_frst_nm,ri.rcp_mdl_nm,ri.rcp_lst_nm,ri.rcp_scnd_lst_nm,ri.rcp_ttl_desc,ri.rcp_sfx_nm,ri.rcp_adrs_ln_1,ri.rcp_adrs_ln_2,ri.rcp_city,ri.rcp_st_cd,ri.rcp_prov,ri.rcp_pstl_cd,ri.rcp_intl_pstl_cd,ri.rcp_cntry,ri.rcp_crdntl_txt,ri.rcp_crdntl_oth_txt,ri.rcp_email,ri.rcp_sln_typ_cd,ri.rcp_non_indv_nm,ri.rcp_pri_typ,ri.rcp_prfsn_desc,ri.rcp_spclty,ri.rcp_tch_nm,ri.rcp_tch_tax_id,ri.rcp_typ_cd,ri.rcp_typ_oth_cd,ri.rpt_amt_1,ri.rpt_amt_2,ri.rpt_amt_3,ri.rpt_amt_4,ri.rpt_amt_5,ri.rpt_amt_6,ri.rpt_amt_7,ri.rpt_amt_8,ri.rpt_amt_9,ri.rpt_amt_10,ri.rpt_rcrd_cnt,ri.rpt_srt_ordr,ri.rsch_info_lnk,ri.spnd_amt,ri.spnd_amt_eur,ri.spnd_amt_out_crncy,ri.spnd_amt_usd,ri.expnd_ctgry,ri.spnd_crncy_cd,ri.spnd_crncy_cd_out,ri.spnd_pd_dt,ri.study_nm,ri.tgt_col_nm,ri.thrd_prty_eq_cr_ind,ri.thrd_prty_name,ri.thrd_prty_rcp_ind,ri.trnsp_cnsnt_sts,ri.trvl_city,ri.trvl_cntry,ri.trvl_st,ri.hco_tax_id,ri.cst_cntr,ri.natnl_rgstr_nbr,ri.hco_enterprise_nbr,ri.afltd_hco_id,ri.wrkng_on_behalf_of_hco,ri.rcrd_create_dt,ri.lst_updt_dt,ri.home_id_seq_nbr,ri.scnd_afltd_hco_id,ri.rltd_prod_ind,ri.cvrd_prod_ind_1,ri.cvrd_prod_ind_2,ri.cvrd_prod_ind_3,ri.cvrd_prod_ind_4,ri.cvrd_prod_ind_5,ri.prod_ctgry_1,ri.prod_ctgry_2,ri.prod_ctgry_3,ri.prod_ctgry_4,ri.prod_ctgry_5,ri.nature_of_pmt_st,ri.scnd_prps_cd,ri.scnd_prps_oth_cd,ri.rcp_sln_issue_dt,ri.rcp_sln_exprtn_dt,ri.cntrct_cd,ri.cntrct_rsn_txt,ri.spnd_cls_1,ri.spnd_cls_2,ri.spnd_cls_3,ri.st_rptbl_status,ri.rpt_yr,ri.trd_scrt_flg,ri.rcrd_err_smry_txt,ri.rcrd_wrng_smry_txt,ri.cntrct_sig_dt,ri.cntrct_strt_dt,ri.cntrct_end_dt,ri.mtg_dt,ri.mtg_nm,ri.mtg_orgnzr_nm,ri.rpt_mtg_id,ri.rcp_adrs_ln_3,ri.rcp_adrs_ln_4,ri.rcp_assoc_inst_nm,ri.rcp_assoc_inst_city,ri.rcp_assoc_inst_pstl_cd,ri.org_actvty_desc,ri.value_pd_dt,ri.geography_desc,ri.mtg_prtcpnt_id,ri.rcp_altrnt_id_2,ri.rcp_altrnt_id_typ_desc_2,ri.rcp_prfsn_cd,ri.rcp_ttl_cd,ri.rcp_typ_desc,ri.cntrct_cd_desc,ri.rcp_extrnl_id,ri.glbl_id,ri.thrd_prty_typ,ri.prod_id,ri.smpl_qty,ri.prod_alt_id,ri.prod_alt_id_typ,ri.trnsctn_typ,ri.rpt_smpl_qty,ri.st_rgstry_id,ri.rcrd_typ_cd,ri.crdntl_cd,ri.rcp_altrnt_id_3,ri.rcp_altrnt_id_typ_desc_3,ri.compl_status,ri.po_num,ri.gt_comment,ri.nature_of_pmt_desc,ri.pd_dt,ri.rcp_altrnt_id_typ_desc_4,ri.rcp_altrnt_id_4,ri.conv_info,ri.pi_cvrd_rcp_typ,ri.evnt_mthd_cd,ri.evnt_typ_cd,ri.evnt_drtn_mnts,ri.prim_dev_iden_1,ri.prim_dev_iden_2,ri.prim_dev_iden_3,ri.prim_dev_iden_4,ri.prim_dev_iden_5,ri.new_home_id,ri.rcp_tch_ref,ri.smpl_val,ri.previously_deleted_payment_record_id,ri.previously_deleted_indicator

		FROM dbo.RPT_CNTRL rc
		INNER JOIN dbo.RPT_INFO ri ON rc.RPT_ID = ri.RPT_ID
		WHERE rc.RPT_END_DT <= Var_ArchiveDate
			AND rc.RFRSH_CNTL_CD = 'Suspend Report Processing';

		-- Inserting data from RPT_INFO to RPT_INFO_ARCHIVE having no entry in RPT_CNTRL
		INSERT INTO dbo.RPT_INFO_ARCHIVE(rpt_rcrd_id, rpt_id, rpt_type, rpt_sbmsn_id, cust_id, cust_rcrd_typ_cd, spnd_id, status_cd, rptblty_cd, home_id, dest_rcrd_id, smry_rcrd_ind, agg_flg, agg_typ_cd, agg_typ_lst_updt_dt, agg_val, app_mfr_id, app_mfr_nm, ctgry_pmt_id, chrty_ind, clin_trials_gov_id, cnsnt_cd, ctxt_info, pmt_typ_desc, nature_of_pmt, nature_of_pmt_oth, non_cvrd_rcp_enty_nm, num_pmts, submit_dt_orig, pmt_dly_ind, pmt_typ, phys_ownrshp_ind, pre_clin_ind, pri_prps_cd, pri_prps_oth_cd, pi_npi_nbr, pi_st_lic_nbr_1, pi_st_lic_nbr_2, pi_st_lic_nbr_3, pi_st_lic_nbr_4, pi_st_lic_nbr_5, pi_frst_nm, pi_mdl_nm, pi_lst_nm, pi_sfx_nm, pi_adrs_ln1, pi_adrs_ln2, pi_adrs_city, pi_adrs_st_cd, pi_adrs_prvnc, pi_adrs_pstl_cd, pi_adrs_intl_pstl_cd, pi_adrs_cntry, pi_spclty, pi_pri_typ_cd, pi_cvrd_rcp_ind, prod_dvc_nm_1, prod_dvc_nm_2, prod_dvc_nm_3, prod_dvc_nm_4, prod_dvc_nm_5, prod_indctr, prod_nm_1, prod_nm_2, prod_nm_3, prod_nm_4, prod_nm_5, prod_ndc_1, prod_ndc_2, prod_ndc_3, prod_ndc_4, prod_ndc_5, prod_typ_cd_1, prod_typ_cd_2, prod_typ_cd_3, prod_typ_cd_4, prod_typ_cd_5, rcp_altrnt_id, rcp_altrnt_id_typ_desc, rcp_npi_nbr, rcp_state_id, rcp_sln_1, rcp_sln_2, rcp_sln_3, rcp_sln_4, rcp_sln_5, rcp_full_nm, rcp_frst_nm, rcp_mdl_nm, rcp_lst_nm, rcp_scnd_lst_nm, rcp_ttl_desc, rcp_sfx_nm, rcp_adrs_ln_1, rcp_adrs_ln_2, rcp_city, rcp_st_cd, rcp_prov, rcp_pstl_cd, rcp_intl_pstl_cd, rcp_cntry, rcp_crdntl_txt, rcp_crdntl_oth_txt, rcp_email, rcp_sln_typ_cd, rcp_non_indv_nm, rcp_pri_typ, rcp_prfsn_desc, rcp_spclty, rcp_tch_nm, rcp_tch_tax_id, rcp_typ_cd, rcp_typ_oth_cd, rpt_amt_1, rpt_amt_2, rpt_amt_3, rpt_amt_4, rpt_amt_5, rpt_amt_6, rpt_amt_7, rpt_amt_8, rpt_amt_9, rpt_amt_10, rpt_rcrd_cnt, rpt_srt_ordr, rsch_info_lnk, spnd_amt, spnd_amt_eur, spnd_amt_out_crncy, spnd_amt_usd, expnd_ctgry, spnd_crncy_cd, spnd_crncy_cd_out, spnd_pd_dt, study_nm, tgt_col_nm, thrd_prty_eq_cr_ind, thrd_prty_name, thrd_prty_rcp_ind, trnsp_cnsnt_sts, trvl_city, trvl_cntry, trvl_st, hco_tax_id, cst_cntr, natnl_rgstr_nbr, hco_enterprise_nbr, afltd_hco_id, wrkng_on_behalf_of_hco, rcrd_create_dt, lst_updt_dt, home_id_seq_nbr, scnd_afltd_hco_id, rltd_prod_ind, cvrd_prod_ind_1, cvrd_prod_ind_2, cvrd_prod_ind_3, cvrd_prod_ind_4, cvrd_prod_ind_5, prod_ctgry_1, prod_ctgry_2, prod_ctgry_3, prod_ctgry_4, prod_ctgry_5, nature_of_pmt_st, scnd_prps_cd, scnd_prps_oth_cd, rcp_sln_issue_dt, rcp_sln_exprtn_dt, cntrct_cd, cntrct_rsn_txt, spnd_cls_1, spnd_cls_2, spnd_cls_3, st_rptbl_status, rpt_yr, trd_scrt_flg, rcrd_err_smry_txt, rcrd_wrng_smry_txt, cntrct_sig_dt, cntrct_strt_dt, cntrct_end_dt, mtg_dt, mtg_nm, mtg_orgnzr_nm, rpt_mtg_id, rcp_adrs_ln_3, rcp_adrs_ln_4, rcp_assoc_inst_nm, rcp_assoc_inst_city, rcp_assoc_inst_pstl_cd, org_actvty_desc, value_pd_dt, geography_desc, mtg_prtcpnt_id, rcp_altrnt_id_2, rcp_altrnt_id_typ_desc_2, rcp_prfsn_cd, rcp_ttl_cd, rcp_typ_desc, cntrct_cd_desc, rcp_extrnl_id, glbl_id, thrd_prty_typ, prod_id, smpl_qty, prod_alt_id, prod_alt_id_typ, trnsctn_typ, rpt_smpl_qty, st_rgstry_id, rcrd_typ_cd, crdntl_cd, rcp_altrnt_id_3, rcp_altrnt_id_typ_desc_3, compl_status, po_num, gt_comment, nature_of_pmt_desc, pd_dt, rcp_altrnt_id_typ_desc_4, rcp_altrnt_id_4, conv_info, pi_cvrd_rcp_typ, evnt_mthd_cd, evnt_typ_cd, evnt_drtn_mnts, prim_dev_iden_1, prim_dev_iden_2, prim_dev_iden_3, prim_dev_iden_4, prim_dev_iden_5, new_home_id, rcp_tch_ref, smpl_val, previously_deleted_payment_record_id, previously_deleted_indicator)
		SELECT ri.rpt_rcrd_id,ri.rpt_id,ri.rpt_type,ri.rpt_sbmsn_id,ri.cust_id,ri.cust_rcrd_typ_cd,ri.spnd_id,ri.status_cd,ri.rptblty_cd,ri.home_id,ri.dest_rcrd_id,ri.smry_rcrd_ind,ri.agg_flg,ri.agg_typ_cd,ri.agg_typ_lst_updt_dt,ri.agg_val,ri.app_mfr_id,ri.app_mfr_nm,ri.ctgry_pmt_id,ri.chrty_ind,ri.clin_trials_gov_id,ri.cnsnt_cd,ri.ctxt_info,ri.pmt_typ_desc,ri.nature_of_pmt,ri.nature_of_pmt_oth,ri.non_cvrd_rcp_enty_nm,ri.num_pmts,ri.submit_dt_orig,ri.pmt_dly_ind,ri.pmt_typ,ri.phys_ownrshp_ind,ri.pre_clin_ind,ri.pri_prps_cd,ri.pri_prps_oth_cd,ri.pi_npi_nbr,ri.pi_st_lic_nbr_1,ri.pi_st_lic_nbr_2,ri.pi_st_lic_nbr_3,ri.pi_st_lic_nbr_4,ri.pi_st_lic_nbr_5,ri.pi_frst_nm,ri.pi_mdl_nm,ri.pi_lst_nm,ri.pi_sfx_nm,ri.pi_adrs_ln1,ri.pi_adrs_ln2,ri.pi_adrs_city,ri.pi_adrs_st_cd,ri.pi_adrs_prvnc,ri.pi_adrs_pstl_cd,ri.pi_adrs_intl_pstl_cd,ri.pi_adrs_cntry,ri.pi_spclty,ri.pi_pri_typ_cd,ri.pi_cvrd_rcp_ind,ri.prod_dvc_nm_1,ri.prod_dvc_nm_2,ri.prod_dvc_nm_3,ri.prod_dvc_nm_4,ri.prod_dvc_nm_5,ri.prod_indctr,ri.prod_nm_1,ri.prod_nm_2,ri.prod_nm_3,ri.prod_nm_4,ri.prod_nm_5,ri.prod_ndc_1,ri.prod_ndc_2,ri.prod_ndc_3,ri.prod_ndc_4,ri.prod_ndc_5,ri.prod_typ_cd_1,ri.prod_typ_cd_2,ri.prod_typ_cd_3,ri.prod_typ_cd_4,ri.prod_typ_cd_5,ri.rcp_altrnt_id,ri.rcp_altrnt_id_typ_desc,ri.rcp_npi_nbr,ri.rcp_state_id,ri.rcp_sln_1,ri.rcp_sln_2,ri.rcp_sln_3,ri.rcp_sln_4,ri.rcp_sln_5,ri.rcp_full_nm,ri.rcp_frst_nm,ri.rcp_mdl_nm,ri.rcp_lst_nm,ri.rcp_scnd_lst_nm,ri.rcp_ttl_desc,ri.rcp_sfx_nm,ri.rcp_adrs_ln_1,ri.rcp_adrs_ln_2,ri.rcp_city,ri.rcp_st_cd,ri.rcp_prov,ri.rcp_pstl_cd,ri.rcp_intl_pstl_cd,ri.rcp_cntry,ri.rcp_crdntl_txt,ri.rcp_crdntl_oth_txt,ri.rcp_email,ri.rcp_sln_typ_cd,ri.rcp_non_indv_nm,ri.rcp_pri_typ,ri.rcp_prfsn_desc,ri.rcp_spclty,ri.rcp_tch_nm,ri.rcp_tch_tax_id,ri.rcp_typ_cd,ri.rcp_typ_oth_cd,ri.rpt_amt_1,ri.rpt_amt_2,ri.rpt_amt_3,ri.rpt_amt_4,ri.rpt_amt_5,ri.rpt_amt_6,ri.rpt_amt_7,ri.rpt_amt_8,ri.rpt_amt_9,ri.rpt_amt_10,ri.rpt_rcrd_cnt,ri.rpt_srt_ordr,ri.rsch_info_lnk,ri.spnd_amt,ri.spnd_amt_eur,ri.spnd_amt_out_crncy,ri.spnd_amt_usd,ri.expnd_ctgry,ri.spnd_crncy_cd,ri.spnd_crncy_cd_out,ri.spnd_pd_dt,ri.study_nm,ri.tgt_col_nm,ri.thrd_prty_eq_cr_ind,ri.thrd_prty_name,ri.thrd_prty_rcp_ind,ri.trnsp_cnsnt_sts,ri.trvl_city,ri.trvl_cntry,ri.trvl_st,ri.hco_tax_id,ri.cst_cntr,ri.natnl_rgstr_nbr,ri.hco_enterprise_nbr,ri.afltd_hco_id,ri.wrkng_on_behalf_of_hco,ri.rcrd_create_dt,ri.lst_updt_dt,ri.home_id_seq_nbr,ri.scnd_afltd_hco_id,ri.rltd_prod_ind,ri.cvrd_prod_ind_1,ri.cvrd_prod_ind_2,ri.cvrd_prod_ind_3,ri.cvrd_prod_ind_4,ri.cvrd_prod_ind_5,ri.prod_ctgry_1,ri.prod_ctgry_2,ri.prod_ctgry_3,ri.prod_ctgry_4,ri.prod_ctgry_5,ri.nature_of_pmt_st,ri.scnd_prps_cd,ri.scnd_prps_oth_cd,ri.rcp_sln_issue_dt,ri.rcp_sln_exprtn_dt,ri.cntrct_cd,ri.cntrct_rsn_txt,ri.spnd_cls_1,ri.spnd_cls_2,ri.spnd_cls_3,ri.st_rptbl_status,ri.rpt_yr,ri.trd_scrt_flg,ri.rcrd_err_smry_txt,ri.rcrd_wrng_smry_txt,ri.cntrct_sig_dt,ri.cntrct_strt_dt,ri.cntrct_end_dt,ri.mtg_dt,ri.mtg_nm,ri.mtg_orgnzr_nm,ri.rpt_mtg_id,ri.rcp_adrs_ln_3,ri.rcp_adrs_ln_4,ri.rcp_assoc_inst_nm,ri.rcp_assoc_inst_city,ri.rcp_assoc_inst_pstl_cd,ri.org_actvty_desc,ri.value_pd_dt,ri.geography_desc,ri.mtg_prtcpnt_id,ri.rcp_altrnt_id_2,ri.rcp_altrnt_id_typ_desc_2,ri.rcp_prfsn_cd,ri.rcp_ttl_cd,ri.rcp_typ_desc,ri.cntrct_cd_desc,ri.rcp_extrnl_id,ri.glbl_id,ri.thrd_prty_typ,ri.prod_id,ri.smpl_qty,ri.prod_alt_id,ri.prod_alt_id_typ,ri.trnsctn_typ,ri.rpt_smpl_qty,ri.st_rgstry_id,ri.rcrd_typ_cd,ri.crdntl_cd,ri.rcp_altrnt_id_3,ri.rcp_altrnt_id_typ_desc_3,ri.compl_status,ri.po_num,ri.gt_comment,ri.nature_of_pmt_desc,ri.pd_dt,ri.rcp_altrnt_id_typ_desc_4,ri.rcp_altrnt_id_4,ri.conv_info,ri.pi_cvrd_rcp_typ,ri.evnt_mthd_cd,ri.evnt_typ_cd,ri.evnt_drtn_mnts,ri.prim_dev_iden_1,ri.prim_dev_iden_2,ri.prim_dev_iden_3,ri.prim_dev_iden_4,ri.prim_dev_iden_5,ri.new_home_id,ri.rcp_tch_ref,ri.smpl_val,ri.previously_deleted_payment_record_id,ri.previously_deleted_indicator

		FROM dbo.RPT_INFO ri
		LEFT JOIN dbo.RPT_CNTRL rc ON ri.RPT_ID = rc.RPT_ID
		WHERE rc.RPT_ID IS NULL;
		
		-- Deleting Old data from RPT_INFO
		DELETE FROM dbo.RPT_INFO ri
				USING dbo.rpt_cntrl rc
				WHERE rc.RPT_ID = ri.RPT_ID
				  AND rc.RPT_END_DT <= Var_ArchiveDate
				  AND rc.RFRSH_CNTL_CD = 'Suspend Report Processing';

		-- Deleting data from RPT_INFO having no entry in RPT_CNTRL
		DELETE FROM dbo.RPT_INFO ri
				USING dbo.rpt_cntrl rc Where ri.RPT_ID = rc.RPT_ID
		and rc.RPT_ID IS NULL;

		-- Inserting Old data from RPT_OVERRIDES to RPT_OVERRIDES_ARCHIVE
		INSERT INTO dbo.RPT_OVERRIDES_ARCHIVE(rpt_rcrd_id, ovr_col_nm, null_flg, char_col_val, int_col_val, dcml_col_val, dt_tim_col_val, dt_col_val, ovr_status_cd, ovr_rsn_txt, ovr_rcrd_id, ovr_create_dt, ovr_requester_id, ovr_last_updt_dt, ovr_last_updt_usr, ovr_type, rpt_id, cust_id, ignore_error, rationale, notification_id, review_status)
		SELECT ro.rpt_rcrd_id,ro.ovr_col_nm,ro.null_flg,ro.char_col_val,ro.int_col_val,ro.dcml_col_val,ro.dt_tim_col_val,ro.dt_col_val,ro.ovr_status_cd,ro.ovr_rsn_txt,ro.ovr_rcrd_id,ro.ovr_create_dt,ro.ovr_requester_id,ro.ovr_last_updt_dt,ro.ovr_last_updt_usr,ro.ovr_type,ro.rpt_id,ro.cust_id,ro.ignore_error,ro.rationale,ro.notification_id,ro.review_status

		FROM dbo.RPT_OVERRIDES ro 
		INNER JOIN dbo.RPT_INFO_ARCHIVE ria 
		ON ro.RPT_RCRD_ID = ria.RPT_RCRD_ID;
		
		-- Deleting Old data from RPT_OVERRIDES
		DELETE FROM dbo.RPT_OVERRIDES ro 
		USING dbo.RPT_INFO_ARCHIVE ria 
		WHERE ro.RPT_RCRD_ID = ria.RPT_RCRD_ID;

		-- Updating RPT_CNTRL's ARCHIVE_STATUS to 'Archived by GTIT' for archived RPT_IDs
		UPDATE dbo.RPT_CNTRL
		SET ARCHIVE_STATUS = 'Archived by GTIT'
		WHERE RPT_END_DT <= Var_ArchiveDate
			AND RFRSH_CNTL_CD = 'Suspend Report Processing'
			AND COALESCE(ARCHIVE_STATUS, '') != 'Archived by GTIT';

		
		

		SELECT COUNT(1) INTO Var_RPT_INFO_After_Count
		FROM dbo.RPT_INFO;

		SELECT COUNT(1) INTO Var_RPT_INFO_ARCHIVE_After_Count
		FROM dbo.RPT_INFO_ARCHIVE;

		-- RPT_INFO and RPT_INFO_ARCHIVE after count
		INSERT INTO dbo.masterrunlog ( 		
			parentdesc 		
			,shortdesc 		
			,tablename 		
			,updatetime 		
			,database 		
			,addlinfo 		
			,processname 		
			,nbrrows 		
			,method 		
		)
		VALUES (
			'Achive RPT_INFO'
			,'Achive RPT_INFO'
			,'RPT_INFO_ARCHIVE'
			,current_timestamp
			,current_database()
			,'RPT_INFO_ARCHIVE After Count'
			,'dbo.ARCHIVE_RPT_INFO'
			,Var_RPT_INFO_ARCHIVE_After_Count
			,NULL
			);

		

		INSERT INTO dbo.masterrunlog ( 		
			parentdesc 		
			,shortdesc 		
			,tablename 		
			,updatetime 		
			,database 		
			,addlinfo 		
			,processname 		
			,nbrrows 		
			,method 		
		)
		VALUES (
			'Achive RPT_INFO'
			,'Achive RPT_INFO'
			,'RPT_INFO'
			,current_timestamp
			,current_database()
			,'RPT_INFO After Count'
			,'dbo.ARCHIVE_RPT_INFO'
			,Var_RPT_INFO_After_Count
			,NULL
			);

		

		SELECT COUNT(1) INTO Var_RPT_OVERRIDES_After_Count 
		FROM dbo.RPT_OVERRIDES;

		SELECT COUNT(1) INTO Var_RPT_OVERRIDES_ARCHIVE_After_Count
		FROM dbo.RPT_OVERRIDES_ARCHIVE;

		-- RPT_OVERRIDES and RPT_OVERRIDES_ARCHIVE after count
		INSERT INTO dbo.masterrunlog ( 		
			parentdesc 		
			,shortdesc 		
			,tablename 		
			,updatetime 		
			,database 		
			,addlinfo 		
			,processname 		
			,nbrrows 		
			,method 		
		)
		VALUES (
			'Achive RPT_INFO'
			,'Achive RPT_INFO'
			,'RPT_OVERRIDES_ARCHIVE'
			,current_timestamp
			,current_database()
			,'RPT_OVERRIDES_ARCHIVE After Count'
			,'dbo.ARCHIVE_RPT_INFO'
			,Var_RPT_OVERRIDES_ARCHIVE_After_Count
			,NULL
			);

	

		INSERT INTO dbo.masterrunlog ( 		
			parentdesc 		
			,shortdesc 		
			,tablename 		
			,updatetime 		
			,database 		
			,addlinfo 		
			,processname 		
			,nbrrows 		
			,method 		
		)
		VALUES (
			'Achive RPT_INFO'
			,'Achive RPT_INFO'
			,'RPT_OVERRIDES'
			,current_timestamp
			,current_database()
			,'RPT_OVERRIDES After Count'
			,'dbo.ARCHIVE_RPT_INFO'
			,Var_RPT_OVERRIDES_After_Count
			,NULL
			);

INSERT INTO dbo.masterrunlog ( 		
			parentdesc 		
			,shortdesc 		
			,tablename 		
			,updatetime 		
			,database 		
			,addlinfo 		
			,processname 		
			,nbrrows 		
			,method 		
		)
	VALUES (
		'Achive RPT_INFO'
		,'Achive RPT_INFO'
		,NULL
		,current_timestamp
		,current_database()
		,'Process Ended'
		,'dbo.ARCHIVE_RPT_INFO'
		,NULL
		,NULL
		);		

		
		
	

EXCEPTION
-- Catch any exceptions that may occur
        WHEN others THEN
		-- Rollback transaction in case of any failure
		ROLLBACK;
		 GET STACKED DIAGNOSTICS error_catch$ERROR_STATE = RETURNED_SQLSTATE,
                            error_catch$ERROR_MESSAGE = MESSAGE_TEXT;

		INSERT INTO dbo.masterrunlog ( 		
			parentdesc 		
			,shortdesc 		
			,tablename 		
			,updatetime 		
			,database 		
			,addlinfo 		
			,processname 		
			,nbrrows 		
			,method 		
		)
		VALUES (
			'Achive RPT_INFO'
			,'Achive RPT_INFO'
			,NULL
			,current_timestamp
			,current_database()
            ,CONCAT('ERROR :'
             , ' | Error Number = '
             , COALESCE (CAST (error_catch$ERROR_STATE as char varying), '')
             , ' | Error Desc = '
             , COALESCE (error_catch$ERROR_MESSAGE, ''))
            ,'dbo.ARCHIVE_RPT_INFO'
			,NULL
			,NULL
			);

		
	

	
END;
$BODY$;
ALTER PROCEDURE dbo.archive_rpt_info()
    OWNER TO pgadmin;
