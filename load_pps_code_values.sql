-- PROCEDURE: dbo.load_pps_code_values(character varying)

-- DROP PROCEDURE IF EXISTS dbo.load_pps_code_values(character varying);

CREATE OR REPLACE PROCEDURE dbo.load_pps_code_values(
	IN par_parentprocess character varying DEFAULT NULL::character varying)
LANGUAGE 'plpgsql'
AS $BODY$
/* =========================================================================================================================================== */
/* Process Name:  LOAD_PPS_CODE_VALUES */
/* */
/* Author:  Clark Wilson */
/* */
/* The PPS_CODE_VALUES table contains a list of valid values for each field where a pre-defined list */
/* of valid values is available.  Some of these valid value lists are maintained manually by the */
/* Global Transparency team.  However, some fields obtain valid value lists from trusted data sources */
/* such as Consolidated Customer and Consolidated Spend.  This procedure will extract the distinct values */
/* for select fields in these trusted sources and load them into PPS_CODE_VALUES. */
/* For each different cd_fld_nm loaded the following steps are followed: */
/* 1.  Set Status_CD to 'Inactive' on all existing records */
/* 2.  Set Status_CD to 'Active' on all existing records */
/* 2.  INSERT records for all newly found values */
/* */
/* Change Log */
/* */
/* Change Date   Person making change       CR Number         Description of Change */
/* ---------------------------------------------------------------------------------------------------------------------------------------- */
/* 22-Jan-2016   Clark Wilson               CHG0076005        Initial Development */
/* 19-Sep-2016	  Rahul Thakur				 CHG0982661		   Updated code field column LILLY_SPCLTY - Load LILLY_SPCLTY values from */
/* CUST_GENL_INFO(LLY_SPCLTY_CD) instead of GCO_OWNER.GCO_CNTRY_SPCLTY(SPCLTY_CD) */
/* Updated code field column OVR_COL_NM by adding extra fields within not IN clause */
/* 17-May-2017	  Hanika Singh	             CHG1085946		   Updated code to add additional source for ATT_ROL_TYP_CD values - */
/* SPND_INFO(CUST_EVNT_SEC_ROLE_TYP_CD)to the LOAD_PPS_CD_VALUES table */
/* 23-Jan-2023 Kiran RJ Postgres Migration*/
/* =========================================================================================================================================== */
DECLARE
    var_EndCntOut INTEGER  DEFAULT '0';
    var_StartCnt INTEGER DEFAULT '0';
    error_catch$ERROR_NUMBER TEXT;
    error_catch$ERROR_SEVERITY TEXT;
    error_catch$ERROR_STATE TEXT;
    error_catch$ERROR_LINE TEXT;
    error_catch$ERROR_PROCEDURE TEXT;
    error_catch$ERROR_MESSAGE TEXT;
