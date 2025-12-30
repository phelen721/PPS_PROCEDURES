-- PROCEDURE: dbo.build_smpl_info_tbl(character varying)

-- DROP PROCEDURE IF EXISTS dbo.build_smpl_info_tbl(character varying);

CREATE OR REPLACE PROCEDURE dbo.build_smpl_info_tbl(
	IN par_inpt_rprtng_prd_strt character varying DEFAULT NULL::character varying)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    var_ROW_COUNT_BEFORE_LOAD NUMERIC(10, 0);
    var_ROW_COUNT_AFTER_LOAD NUMERIC(10, 0);
    var_LOAD_STATUS_CUST_ETL VARCHAR(50);
    var_LOAD_STATUS_SPND_ETL VARCHAR(50);
    var_LOAD_STATUS_MATERIAL_ETL VARCHAR(50);
    var_LowestRuleToRun VARCHAR(50) DEFAULT NULL;
    var_SampleCntry VARCHAR(50);
    sample_cntry_lst CURSOR FOR
    SELECT
        cd_fld_val
        FROM dbo.pps_code_values
        WHERE LOWER(cd_fld_nm) = LOWER('SMPL_CNTRY') AND LOWER(status_cd) = LOWER('ACTIVE')
        ORDER BY rcrd_key NULLS FIRST;
    error_catch$ERROR_NUMBER TEXT;
    error_catch$ERROR_SEVERITY TEXT;
    error_catch$ERROR_STATE TEXT;
    error_catch$ERROR_LINE TEXT;
    error_catch$ERROR_PROCEDURE TEXT;
    error_catch$ERROR_MESSAGE TEXT;
