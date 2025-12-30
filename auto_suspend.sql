-- PROCEDURE: dbo.auto_suspend(character varying, character varying)

-- DROP PROCEDURE IF EXISTS dbo.auto_suspend(character varying, character varying);

CREATE OR REPLACE PROCEDURE dbo.auto_suspend(
	IN par_runallreports character varying DEFAULT NULL::character varying,
	IN par_parentprocess character varying DEFAULT NULL::character varying)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    var_EnableAutoSuspend VARCHAR(100) DEFAULT NULL;
    var_ShortDesc VARCHAR(100) DEFAULT NULL;
    var_EnvironmentLevel VARCHAR(100) DEFAULT NULL ='1-DEV';
    var_RecordCount INTEGER DEFAULT NULL;
    error_catch$ERROR_NUMBER TEXT;
    error_catch$ERROR_SEVERITY TEXT;
    error_catch$ERROR_STATE TEXT;
    error_catch$ERROR_LINE TEXT;
    error_catch$ERROR_PROCEDURE TEXT;
    error_catch$ERROR_MESSAGE TEXT;
    sql$rowcount BIGINT;
BEGIN
    /* ----=============================================================================================================================================== */
    /* Process Name:          Auto Suspend */
    /* */
    /* Author:                Clark D Wilson */
    /* */
    /* Purpose: */
    
    /*
    The "Auto Suspension" process identifies Report IDs that do not need to be run for the current Build Report run cycle.
                             Report IDs will only be considered for Auto Suspend if their refresh control code is set to either
                             'Lock with Consent Update' or 'Lock with No Automatic Adds or Updates'
    
    Data Flow:
                             The outer select simply selects appropiate records from RPT_CNTRL that have NOT been identified in the inner select
                             as requiring processing.
                             The Inner select uses 2 unioned selects to find all of the RPT_IDs that require processing
                             1. The first select gets all rpt_ids from report control that will not even be considered for auto suspension
                             2. The second select in the union joins to all tables that contain data necessary to determine if a record needs
                             to be processed then uses a series of tests via case statment in the where clause.
    
    Special Considerations:
                             Identifying Cust_Id changes is kinda tricky.
                             Some differences between SPND_INFO.Cust_ID between RPT_INFO.Cust_ID are acceptable.
                             For EFPIA report type the CUST_ID Update Rule sets customer ID = to the Affiliated HCO ID if
                             Working on behalf of = 'Y' If this has happened then SPND_INFO.Cust_ID would not equal RPT_INFO.Cust_ID
                             but it does not require report processing
                             Similarly if there is an active CUST_ID override then SPND_INFO.Cust_ID would not equal RPT_INFO.Cust_ID
                             but it does not require report processing
    */
    /* */
    /* */
    /* Change Log */
    /* */
    /* Change Date   Person making change       CR Number         Description of Change */
    /* -------------------------------------------------------------------------------------------------------------------------------------------- */
    /* 02-May-2017   Clark D Wilson             CHG1085942        Initial Development */
    /* 21-Jun-2017   Hanika Singh               CHG1085942        Updated code to handle NULL values for parameters @EnableAutoSuspend & @RunAllReports */
    /* (defect# 780) */
    /* 26-Jun-2017   Rahul Thakur				  CHG1085942		Added new condition to check for any valid report submissions in the RPT_SUBMSN table */
    /* 08-Sep-2017   Rahul Thakur			      CHG1152080        Improved procedure run time by using existence checks rather than joins to evaluate */
    /* the new condition added by Rahul above.  Also modified Short Description value in */
    /* MasterRunLog entries to differentiate entries when procedured is called to "reset" */
    /* run flags to "Y". */
    /* Used temporary table to store RPT_IDs and to update RUN_FLG for better performance. */
    /* Updated code to include the addition of one day to current date in the comparison, */
    /* the requested generation date is on or before the current date + one day. */
    /* 19-Feb-2019  Anand Somaiya				  CHG1382493		Replace a code with a "dbo.GetLowestRuleToRun" to get an Environment Level */
    /* 13-May-2021  Chandresh Chauhan			  CHG1749829		Add delay of 5 Seconds After Auto Suspend - Reset all Report RUN_FLGs to 'Y' */
	/* 21-JAN-2023   Kiran RJ                     Postgres Migration */    
    /* Process Started Entry in Masterrunlog (GTR-1692 Sprint 4 2021) */
    /* =============================================================================================================================================== */
    
    
	
    SELECT
        text_val
        INTO var_EnableAutoSuspend
        FROM dbo.pps_parms
        WHERE LOWER(parm_typ) = LOWER('Enable_Auto_Suspend') AND LOWER(env_lvl) = LOWER(var_EnvironmentLevel);

    IF LOWER(par_RunAllReports) = LOWER('Y') THEN
        var_ShortDesc := 'Auto Suspend - Reset all Report RUN_FLGs to ''Y''';
    ELSE
        IF LOWER(COALESCE(var_EnableAutoSuspend, 'N')) != LOWER('Y') THEN
            var_ShortDesc := 'Auto Suspend - Disabled in this environment';
        ELSE
            var_ShortDesc := 'Auto Suspend';
        END IF;
    END IF;
    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES (par_ParentProcess, var_ShortDesc, 'RPT_CNTRL', clock_timestamp(), current_database(), 'Process Started', 'ACT_OWNER.AUTO_SUSPEND', NULL, NULL);
    PERFORM aws_sqlserver_ext.waitfor_delay('00:00:05');

    BEGIN
        IF LOWER(COALESCE(var_EnableAutoSuspend, 'N')) != LOWER('Y') OR LOWER(par_RunAllReports) = LOWER('Y') THEN
            UPDATE dbo.rpt_cntrl
            SET run_flg = 'Y'
                WHERE LOWER(run_flg) != LOWER('Y');
            GET DIAGNOSTICS var_RecordCount = ROW_COUNT;
            
            INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            VALUES (par_ParentProcess, var_ShortDesc, 'RPT_CNTRL', clock_timestamp(), current_database(), 'Run Flag is set to ''Y'' for all Reports', 'ACT_OWNER.AUTO_SUSPEND', var_RecordCount, NULL);
        END IF;
		DROP TABLE IF EXISTS auto_suspend_temp$auto_suspend;
        CREATE TEMPORARY TABLE auto_suspend_temp$auto_suspend
        (rpt_id VARCHAR(50));

        IF LOWER(var_EnableAutoSuspend) = LOWER('Y') AND LOWER(COALESCE(par_RunAllReports, 'N')) != LOWER('Y') THEN
            INSERT INTO auto_suspend_temp$auto_suspend
            SELECT
                rpt_id
                FROM dbo.rpt_cntrl AS rc1
                WHERE LOWER(rc1.rfrsh_cntl_cd) NOT IN (LOWER('Lock with Consent Update'), LOWER('Lock with No Automatic Adds or Updates'))
            UNION
            SELECT DISTINCT
                ri.rpt_id
                FROM dbo.rpt_info AS ri
                INNER JOIN dbo.rpt_cntrl AS rc
                    ON LOWER(rc.rpt_id) = LOWER(ri.rpt_id)
                LEFT OUTER JOIN dbo.spnd_info AS si
                    ON LOWER(si.spnd_id) = LOWER(ri.spnd_id)
                LEFT OUTER JOIN dbo.cust_genl_info AS cgi
                    ON LOWER(cgi.cust_id) = LOWER(ri.cust_id) AND LOWER(cgi.rcrd_typ_cd) = LOWER(ri.cust_rcrd_typ_cd)
                LEFT OUTER JOIN dbo.rpt_overrides AS ro_rcrd
                    ON LOWER(ro_rcrd.rpt_rcrd_id) = LOWER(ri.rpt_rcrd_id) AND LOWER(ro_rcrd.ovr_type) = LOWER('Report Record')
                LEFT OUTER JOIN dbo.rpt_overrides AS ro_cust
                    ON LOWER(ro_cust.rpt_id) = LOWER(ri.rpt_id) AND LOWER(ro_cust.cust_id) = LOWER(ri.cust_id) AND LOWER(ro_cust.ovr_type) = LOWER('Report Customer')
                LEFT OUTER JOIN dbo.rpt_rcrd_add_rqsts AS rrar
                    ON LOWER(rrar.rpt_id) = LOWER(ri.rpt_id) AND LOWER(rrar.spnd_id) = LOWER(ri.spnd_id)
                LEFT OUTER JOIN dbo.rpt_rcrd_updt_rqsts AS rrur
                    ON LOWER(rrur.rpt_rcrd_id) = LOWER(ri.rpt_rcrd_id)
                LEFT OUTER JOIN dbo.rpt_crncy_cnvrsn AS rcc
                    ON LOWER(ri.spnd_crncy_cd_out) = LOWER(rcc.crncy_cd) AND ri.spnd_pd_dt > rcc.effctv_strt_dt AND ri.spnd_pd_dt <= rcc.effctv_end_dt
                LEFT OUTER JOIN dbo.rpt_efpia_agg_types AS reat
                    ON LOWER(reat.cntry_cd) = LOWER(rc.rpt_cntry_cd)
                WHERE LOWER(rc.rfrsh_cntl_cd) IN (LOWER('Lock with Consent Update'), LOWER('Lock with No Automatic Adds or Updates')) AND NOT EXISTS (SELECT
                    1
                    FROM dbo.rpt_overrides AS ro_in
                    WHERE LOWER(ro_in.rpt_rcrd_id) = LOWER(ro_rcrd.rpt_rcrd_id) AND LOWER(ro_in.ovr_col_nm) = LOWER(ro_rcrd.ovr_col_nm) AND ro_in.ovr_rcrd_id > ro_rcrd.ovr_rcrd_id) AND NOT EXISTS (SELECT
                    1
                    FROM dbo.rpt_efpia_agg_types AS reat_in
                    WHERE LOWER(reat_in.cntry_cd) = LOWER(reat.cntry_cd) AND reat_in.last_updt_dt > reat.last_updt_dt) AND
                CASE
                    WHEN EXISTS (SELECT
                        1
                        FROM dbo.rpt_submsn AS rsrq
                        WHERE LOWER(rsrq.rpt_id) = LOWER(ri.rpt_id) AND LOWER(rsrq.rpt_sbmsn_status_cd) = LOWER('Requested') AND rsrq.rpt_sbmsn_rqstd_gen_dt <= clock_timestamp() + interval '24 hours') THEN 'Pending Report Submission with status ''Requested'' Detected'
                    WHEN EXISTS (SELECT
                        1
                        FROM dbo.rpt_submsn AS rscn
                        WHERE LOWER(rscn.rpt_id) = LOWER(ri.rpt_id) AND LOWER(rscn.rpt_sbmsn_status_cd) = LOWER('Cancel-Requested') AND rscn.last_updt_dt > rc.lst_rfrsh_dt) THEN 'Pending Report Submission with status ''Cancel-Requested'' Detected'
                    WHEN reat.last_updt_dt > rc.lst_rfrsh_dt THEN 'Pending EFPIA AGG TYPE Change'
                    WHEN rcc.last_updt_dt > rc.lst_rfrsh_dt THEN 'Pending Currency Rate Change'
                    WHEN LOWER(ro_rcrd.ovr_status_cd) = LOWER('Approved') AND ro_rcrd.ovr_last_updt_dt > rc.lst_rfrsh_dt THEN 'Pending Record Override Detected'
                    WHEN LOWER(ro_cust.ovr_status_cd) = LOWER('Approved') AND ro_cust.ovr_last_updt_dt > rc.lst_rfrsh_dt THEN 'Pending Customer Override Detected'
                    WHEN LOWER(rrar.add_rqst_status_cd) = LOWER('Approved') THEN 'Pending Report Add Request Detected'
                    WHEN LOWER(rrur.updt_rqst_status_cd) = LOWER('Approved') THEN 'Pending Report Update Request Detected'
                    WHEN LOWER(rc.rfrsh_cntl_cd) = LOWER('Lock with Consent Update') AND LOWER(COALESCE(ri.smry_rcrd_ind, 'N')) != LOWER('Y') AND LOWER(COALESCE(cgi.trnsp_cnsnt_sts, 'Customer-Not-Found')) != LOWER(COALESCE(ri.trnsp_cnsnt_sts, 'Customer-Not-Found')) THEN 'TRNSP_CNSNT_STS change'
                    WHEN LOWER(rc.rfrsh_cntl_cd) = LOWER('Lock with Consent Update') AND LOWER(COALESCE(ri.smry_rcrd_ind, 'N')) != LOWER('Y') AND LOWER(COALESCE(ri.cust_id, '```')) != LOWER(COALESCE(CASE
                        WHEN LOWER(ro_rcrd.ovr_col_nm) = LOWER('CUST_ID') AND LOWER(ro_rcrd.ovr_status_cd) = LOWER('Approved') THEN COALESCE(ro_rcrd.char_col_val, '```')
                        WHEN LOWER(ro_rcrd.ovr_col_nm) != LOWER('CUST_ID') AND LOWER(ro_rcrd.ovr_status_cd) = LOWER('Approved') THEN COALESCE(ri.cust_id, '```')
                    END, ri.afltd_hco_id, si.cust_id, ri.cust_id, '```')) THEN 'CUST_ID change'
                    ELSE 'No need to process record'
                END != 'No need to process record';
            UPDATE dbo.rpt_cntrl
            SET run_flg = 'N'
                WHERE rpt_id NOT IN (SELECT
                    rpt_id
                    FROM auto_suspend_temp$auto_suspend);
            GET DIAGNOSTICS var_RecordCount = ROW_COUNT;
            
            INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            VALUES (par_ParentProcess, var_ShortDesc, 'RPT_CNTRL', clock_timestamp(), current_database(), 'Run Flag is set to ''N'' for all reports that do not need to run.', 'ACT_OWNER.AUTO_SUSPEND', var_RecordCount, NULL);
        END IF;
        EXCEPTION
            WHEN OTHERS THEN
                error_catch$ERROR_NUMBER := '0';
                error_catch$ERROR_SEVERITY := '0';
                error_catch$ERROR_LINE := '0';
                error_catch$ERROR_PROCEDURE := 'AUTO_SUSPEND';
                GET STACKED DIAGNOSTICS error_catch$ERROR_STATE = RETURNED_SQLSTATE,
                    error_catch$ERROR_MESSAGE = MESSAGE_TEXT;
                
                       
               
                UPDATE dbo.rpt_cntrl
                SET run_flg = 'Y'
                    WHERE LOWER(run_flg) != LOWER('Y');
                INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                VALUES (par_ParentProcess, var_ShortDesc, 'RPT_CNTRL', clock_timestamp(), current_database(), 'ERROR: ' || ' | Error Number = ' || COALESCE(CAST (error_catch$ERROR_NUMBER AS VARCHAR(10)), '') || ' | Error Line = ' || COALESCE(CAST (error_catch$ERROR_LINE AS VARCHAR(10)), '') || ' | Error Message = ' || COALESCE(error_catch$ERROR_MESSAGE, '') || ' Run Flag is set back to ''Y'' for all Reports', 'ACT_OWNER.AUTO_SUSPEND', NULL, NULL);
                DROP TABLE IF EXISTS auto_suspend_temp$auto_suspend;
                RETURN;
    END;
    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES (par_ParentProcess, var_ShortDesc, 'RPT_CNTRL', clock_timestamp(), current_database(), 'Process Ended', 'ACT_OWNER.AUTO_SUSPEND', NULL, NULL);
END;
$BODY$;
ALTER PROCEDURE dbo.auto_suspend(character varying, character varying)
    OWNER TO pgadmin;