BEGIN
    /* SET NOCOUNT ON added to prevent extra result sets from */
    /* interfering with SELECT statements. */
    var_StartCnt := (SELECT
        COUNT(*)
        FROM dbo.pps_code_values);
		
		
    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES (par_ParentProcess, 'Load PPS Code Values', 'PPS_CODE_VALUES', clock_timestamp(), current_database(), 'Process Started', 'ACT_OWNER.LOAD_PPS_CODE_VALUES', var_StartCnt, NULL);

    BEGIN
	
        /* Load EXT_FLG_CLMN_NM values from Sys.tables and sys.columns */
        UPDATE dbo.pps_code_values
        SET status_cd = 'Inactive'
            WHERE LOWER(cd_fld_nm) = LOWER('EXT_FLG_CLMN_NM');
			
        UPDATE dbo.pps_code_values
        SET status_cd = 'Active'
        FROM aws_sqlserver_ext.SYS_TABLES AS t2, aws_sqlserver_ext.SYS_COLUMNS AS c2
            WHERE t2.object_id = c2.object_id AND LOWER(c2.name) LIKE LOWER('EXT_FLG_%') AND LOWER(c2.name) NOT LIKE LOWER('EXT_FLG_%_HDG') AND  LOWER(t2.name) = LOWER('RPT_EXTRACT_FLDS') AND LOWER(cd_fld_nm) = LOWER('EXT_FLG_CLMN_NM') AND LOWER(cd_fld_val) = LOWER(c2.name);
       
		INSERT INTO dbo.pps_code_values (cd_fld_nm, cd_fld_val_ordr, cd_fld_val, status_cd)
        SELECT
            'EXT_FLG_CLMN_NM', CAST(SUBSTR(c2.name, 9, LENGTH(c2.name))as integer), c2.name, 'Active'
            FROM aws_sqlserver_ext.SYS_TABLES AS t2
            INNER JOIN aws_sqlserver_ext.SYS_COLUMNS AS c2
                ON t2.object_id = c2.object_id AND LOWER(c2.name) LIKE LOWER('EXT_FLG_%') AND LOWER(c2.name) NOT LIKE LOWER('EXT_FLG_%_HDG')
            WHERE LOWER(t2.name) = LOWER('RPT_EXTRACT_FLDS') AND NOT EXISTS (SELECT
                1
                FROM dbo.pps_code_values AS pcv_in
                WHERE LOWER(pcv_in.cd_fld_nm) = LOWER('EXT_FLG_CLMN_NM') AND pcv_in.cd_fld_val = c2.name);
        --RAISE NOTICE 'EXT_FLG_CLMN_NM';
		/* Load SPND_SRC_SYS_CD values from SPND_INFO */
        UPDATE dbo.pps_code_values
        SET status_cd = 'Inactive'
            WHERE LOWER(cd_fld_nm) = LOWER('SPND_SRC_SYS_CD');
			
        UPDATE dbo.pps_code_values
        SET status_cd = 'Active'
        FROM dbo.spnd_info
            WHERE spnd_src_sys_cd IS NOT NULL AND LOWER(cd_fld_nm) = LOWER('SPND_SRC_SYS_CD') AND LOWER(cd_fld_val) = LOWER(spnd_src_sys_cd);
		
        INSERT INTO dbo.pps_code_values (cd_fld_nm, cd_fld_val_ordr, cd_fld_val, status_cd)
        SELECT DISTINCT
            'SPND_SRC_SYS_CD', CAST(NULL as integer), spnd_src_sys_cd, 'Active'
            FROM dbo.spnd_info
            WHERE spnd_src_sys_cd IS NOT NULL AND NOT EXISTS (SELECT
                1
                FROM dbo.pps_code_values AS pcv_in
                WHERE LOWER(pcv_in.cd_fld_nm) = LOWER('SPND_SRC_SYS_CD') AND LOWER(pcv_in.cd_fld_val) = LOWER(spnd_src_sys_cd));
        --RAISE NOTICE 'SPND_SRC_SYS_CD';
		/* Load SPND_PRPS_CD values from SPND_INFO(SPND_PRPS_CD) */
        UPDATE dbo.pps_code_values
        SET status_cd = 'Inactive'
            WHERE LOWER(cd_fld_nm) = LOWER('SPND_PRPS_CD');
        UPDATE dbo.pps_code_values
        SET status_cd = 'Active'
        FROM dbo.spnd_info
            WHERE spnd_prps_cd IS NOT NULL AND LOWER(cd_fld_nm) = LOWER('SPND_PRPS_CD') AND (LOWER(cd_fld_val) = LOWER(spnd_prps_cd) OR LOWER(cd_fld_val) = LOWER(spnd_prps_cd || '-Tax'));
        INSERT INTO dbo.pps_code_values (cd_fld_nm, cd_fld_val_ordr, cd_fld_val, status_cd)
        SELECT DISTINCT
            'SPND_PRPS_CD', CAST(NULL as INTEGER), spnd_prps_cd, 'Active'
            FROM dbo.spnd_info
            WHERE spnd_prps_cd IS NOT NULL AND NOT EXISTS (SELECT
                1
                FROM dbo.pps_code_values AS pcv_in
                WHERE LOWER(pcv_in.cd_fld_nm) = LOWER('SPND_PRPS_CD') AND LOWER(pcv_in.cd_fld_val) = LOWER(spnd_prps_cd))
        UNION
        SELECT DISTINCT
            'SPND_PRPS_CD', CAST(NULL as INTEGER), CONCAT(spnd_prps_cd::TEXT, '-Tax'), 'Active'
            FROM dbo.spnd_info
            WHERE spnd_prps_cd IS NOT NULL AND LOWER(spnd_prps_cd) NOT LIKE LOWER('%-Tax') AND NOT EXISTS (SELECT
                1
                FROM dbo.pps_code_values AS pcv_in
                WHERE LOWER(pcv_in.cd_fld_nm) = LOWER('SPND_PRPS_CD') AND (LOWER(pcv_in.cd_fld_val) = LOWER(spnd_prps_cd) OR LOWER(cd_fld_val) = LOWER(spnd_prps_cd || '-Tax')));
        --RAISE NOTICE 'SPND_PRPS_CD';
		/* Load ATT_ROLE_TYP_CD values from SPND_INFO(CUST_EVNT_ROLE_TYP_CD), SPND_INFO(PRNT_CUST_EVNT_ROLE_TYP_CD), and SPND_INFO(CUST_EVNT_SEC_ROLE_TYP_CD) */
        UPDATE dbo.pps_code_values
        SET status_cd = 'Inactive'
            WHERE LOWER(cd_fld_nm) = LOWER('ATT_ROLE_TYP_CD');
        UPDATE dbo.pps_code_values
        SET status_cd = 'Active'
        FROM dbo.spnd_info
            WHERE (prnt_cust_evnt_role_typ_cd IS NOT NULL OR cust_evnt_role_typ_cd IS NOT NULL OR cust_evnt_sec_role_typ_cd IS NOT NULL) AND LOWER(cd_fld_nm) = LOWER('ATT_ROLE_TYP_CD') AND (LOWER(cd_fld_val) = LOWER(cust_evnt_role_typ_cd) OR LOWER(cd_fld_val) = LOWER(prnt_cust_evnt_role_typ_cd) OR LOWER(cd_fld_val) = LOWER(cust_evnt_sec_role_typ_cd));
        INSERT INTO dbo.pps_code_values (cd_fld_nm, cd_fld_val_ordr, cd_fld_val, status_cd)
        SELECT DISTINCT
            'ATT_ROLE_TYP_CD', CAST(NULL as INTEGER), cust_evnt_role_typ_cd, 'Active'
            FROM dbo.spnd_info
            WHERE cust_evnt_role_typ_cd IS NOT NULL AND NOT EXISTS (SELECT
                1
                FROM dbo.pps_code_values AS pcv_in
                WHERE LOWER(pcv_in.cd_fld_nm) = LOWER('ATT_ROLE_TYP_CD') AND LOWER(pcv_in.cd_fld_val) = LOWER(cust_evnt_role_typ_cd))
        UNION
        SELECT DISTINCT
            'ATT_ROLE_TYP_CD', CAST(NULL as INTEGER), prnt_cust_evnt_role_typ_cd, 'Active'
            FROM dbo.spnd_info
            WHERE prnt_cust_evnt_role_typ_cd IS NOT NULL AND NOT EXISTS (SELECT
                1
                FROM dbo.pps_code_values AS pcv_in
                WHERE LOWER(pcv_in.cd_fld_nm) = LOWER('ATT_ROLE_TYP_CD') AND LOWER(pcv_in.cd_fld_val) = LOWER(prnt_cust_evnt_role_typ_cd))
        UNION
        SELECT DISTINCT
            'ATT_ROLE_TYP_CD', CAST(NULL as INTEGER), cust_evnt_sec_role_typ_cd, 'Active'
            FROM dbo.spnd_info
            WHERE cust_evnt_sec_role_typ_cd IS NOT NULL AND NOT EXISTS (SELECT
                1
                FROM dbo.pps_code_values AS pcv_in
                WHERE LOWER(pcv_in.cd_fld_nm) = LOWER('ATT_ROLE_TYP_CD') AND LOWER(pcv_in.cd_fld_val) = LOWER(cust_evnt_sec_role_typ_cd));
         --RAISE NOTICE 'ATT_ROLE_TYP_CD';
		/* Load EVNT_TYP_CD values from SPND_INFO(EVNT_TYP_CD) */
        UPDATE dbo.pps_code_values
        SET status_cd = 'Inactive'
            WHERE LOWER(cd_fld_nm) = LOWER('EVNT_TYP_CD');
        UPDATE dbo.pps_code_values
        SET status_cd = 'Active'
        FROM dbo.spnd_info
            WHERE evnt_typ_cd IS NOT NULL AND LOWER(cd_fld_nm) = LOWER('EVNT_TYP_CD') AND LOWER(cd_fld_val) = LOWER(evnt_typ_cd);
        INSERT INTO dbo.pps_code_values (cd_fld_nm, cd_fld_val_ordr, cd_fld_val, status_cd)
        SELECT DISTINCT
            'EVNT_TYP_CD', CAST(NULL as INTEGER), evnt_typ_cd, 'Active'
            FROM dbo.spnd_info
            WHERE evnt_typ_cd IS NOT NULL AND NOT EXISTS (SELECT
                1
                FROM dbo.pps_code_values AS pcv_in
                WHERE LOWER(pcv_in.cd_fld_nm) = LOWER('EVNT_TYP_CD') AND LOWER(pcv_in.cd_fld_val) = LOWER(evnt_typ_cd));
        --RAISE NOTICE 'EVNT_TYP_CD';
		/* Load SPND_TYP_CD values from SPND_INFO(SPND_TYP_CD) */
        UPDATE dbo.pps_code_values
        SET status_cd = 'Inactive'
            WHERE LOWER(cd_fld_nm) = LOWER('SPND_TYP_CD');
        UPDATE dbo.pps_code_values
        SET status_cd = 'Active'
        FROM dbo.spnd_info
            WHERE spnd_typ_cd IS NOT NULL AND LOWER(cd_fld_nm) = LOWER('SPND_TYP_CD') AND LOWER(cd_fld_val) = LOWER(spnd_typ_cd);
        INSERT INTO dbo.pps_code_values (cd_fld_nm, cd_fld_val_ordr, cd_fld_val, status_cd)
        SELECT DISTINCT
            'SPND_TYP_CD', CAST(NULL as INTEGER), spnd_typ_cd, 'Active'
            FROM dbo.spnd_info
            WHERE spnd_typ_cd IS NOT NULL AND NOT EXISTS (SELECT
                1
                FROM dbo.pps_code_values AS pcv_in
                WHERE LOWER(pcv_in.cd_fld_nm) = LOWER('SPND_TYP_CD') AND LOWER(pcv_in.cd_fld_val) = LOWER(spnd_typ_cd));
        --RAISE NOTICE 'SPND_TYP_CD';
		/* Load EVNT_SUB_TYP_CD values from SPND_INFO(EVNT_SUB_TYP_CD) */
        UPDATE dbo.pps_code_values
        SET status_cd = 'Inactive'
            WHERE LOWER(cd_fld_nm) = LOWER('EVNT_SUB_TYP_CD');
        UPDATE dbo.pps_code_values
        SET status_cd = 'Active'
        FROM dbo.spnd_info
            WHERE evnt_sub_typ_cd IS NOT NULL AND LOWER(cd_fld_nm) = LOWER('EVNT_SUB_TYP_CD') AND LOWER(cd_fld_val) = LOWER(evnt_sub_typ_cd);
        INSERT INTO dbo.pps_code_values (cd_fld_nm, cd_fld_val_ordr, cd_fld_val, status_cd)
        SELECT DISTINCT
            'EVNT_SUB_TYP_CD', CAST(NULL as INTEGER), evnt_sub_typ_cd, 'Active'
            FROM dbo.spnd_info
            WHERE evnt_sub_typ_cd IS NOT NULL AND NOT EXISTS (SELECT
                1
                FROM dbo.pps_code_values AS pcv_in
                WHERE LOWER(pcv_in.cd_fld_nm) = LOWER('EVNT_SUB_TYP_CD') AND LOWER(pcv_in.cd_fld_val) = LOWER(evnt_sub_typ_cd));
        --RAISE NOTICE 'EVNT_SUB_TYP_CD';
		/* Load CLSFCTN_CD values from CUST_GENL_INFO(CLSFCTN_CD) */
        UPDATE dbo.pps_code_values
        SET status_cd = 'Inactive'
            WHERE LOWER(cd_fld_nm) = LOWER('CLSFCTN_CD');
        UPDATE dbo.pps_code_values
        SET status_cd = 'Active'
        FROM dbo.cust_genl_info
            WHERE clsfctn_cd IS NOT NULL AND LOWER(cd_fld_nm) = LOWER('CLSFCTN_CD') AND LOWER(cd_fld_val) = LOWER(clsfctn_cd);
        INSERT INTO dbo.pps_code_values (cd_fld_nm, cd_fld_val_ordr, cd_fld_val, status_cd)
        SELECT DISTINCT
            'CLSFCTN_CD', CAST(NULL as INTEGER), clsfctn_cd, 'Active'
            FROM dbo.cust_genl_info
            WHERE clsfctn_cd IS NOT NULL AND NOT EXISTS (SELECT
                1
                FROM dbo.pps_code_values AS pcv_in
                WHERE LOWER(pcv_in.cd_fld_nm) = LOWER('CLSFCTN_CD') AND LOWER(pcv_in.cd_fld_val) = LOWER(clsfctn_cd));
         --RAISE NOTICE 'CLSFCTN_CD';
		/* Load SUB_CLSFCTN_CD values from CUST_GENL_INFO(SUB_CLSFCTN_CD) */
        UPDATE dbo.pps_code_values
        SET status_cd = 'Inactive'
            WHERE LOWER(cd_fld_nm) = LOWER('SUB_CLSFCTN_CD');
        UPDATE dbo.pps_code_values
        SET status_cd = 'Active'
        FROM dbo.cust_genl_info
            WHERE sub_clsfctn_cd IS NOT NULL AND LOWER(cd_fld_nm) = LOWER('SUB_CLSFCTN_CD') AND LOWER(cd_fld_val) = LOWER(sub_clsfctn_cd);
        INSERT INTO dbo.pps_code_values (cd_fld_nm, cd_fld_val_ordr, cd_fld_val, status_cd)
        SELECT DISTINCT
            'SUB_CLSFCTN_CD', CAST(NULL as INTEGER), sub_clsfctn_cd, 'Active'
            FROM dbo.cust_genl_info
            WHERE sub_clsfctn_cd IS NOT NULL AND NOT EXISTS (SELECT
                1
                FROM dbo.pps_code_values AS pcv_in
                WHERE LOWER(pcv_in.cd_fld_nm) = LOWER('SUB_CLSFCTN_CD') AND LOWER(pcv_in.cd_fld_val) = LOWER(sub_clsfctn_cd));
        --Raise Notice 'SUB_CLSFCTN_CD';
		/* Load ST_CD values from CUST_GENL_INFO(ADRS_ST_CD) */
        UPDATE dbo.pps_code_values
        SET status_cd = 'Inactive'
            WHERE LOWER(cd_fld_nm) = LOWER('ST_CD');
        UPDATE dbo.pps_code_values
        SET status_cd = 'Active'
        FROM dbo.cust_genl_info
            WHERE adrs_st_cd IS NOT NULL AND LOWER(cd_fld_nm) = LOWER('ST_CD') AND LOWER(cd_fld_val) = LOWER(adrs_st_cd);
        INSERT INTO dbo.pps_code_values (cd_fld_nm, cd_fld_val_ordr, cd_fld_val, status_cd)
        SELECT DISTINCT
            'ST_CD', CAST(NULL as INTEGER), adrs_st_cd, 'Active'
            FROM dbo.cust_genl_info
            WHERE adrs_st_cd IS NOT NULL AND NOT EXISTS (SELECT
                1
                FROM dbo.pps_code_values AS pcv_in
                WHERE LOWER(pcv_in.cd_fld_nm) = LOWER('ST_CD') AND LOWER(pcv_in.cd_fld_val) = LOWER(st_cd));
         --Raise Notice 'ST_CD';
		 
		/* Load CNTRY_CD values from GCO_OWNER.GCO_CNTRY(CNTRY_CD) */
        UPDATE dbo.pps_code_values
        SET status_cd = 'Inactive'
            WHERE LOWER(cd_fld_nm) = LOWER('CNTRY_CD');
        UPDATE dbo.pps_code_values
        SET status_cd = 'Active'
        FROM dbo.gco_cntry cn
            WHERE cn.cntry_cd IS NOT NULL AND LOWER(cd_fld_nm) = LOWER('CNTRY_CD') AND LOWER(cd_fld_val) = LOWER(cntry_cd);
       
		
		INSERT INTO dbo.pps_code_values (cd_fld_nm, cd_fld_val_ordr, cd_fld_val, status_cd)
        SELECT DISTINCT
            'CNTRY_CD', CAST(NULL as INTEGER), cntry_cd, 'Active'
            FROM dbo.gco_cntry
            WHERE cntry_cd IS NOT NULL AND NOT EXISTS (SELECT
                1
                FROM dbo.pps_code_values AS pcv_in
                WHERE LOWER(pcv_in.cd_fld_nm) = LOWER('CNTRY_CD') AND LOWER(pcv_in.cd_fld_val) = LOWER(cntry_cd));
       --RAISE NOTICE 'CNTRY_CD';
	   /* Load CRNCY_CD values from RPT_CRNCY_CNVRSN(CRNCY_CD) */
        UPDATE dbo.pps_code_values
        SET status_cd = 'Inactive'
            WHERE LOWER(cd_fld_nm) = LOWER('CRNCY_CD');
        UPDATE dbo.pps_code_values
        SET status_cd = 'Active'
        FROM dbo.rpt_crncy_cnvrsn
            WHERE crncy_cd IS NOT NULL AND LOWER(cd_fld_nm) = LOWER('CRNCY_CD') AND LOWER(cd_fld_val) = LOWER(crncy_cd);
      
		INSERT INTO dbo.pps_code_values (cd_fld_nm, cd_fld_val_ordr, cd_fld_val, status_cd)
        SELECT DISTINCT
            'CRNCY_CD', CAST(NULL as INTEGER), crncy_cd, 'Active'
            FROM dbo.rpt_crncy_cnvrsn
            WHERE crncy_cd IS NOT NULL AND NOT EXISTS (SELECT
                1
                FROM dbo.pps_code_values AS pcv_in
                WHERE LOWER(pcv_in.cd_fld_nm) = LOWER('CRNCY_CD') AND LOWER(pcv_in.cd_fld_val) = LOWER(crncy_cd));
          --Raise Notice 'CRNCY_CD';
		/* Load LILLY_SPCLTY values from CUST_GENL_INFO(LLY_SPCLTY_CD) */
        UPDATE dbo.pps_code_values
        SET status_cd = 'Inactive'
            WHERE LOWER(cd_fld_nm) = LOWER('LILLY_SPCLTY');
        UPDATE dbo.pps_code_values
        SET status_cd = 'Active'
        FROM dbo.cust_genl_info
            WHERE LOWER(cntry_cd) = LOWER('US') AND lly_spclty_cd IS NOT NULL AND LOWER(cd_fld_nm) = LOWER('LILLY_SPCLTY') AND LOWER(cd_fld_val) = LOWER(lly_spclty_cd);
        INSERT INTO dbo.pps_code_values (cd_fld_nm, cd_fld_val_ordr, cd_fld_val, status_cd)
        SELECT DISTINCT
            'LILLY_SPCLTY', CAST(NULL as INTEGER), lly_spclty_cd, 'Active'
            FROM dbo.cust_genl_info
            WHERE LOWER(cntry_cd) = LOWER('US') AND lly_spclty_cd IS NOT NULL AND NOT EXISTS (SELECT
                1
                FROM dbo.pps_code_values AS pcv_in
                WHERE LOWER(pcv_in.cd_fld_nm) = LOWER('LILLY_SPCLTY') AND LOWER(pcv_in.cd_fld_val) = LOWER(lly_spclty_cd));
        --Raise Notice 'LILLY_SPCLTY';
		/* Load TGT_RPT_CLMN values from rpt_format_rules(rpt_clmn_hdg) */
        UPDATE dbo.pps_code_values
        SET status_cd = 'Inactive'
            WHERE LOWER(cd_fld_nm) = LOWER('TGT_RPT_CLMN');
        UPDATE dbo.pps_code_values
        SET status_cd = 'Active'
        FROM dbo.rpt_format_rules
            WHERE rpt_clmn_hdg IS NOT NULL AND LOWER(cd_fld_nm) = LOWER('TGT_RPT_CLMN') AND LOWER(cd_fld_val) = LOWER(rpt_clmn_hdg);
        INSERT INTO dbo.pps_code_values (cd_fld_nm, cd_fld_val_ordr, cd_fld_val, status_cd)
        SELECT
            'TGT_RPT_CLMN', CAST(NULL as INTEGER), rpt_clmn_hdg, 'Active'
            FROM dbo.rpt_format_rules
            WHERE rpt_clmn_hdg IS NOT NULL AND NOT EXISTS (SELECT
                1
                FROM dbo.pps_code_values AS pcv_in
                WHERE LOWER(pcv_in.cd_fld_nm) = LOWER('TGT_RPT_CLMN') AND LOWER(pcv_in.cd_fld_val) = LOWER(rpt_clmn_hdg));
        --RAISE NOTICE 'TGT_RPT_CLMN';
		/* Load OVR_COL_NM values from sys.tables INNER JOIN sys.columns(Columns.NAME) */
        UPDATE dbo.pps_code_values
        SET status_cd = 'Inactive'
            WHERE LOWER(cd_fld_nm) = LOWER('OVR_COL_NM');
				
        UPDATE dbo.pps_code_values 
        SET status_cd = 'Active'
        FROM aws_sqlserver_ext.SYS_TABLES AS t2, aws_sqlserver_ext.SYS_COLUMNS AS c2
            WHERE t2.object_id = c2.object_id AND t2.name = 'RPT_INFO' AND c2.name NOT IN ('RCRD_CREATE_DT', 'LST_UPDT_DT', 'SPND_ID', 'RPT_ID', 'RPT_TYPE', 'RPT_RCRD_ID', 'STATUS_CD', 'AGG_FLG', 'AGG_VAL', 'SPND_AMT_USD', 'SPND_AMT_EUR', 'SPND_CRNCY_CD_OUT', 'SPND_AMT_OUT_CRNCY', 'RPT_AMT_1', 'RPT_AMT_2', 'RPT_AMT_3', 'RPT_AMT_4', 'RPT_AMT_5', 'RPT_AMT_6', 'RPT_AMT_7', 'RPT_AMT_8', 'RPT_AMT_9', 'RPT_AMT_10') AND LOWER(cd_fld_nm) = LOWER('OVR_COL_NM') AND cd_fld_val = c2.name;
			
		
        INSERT INTO dbo.pps_code_values (cd_fld_nm, cd_fld_val_ordr, cd_fld_val, status_cd)
        SELECT
            'OVR_COL_NM', CAST(NULL as INTEGER), c2.name, 'Active'
            FROM aws_sqlserver_ext.SYS_TABLES AS t2
            INNER JOIN aws_sqlserver_ext.SYS_COLUMNS AS c2
                ON t2.object_id = c2.object_id
            WHERE t2.name = 'RPT_INFO' AND c2.name NOT IN ('RCRD_CREATE_DT', 'LST_UPDT_DT', 'SPND_ID', 'RPT_ID', 'RPT_TYPE', 'RPT_RCRD_ID', 'STATUS_CD', 'AGG_FLG', 'AGG_VAL', 'SPND_AMT_USD', 'SPND_AMT_EUR', 'SPND_CRNCY_CD_OUT', 'SPND_AMT_OUT_CRNCY', 'RPT_AMT_1', 'RPT_AMT_2', 'RPT_AMT_3', 'RPT_AMT_4', 'RPT_AMT_5', 'RPT_AMT_6', 'RPT_AMT_7', 'RPT_AMT_8', 'RPT_AMT_9', 'RPT_AMT_10') AND NOT EXISTS (SELECT
                1
                FROM dbo.pps_code_values AS pcv_in
                WHERE LOWER(pcv_in.cd_fld_nm) = LOWER('OVR_COL_NM') AND pcv_in.cd_fld_val = c2.name);
       --RAISE NOTICE 'OVR_COL_NM';
	   EXCEPTION
            WHEN OTHERS THEN
                error_catch$ERROR_NUMBER := '0';
                error_catch$ERROR_SEVERITY := '0';
                error_catch$ERROR_LINE := '0';
                error_catch$ERROR_PROCEDURE := 'LOAD_PPS_CODE_VALUES';
                GET STACKED DIAGNOSTICS error_catch$ERROR_STATE = RETURNED_SQLSTATE,
                    error_catch$ERROR_MESSAGE = MESSAGE_TEXT;
                INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                VALUES (par_ParentProcess, 'Load PPS Code Values', NULL, clock_timestamp(), current_database(), 'ERROR: ' || ' | Error Number = ' || COALESCE(CAST (error_catch$ERROR_NUMBER AS VARCHAR(10)), '') || ' | Error Line = ' || COALESCE(CAST (error_catch$ERROR_LINE AS VARCHAR(10)), '') || ' | Error Message = ' || COALESCE(error_catch$ERROR_MESSAGE, ''), 'ACT_OWNER.LOAD_PPS_CODE_VALUES', NULL, NULL);
                RETURN;
    END;
    var_EndCntOut := (SELECT
        COUNT(*)
        FROM dbo.pps_code_values);
    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES (par_ParentProcess, 'Load PPS Code Values', 'PPS_CODE_VALUES', clock_timestamp(), current_database(), 'Process Ended', 'ACT_OWNER.LOAD_PPS_CODE_VALUES', var_EndCntOut, NULL);
END;
$BODY$;
ALTER PROCEDURE dbo.load_pps_code_values(character varying)
    OWNER TO pgadmin;
