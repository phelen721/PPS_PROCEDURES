-- PROCEDURE: dbo.sync_sbmsn_cntrl()

-- DROP PROCEDURE IF EXISTS dbo.sync_sbmsn_cntrl();

CREATE OR REPLACE PROCEDURE dbo.sync_sbmsn_cntrl(
	)
LANGUAGE 'plpgsql'
AS $BODY$
BEGIN
Truncate table dbo.rpt_submsn;
Truncate table dbo.rpt_cntrl;

INSERT INTO dbo.rpt_submsn  (
    rpt_sbmsn_id, rpt_sbmsn_status_cd, rpt_sbmsn_typ_cd, rpt_id, ext_nm,
    rpt_sbmsn_desc, file_config_cd, rpt_sbmsn_rsn_cd, rpt_sbmsn_rqstd_gen_dt,
    rpt_sbmsn_actl_gen_dt, rpt_sbmsn_aprvd_to_pub_dt, rpt_sbmsn_aprvd_to_pub_usr_id,
    rpt_sbmsn_dlvrd_dt, delete_sbmsn_removals_flg, rpt_sbmsn_gen_file_nm, rpt_sbmsn_file_ind,
    rcrds_sbmtd_cnt, rcrds_rejected_cnt, dest_file_id, submit_enty_id, submit_enty_nm,
    cnsldtd_rpt_ind, last_updt_dt, last_updt_usr, rcrd_crtd_dt, rcrd_crtd_usr, 
	rationale
)  OVERRIDING SYSTEM VALUE
SELECT 
    "RPT_SBMSN_ID", "RPT_SBMSN_STATUS_CD", "RPT_SBMSN_TYP_CD",
	"RPT_ID", "EXT_NM", "RPT_SBMSN_DESC", "FILE_CONFIG_CD",
	"RPT_SBMSN_RSN_CD", "RPT_SBMSN_RQSTD_GEN_DT", "RPT_SBMSN_ACTL_GEN_DT", 
	"RPT_SBMSN_APRVD_TO_PUB_DT", "RPT_SBMSN_APRVD_TO_PUB_USR_ID",
	"RPT_SBMSN_DLVRD_DT", "DELETE_SBMSN_REMOVALS_FLG", "RPT_SBMSN_GEN_FILE_NM",
	"RPT_SBMSN_FILE_IND", "RCRDS_SBMTD_CNT", "RCRDS_REJECTED_CNT", "DEST_FILE_ID",
	"SUBMIT_ENTY_ID", "SUBMIT_ENTY_NM", "CNSLDTD_RPT_IND", "LAST_UPDT_DT",
	"LAST_UPDT_USR", "RCRD_CRTD_DT", "RCRD_CRTD_USR", "RATIONALE"
FROM dbo."RPT_SUBMSN";

insert into dbo.rpt_cntrl (rpt_id, rpt_type, rpt_cntry_cd, 
						   rfrsh_cntl_cd, rpt_strt_dt, rpt_end_dt, min_unit_spnd, 
						   min_tot_spnd, rpt_crncy_cd, scndry_rpt_ordr_cols, 
						   cnsnt_chng_prcsng_days, file_sbmsn_freq_days, 
						   file_config_cd_1, file_config_cd_2, file_config_cd_3, 
						   last_updt_dt, last_updt_usr, lst_rfrsh_dt, rcrd_key, 
						   rpt_language, rpt_dt_format_cd, rpt_dcml_format_cd, auto_apprv_flg, file_dlvry_ntfctn_flg, run_flg, sec_min_unit_spnd, rpt_state_cd, rationale, archive_status
) overriding system value 
Select "RPT_ID", "RPT_TYPE", "RPT_CNTRY_CD", "RFRSH_CNTL_CD",
"RPT_STRT_DT", "RPT_END_DT", "MIN_UNIT_SPND", "MIN_TOT_SPND",
"RPT_CRNCY_CD", "SCNDRY_RPT_ORDR_COLS", "CNSNT_CHNG_PRCSNG_DAYS",
"FILE_SBMSN_FREQ_DAYS", "FILE_CONFIG_CD_1", "FILE_CONFIG_CD_2", "FILE_CONFIG_CD_3",
"LAST_UPDT_DT", "LAST_UPDT_USR", "LST_RFRSH_DT", 
"RCRD_KEY" , "RPT_LANGUAGE", "RPT_DT_FORMAT_CD", "RPT_DCML_FORMAT_CD", "AUTO_APPRV_FLG", "FILE_DLVRY_NTFCTN_FLG", "RUN_FLG", "SEC_MIN_UNIT_SPND", "RPT_STATE_CD", "RATIONALE", "ARCHIVE_STATUS"
 FROM dbo."RPT_CNTRL";

END; 
$BODY$;
ALTER PROCEDURE dbo.sync_sbmsn_cntrl()
    OWNER TO pgadmin;