BEGIN

    var_ROW_COUNT_BEFORE_LOAD := NULL;
    var_ROW_COUNT_AFTER_LOAD := NULL;
    var_LOAD_STATUS_CUST_ETL := NULL;
    var_LOAD_STATUS_SPND_ETL := NULL;
    var_LOAD_STATUS_MATERIAL_ETL := NULL;

    var_SampleCntry := NULL;
    /* ================================================================================================================= */
    /* Process Name:  BUILD_SMPL_INFO_TBL */
    /* */
    /* Author:        Nishith Raval */
    /* */
    /* Purpose: */
    /* */
    /* Process Flow within this module: */
    /* Change Log */
    /* */
    /* Change Date    Person making change     CR Number		Description of Change */
    /* ----------------------------------------------------------------------------------------------- */
    /* 05-Feb-2020     Nishith Raval			 GTR-1495		Updated Stored proc for SMPL_QTY */
    /* 03-Apr-2020     Anand Somaiya           CHG1559355     Sprint 3 2020 (GTR-2014) */
    /* 18-May-2020	 Chandresh Chauhan		 CHG1588682   	Below code changes for SMPL_INFO table in Sprint 4 2020 */
    /* GTR-2228 Add logic for merged customers for non US reports */
    /* GTR-2072 Additional Field - SMPL_TRNSCTN_TYP_CD */
    /* GTR-2012 Remove logic with DBO.RPT_STATE_SMPL_PROD_DTL */
    /* GTR-1479 Additional Field - Product Name */
    /* GTR-1480 Additional Field - Product Group */
    /* GTR-1481 Additional Field - Company Name */
    /* 13-Oct-2020     Chandresh Chauhan       CHG1658100     Modified GCO_OWNER Views from _VW to _GT_VW Sprint 9 2020 (GTR-3071) */
    /* ================================================================================================================= */
	
    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES (NULL, 'Sample Load', 'SMPL_INFO', clock_timestamp(), current_database(), 'Process Started', 'dbo.BUILD_SMPL_INFO_TBL', CAST(NULL AS INTEGER), 'REPLACE');
    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES (NULL, 'Sample Load', 'SMPL_INFO', clock_timestamp(), current_database(), 'Check Customer/Spend/Material ETL Completion', 'dbo.BUILD_SMPL_INFO_TBL', CAST(NULL AS INTEGER), 'REPLACE');
    
	-- CALL dbo.verify_process_completion('Load Customer Datamart Tables', var_LOAD_STATUS_CUST_ETL);
    -- CALL dbo.verify_process_completion('Load Spend Datamart Tables', var_LOAD_STATUS_SPND_ETL);
    -- CALL dbo.verify_process_completion('Load Material Datamart Tables', var_LOAD_STATUS_MATERIAL_ETL);
	
	var_LOAD_STATUS_CUST_ETL := 'COMPLETE';
	var_LOAD_STATUS_SPND_ETL := 'COMPLETE';
	var_LOAD_STATUS_MATERIAL_ETL := 'COMPLETE';
	
    COMMIT;

    IF (var_LOAD_STATUS_CUST_ETL) = ('COMPLETE') AND (var_LOAD_STATUS_SPND_ETL) = ('COMPLETE') AND (var_LOAD_STATUS_MATERIAL_ETL) = ('COMPLETE') THEN
        BEGIN

            INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            VALUES (NULL, 'Sample Load', 'SMPL_INFO', clock_timestamp(), current_database(), 'Customer/Spend/Material ETL Completion Confirmed', 'dbo.BUILD_SMPL_INFO_TBL', CAST(NULL AS INTEGER), 'REPLACE');
            SELECT
                (SELECT
                    COUNT(1)
                    FROM dbo.smpl_info)
                INTO var_ROW_COUNT_BEFORE_LOAD;
            INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            VALUES (NULL, 'Sample Load', 'SMPL_INFO', clock_timestamp(), current_database(), 'Number of records in SMPL_INFO before load', 'dbo.BUILD_SMPL_INFO_TBL', var_ROW_COUNT_BEFORE_LOAD, 'REPLACE');

			TRUNCATE TABLE dbo.smpl_info;

				
			OPEN sample_cntry_lst;
				
			LOOP
            FETCH sample_cntry_lst INTO var_SampleCntry;
            EXIT WHEN NOT FOUND;
                
                IF ((var_SampleCntry) = ('US')) THEN
                    --CALL dbo.load_rpt_us_state_smpl_data(par_INPT_RPRTNG_PRD_STRT);
					RAISE Notice '%', 'US Procedure';
                ELSE
                    /* -------------Insert data ---------------------- */
                    INSERT INTO dbo.smpl_info (smpl_id, src_sys_cd, cntry_cd, evnt_id, prod_id, src_prod_id, cust_id, cust_rcrd_typ_cd, smpl_pd_dt, evnt_strt_dt, src_cmpny_cd, smpl_qty, spnd_glbl_id, rcp_frst_nm, rcp_mdl_nm, rcp_lst_nm, prd_prod_id, trackable_item, edctnl_mtrl_id, prc_typ_cd, prd_start_dt, prd_end_dt, prod_typ, prc_amt, edctnl_mtrl_ctgry_cd, prc_start_dt, prc_end_dt, orig_cust_id, smpl_trnsctn_typ_cd, prod_nm, grp_nm, cmpny_nm)
                    SELECT DISTINCT
                        smpls.smpl_id, smpls.src_sys_cd AS src_sys_cd, smpls.cntry_cd AS cntry_cd, smpls.evnt_id AS evnt_id, smpls.prod_id AS prod_id, smpls.src_prod_id AS src_prod_id, xref.cust_id AS cust_id, smpls.cust_rcrd_typ_cd AS cust_rcrd_typ_cd, smpls.smpl_pd_dt AS smpl_pd_dt, smpls.evnt_strt_dt AS evnt_strt_dt, smpls.src_cmpny_cd AS src_cmpny_cd, smpls.prod_qty AS smpl_qty, smpls.spnd_glbl_id AS spnd_glbl_id, p.first_nm AS rcp_frst_nm, p.mdl_nm AS rcp_mdl_nm, p.last_nm AS rcp_lst_nm, prd.prod_id AS prod_id, prd.trackable_item, prd.edctnl_mtrl_id, NULL AS prc_typ_cd, prd.start_dt, prd.end_dt, prd.prod_typ, CAST(NULL as numeric(15,2)) AS prc_amt, prd.edctnl_mtrl_ctgry_cd, cast(prd.start_dt as date), cast(prd.end_dt as date), smpls.cust_id AS orig_cust_id,
                        CASE
                            WHEN smpls.smpl_pd_dt >= '2020-01-01' THEN smpls.smpl_trnsctn_typ_cd
                            ELSE NULL
                        END AS smpl_trnsctn_typ_cd, mp.prod_nm AS prod_nm, pgn.prod_grp_nm AS grp_nm, mcp.cmpny_nm
                        FROM
                        /* -------------------------------------------------------------------------------------------- */
                        /* Sample drops by sales rep */
                        /* -------------------------------------------------------------------------------------------- */
                        (SELECT
                            (smpl_rep.src_sys_cd || '-' || smpl_rep.cntry_cd || '-' || smpl_rep.cntct_evnt_smpl_id || '-' || smpl_rep.prod_id) AS smpl_id, ace.src_sys_cd AS src_sys_cd, acce.cust_id AS cust_id, acce.cust_typ_cd AS cust_rcrd_typ_cd, smpl_rep.prod_qty AS smpl_qty, smpl_rep.src_prod_id AS src_prod_id, smpl_rep.prod_id AS prod_id, ace.evnt_strt_dt AS evnt_strt_dt, ace.cntct_evnt_id AS evnt_id, smpl_rep.prod_qty AS prod_qty, smpl_rep.smpl_dt AS smpl_pd_dt, ace.glbl_id AS spnd_glbl_id, smpl_rep.cntry_cd AS cntry_cd, smpl_rep.src_cmpny_cd AS src_cmpny_cd, smpl_rep.smpl_trnsctn_typ_cd AS smpl_trnsctn_typ_cd
                            FROM act_owner.act_cntct_evnt AS ace
                            INNER JOIN act_owner.act_cust_cntct_evnt AS acce
                                ON (ace.cntct_evnt_id) = (acce.cntct_evnt_id) AND (ace.cntry_cd) = (acce.cntry_cd) AND (ace.src_sys_cd) = (acce.src_sys_cd) AND (ace.src_cmpny_cd) = (acce.src_cmpny_cd)
                            INNER JOIN act_owner.act_cntct_evnt_smpl AS smpl_rep
                                ON (ace.cntct_evnt_id) = (smpl_rep.cntct_evnt_id) AND (ace.cntry_cd) = (smpl_rep.cntry_cd) AND (ace.src_sys_cd) = (smpl_rep.src_sys_cd) AND (ace.src_cmpny_cd) = (smpl_rep.src_cmpny_cd)
                            WHERE CAST (ace.evnt_strt_dt AS DATE) >= CAST (par_INPT_RPRTNG_PRD_STRT AS DATE) AND (smpl_rep.cntry_cd) = (var_SampleCntry) AND ((ace.sls_force_typ_cd) NOT IN (('HEP'), ('MEDICAL')) OR ace.sls_force_typ_cd IS NULL) AND (ace.cntct_typ_cd) IN (('Group Detail with Sample'), ('Detail with Sample'), ('DS'), ('Sample Only'), ('SO'), ('DTP')) AND (acce.cust_typ_cd) = ('HCP') AND (COALESCE(smpl_rep.smpl_trnsctn_typ_cd, '~~~')) <> ('DTP ORDER')) AS smpls
                        INNER JOIN
                        /* -----------------joining tables  ------ */
                        gco_owner.gco_party_xref_gt_vw AS xref
                            ON (smpls.cust_id) = (xref.orgnl_cust_id) AND (smpls.cust_rcrd_typ_cd) = (xref.orgnl_party_rcrd_typ_cd)
                        INNER JOIN gco_owner.gco_party_gt_vw AS p
                            ON (p.cust_id) = (xref.cust_id) AND (p.party_rcrd_typ_cd) = (xref.party_rcrd_typ_cd)
                        LEFT OUTER JOIN gco_owner.gco_party_altrnt_id_gt_vw AS paiv
                            ON ((paiv.cust_id) = (xref.cust_id) AND (paiv.party_rcrd_typ_cd) = (xref.party_rcrd_typ_cd))
                        LEFT OUTER JOIN mtm_ods_owner.mtm_gh_prod_vw AS prd
                            ON smpls.prod_id = CAST(prd.prod_id as varchar(20)) AND smpls.prod_qty != 0
                        INNER JOIN mtm_ods_owner.mtm_prod AS mp
                            ON smpls.prod_id = CAST(mp.prod_id as varchar(20))
                        LEFT OUTER JOIN (SELECT DISTINCT
                            grp_prod_tab.prod_id AS prod_id, pg.grp_nm AS prod_grp_nm
                            FROM mtm_ods_owner.mtm_prod_grp AS pg
                            INNER JOIN (SELECT
                                ppp.prod_child_id AS prod_id, prod_grp_prnt_id, end_dt, ROW_NUMBER() OVER (PARTITION BY prod_child_id ORDER BY end_dt DESC) AS seq
                                FROM mtm_ods_owner.mtm_prod_grp_to_prod AS ppp
                                WHERE end_dt >= par_INPT_RPRTNG_PRD_STRT::DATE) AS grp_prod_tab
                                ON grp_prod_tab.prod_grp_prnt_id = pg.prod_grp_id
                            WHERE seq = 1) AS pgn
                            ON smpls.prod_id = CAST(pgn.prod_id as varchar(20))
                        LEFT OUTER JOIN (SELECT DISTINCT
                            com_prod_tab.prod_id AS prod_id, mc.cmpny_nm AS cmpny_nm
                            FROM mtm_ods_owner.mtm_cmpny AS mc
                            INNER JOIN (SELECT
                                prod_id, cmpny_id, end_dt, ROW_NUMBER() OVER (PARTITION BY prod_id ORDER BY end_dt DESC) AS seq
                                FROM mtm_ods_owner.mtm_prod_cmpny
                                WHERE end_dt >= par_INPT_RPRTNG_PRD_STRT::DATE) AS com_prod_tab
                                ON (com_prod_tab.cmpny_id) = (mc.cmpny_id)
                            WHERE seq = 1) AS mcp
                            ON smpls.prod_id = CAST(mcp.prod_id as varchar(20));
                END IF;
				END LOOP;
        		CLOSE sample_cntry_lst;

            var_ROW_COUNT_AFTER_LOAD := (SELECT
                COUNT(1)
                FROM dbo.smpl_info);
				
            INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            VALUES (NULL, 'Sample Load', 'SMPL_INFO', clock_timestamp(), current_database(), 'Number of records in SMPL_INFO after Load', 'dbo.BUILD_SMPL_INFO_TBL', CAST (var_ROW_COUNT_AFTER_LOAD AS INTEGER), 'REPLACE');
            
			PERFORM pg_sleep(1);
            
			INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            VALUES (NULL, 'Sample Load', 'SMPL_INFO', clock_timestamp(), current_database(), 'Process Ended', 'dbo.BUILD_SMPL_INFO_TBL', CAST(NULL AS INTEGER), 'REPLACE');

            EXCEPTION
                WHEN OTHERS THEN
                    error_catch$ERROR_NUMBER := '0';
                    error_catch$ERROR_SEVERITY := '0';
                    error_catch$ERROR_LINE := '0';
                    error_catch$ERROR_PROCEDURE := 'BUILD_SMPL_INFO_TBL';
                    GET STACKED DIAGNOSTICS error_catch$ERROR_STATE = RETURNED_SQLSTATE,
                        error_catch$ERROR_MESSAGE = MESSAGE_TEXT;

                    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                    VALUES (NULL, 'Sample Load', 'SMPL_INFO', clock_timestamp(), current_database(), 'ERROR: | Error Number = ' || COALESCE(CAST (error_catch$ERROR_NUMBER AS VARCHAR(10)), '') || ' | Error Line = ' || COALESCE(CAST (error_catch$ERROR_LINE AS VARCHAR(10)), '') || ' | Error Message = ' || COALESCE(error_catch$ERROR_MESSAGE, ''), 'dbo.BUILD_SMPL_INFO_TBL', CAST(NULL AS INTEGER), 'REPLACE');
                    RETURN;
        END;
    ELSE
        INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
        VALUES (NULL, 'Sample Load', 'SMPL_INFO', clock_timestamp(), current_database(), 'Customer/Spend/Material ETL Completion Not Confirmed', 'dbo.BUILD_SMPL_INFO_TBL', CAST(NULL AS INTEGER), 'REPLACE');
    END IF;
END;
$BODY$;
ALTER PROCEDURE dbo.build_smpl_info_tbl(character varying)
    OWNER TO pgadmin;
