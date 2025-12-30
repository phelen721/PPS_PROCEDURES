-- PROCEDURE: dbo.trial_info_load_proc()

-- DROP PROCEDURE IF EXISTS dbo.trial_info_load_proc();

CREATE OR REPLACE PROCEDURE dbo.trial_info_load_proc(
	)
LANGUAGE 'plpgsql'
AS $BODY$
BEGIN

UPDATE dbo.TRIAL_INFO 
SET 
	RCRD_STS_CD='Temp Inactive'
WHERE 
	RCRD_STS_CD='Active';

	
CREATE TEMP TABLE trial_info_pre_process AS
SELECT DISTINCT
        MTA.TRIAL_ALIAS_CODE AS MM_TRIAL_ALIAS,
		       CASE 
			WHEN MS.TRIAL_REGULATORY_CAT='PMS Non-Interventional PASS (Category 1)' OR MS.TRIAL_REGULATORY_CAT='PMS Non-Interventional (Category 2)' OR MS.TRIAL_REGULATORY_CAT='PMS Non-Interventional PASS-EU' THEN 'Non-Interventional'
			ELSE 'Interventional'
		END  AS MM_STUDY_TYP_CD,
		NULL AS MM_RTROSPCTV_STUDY_FLG,
		NULL as RPTBL_CST_CTR,
		NULL AS MM_STUDY_NAME,
        MTA.PROTOCOL_TITLE AS MM_LLY_PRTCL_TTL,
		'The amount reported represents either an aggregate of cash payments -e.g. clinical study services, reimbursements for expenses or pass-through costs- or an aggregate of in-kind value -e.g. supplies, equipment- provided by Lilly or by a third party vendor' AS MM_RSRCH_CTXT,		         
		 NULL as cl_trls_id, 
		 NULL as rsrch_link,
		
		now() as LAST_UPDT_DATE,
		'glue_job' as LAST_UPDT_USR,
		
		now() as RCRD_CREATE_DATE,
		'Active' as RCRD_STS_CD,
		'Uploaded via Inbound folder' as RATIONALE
		
FROM    dbo.MED_TRIAL_ALIAS MTA 
		LEFT OUTER JOIN dbo.MED_SAD MS
			ON MTA.TRIAL_ALIAS_CODE = MS.TRIAL_ALIAS_CODE
		WHERE EXISTS (SELECT 1 FROM dbo.SPND_INFO SI where SI.PRNT_TRIAL_ALIAS =  MTA.TRIAL_ALIAS_CODE);

DELETE FROM dbo.TRIAL_INFO  where trial_alias in (select MM_TRIAL_ALIAS from trial_info_pre_process);

INSERT INTO dbo.trial_info(
	trial_alias, study_typ_cd, rtrospctv_study_flg, rptbl_cst_ctr, study_name, lly_prtcl_ttl, rsrch_ctxt, cl_trls_id, rsrch_link, last_updt_dt, last_updt_usr, rcrd_crtd_dt, rcrd_sts_cd, rationale)
SELECT * from trial_info_pre_process;

Drop table trial_info_pre_process;
END;
$BODY$;
ALTER PROCEDURE dbo.trial_info_load_proc()
    OWNER TO pgadmin;
