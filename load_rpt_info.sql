-- PROCEDURE: dbo.load_rpt_info(integer, character varying, character varying)

-- DROP PROCEDURE IF EXISTS dbo.load_rpt_info(integer, character varying, character varying);

CREATE OR REPLACE PROCEDURE dbo.load_rpt_info(
	IN par_debug integer DEFAULT NULL::integer,
	IN par_singlereportid character varying DEFAULT NULL::character varying,
	IN par_parentprocess character varying DEFAULT NULL::character varying)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    var_ReportID VARCHAR(50) DEFAULT NULL;
    var_ReportType VARCHAR(50) DEFAULT NULL;
    --var_StartDate VARCHAR(50) DEFAULT NULL;
    --var_EndDate VARCHAR(50) DEFAULT NULL;
	var_StartDate DATE DEFAULT NULL;
    var_EndDate DATE DEFAULT NULL;
    var_RptCntryCD VARCHAR(50) DEFAULT NULL;
    var_MinUnitSpnd NUMERIC(12, 2) DEFAULT NULL;
    var_MinTotSpnd NUMERIC(12, 2) DEFAULT NULL;
    var_RfrshCntlCD VARCHAR(50) DEFAULT NULL;
    var_ScndryRptOrdrCol VARCHAR(500) DEFAULT NULL;
    var_LstRfrshDate VARCHAR(50) DEFAULT NULL;
    var_LowestRuleToRun VARCHAR(50) DEFAULT '2-QA';
    var_RuleNumber INTEGER DEFAULT 0;
    var_IS_SMPL VARCHAR(50) DEFAULT NULL;
    var_InclusionCriteria TEXT;
    var_SQLSpendLoadString TEXT;
	 var_SQLSpendLoadString1 TEXT;
    var_SQLAggLoadString TEXT;
    var_LoadUpdateRequestSQL TEXT;
    var_ParmDefinition TEXT;
    var_AddRqstStatusSQLString TEXT;
    var_StartCnt INTEGER DEFAULT 0;
    var_EndCntOut INTEGER DEFAULT 0;
    var_SpendSQLErrorMsg VARCHAR(100) DEFAULT NULL;
    var_AggSQLErrorMsg VARCHAR(100) DEFAULT NULL;
    var_UpdtRqstSQLErrorMsg VARCHAR(100) DEFAULT NULL;
    var_AddRqstStatusSQLErrorMsg VARCHAR(100) DEFAULT NULL;
    var_UpdateStatsFlag VARCHAR(50) DEFAULT NULL;
    report_list CURSOR FOR
    SELECT
        rc.rpt_id, rc.rpt_type, rc.rpt_strt_dt, rc.rpt_end_dt, rc.rpt_cntry_cd, rc.min_unit_spnd, rc.min_tot_spnd, rc.rfrsh_cntl_cd, rc.scndry_rpt_ordr_cols, rc.lst_rfrsh_dt, rir.rule_nbr, rir.smpl_flg, rir.inclusion_criteria_sql
        FROM dbo.rpt_cntrl AS rc
        INNER JOIN dbo.rpt_inclusion_rules AS rir
            ON LOWER(rir.rpt_type) = LOWER(rc.rpt_type)
        WHERE LOWER(rc.rfrsh_cntl_cd) <> LOWER('Suspend Report Processing') AND (LOWER(rc.rfrsh_cntl_cd) = LOWER('Add and Update From Source') OR EXISTS (SELECT
            1
            FROM dbo.rpt_rcrd_add_rqsts AS rrar
            WHERE LOWER(rrar.rpt_id) = LOWER(rc.rpt_id) AND LOWER(rrar.add_rqst_status_cd) = LOWER('Approved'))) AND rir.rule_strt_dt <= rc.rpt_end_dt AND rir.rule_end_dt >= rc.rpt_strt_dt AND LOWER(rir.envrnmnt_lvl_cd) >= LOWER(var_LowestRuleToRun) AND rc.rpt_id =
        CASE
            WHEN par_SingleReportID IS NOT NULL THEN par_SingleReportID
            ELSE rc.rpt_id
        END AND NOT EXISTS (SELECT
            1
            FROM dbo.rpt_inclusion_rules AS rir_in
            WHERE LOWER(rir_in.rpt_type) = LOWER(rir.rpt_type) AND rir_in.rule_strt_dt <= rc.rpt_end_dt AND rir_in.rule_end_dt >= rc.rpt_strt_dt AND LOWER(rir_in.envrnmnt_lvl_cd) >= LOWER(var_LowestRuleToRun) AND LOWER(rir_in.envrnmnt_lvl_cd) < LOWER(rir.envrnmnt_lvl_cd)) 
			AND NOT EXISTS (SELECT
            1
            FROM dbo.rpt_inclusion_rules AS rir_in
            WHERE LOWER(rir_in.rpt_type) = LOWER(rir.rpt_type) AND rir_in.rule_strt_dt <= rc.rpt_end_dt AND rir_in.rule_end_dt >= rc.rpt_strt_dt AND LOWER(rir_in.envrnmnt_lvl_cd) >= LOWER(var_LowestRuleToRun) AND rir_in.rule_strt_dt > rir.rule_strt_dt)
        ORDER BY rc.rpt_id DESC NULLS FIRST;
    error_catch$ERROR_NUMBER TEXT;
    error_catch$ERROR_SEVERITY TEXT;
    error_catch$ERROR_STATE TEXT;
    error_catch$ERROR_LINE TEXT;
    error_catch$ERROR_PROCEDURE TEXT;
    error_catch$ERROR_MESSAGE TEXT;
BEGIN
    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES (par_ParentProcess, 'Report Load', 'RPT_INFO', clock_timestamp(), current_database(), 'Process Started', 'ACT_OWNER.LOAD_RPT_INFO', NULL, NULL);

	/* ========================================================================================================== */
    /* Process Name:  LOAD_RPT_INFO */
    /* */
    /* Author:        Clark D Wilson */
    /* */
    /* Purpose:       To gather all spend transactions and populate into RPT_INFO table. */
    /* Loading spend transactions into RPT_INFO table can be run for any specified Report or */
    /* can be run for all reports */
    /* */
    /* Process Flow within this module: */
    /* Step 1:  Initialization - Choose the environment level and declare variables */
    /* Step 2:  Choose Reports to run and their Inclusion Rules */
    /* Step 3:  Load report records for each selected report */
    /* (a)  Build spend and summary level insert SQL for the selected report */
    /* (b)  Execute the Dynamic SQL */
    /* */
    /* Special Rules/Considerations: */
    /* 1.This software provides option to either run a desired report or to run all the */
    /* reports in a batch. */
    /* 2.For every report that is to be processed, the basic inclusion rules are */
    /* defined in the table RPT_INCLUSION_RULES */
    /* Only the spend records that satisfy the above inclusion criteria and that is not */
    /* already available in the RPT_INFO table against the given report ID, are loaded */
    /* 3.Rules And Aggregate levels are defined at report type level. */
    /* 4.Part of the criteria for selecting inclusion rules involves the use of */
    /* environmental control (PROD, DQ, DEV). */
    /* An explanation of how this criteria is evaluated is described in the */
    /* PPS Reporting Requirements and Design document. */
    /* 5.Defining, Opening and Fetching base records into Cursor is handled within a TRY CATCH Block */
    /* So that the LOAD process is triggered only when the cursor returns any records. */
    /* This would capture errors related to table availability and accessibility */
    /* and logs a message into LOG table. */
    /* 6.Summary Record Indicator is set to Y for all summary records and is left NULL for */
    /* everything else. Only allowed values for this field are 'Y' and NULL. */
    /* */
    /* Change Log */
    /* */
    /* Change Date   Person making change       CR Number         Description of Change */
    /* ------------------------------------------------------------------------------------------------------ */
    /* 1-May-2015   Clark D Wilson              CHG0033509        Initial Development */
    /* 10-Nov-2015  Balie                       CHG0049360        Summary Record Indicator field in set */
    /* Running in DebugMode logs the SQL in MasterRunLog */
    /* instead of printing the SQL on screen */
    /* 14-Dec-2015  Jeff Volz                   CHG               Changing load order to rc.RPT_ID Descending */
    /* 1-Dec-2016   Balie                       CHG0780895        Changed the value of Refresh Control Code from 'Load-Update-Override' to */
    /* 'Add and Update From Source' */
    /* Added logic to process Add Requests and their associated update requests */
    /* Added parameter to control update database statistics command and logging of same */
    /* 20-Feb-2019  Anand Somaiya				CHG1382493		  Replace a code with a "dbo.GetLowestRuleToRun" to get an Environment Level */
    /* 29-Aug-2019	Nishith Raval									Updated code to include Sample Info in processing to be entered into RPT_INFO */
    /* 8-FEB-2023   Kiran RJ                                        Migration to Postgres    
	$1-var_ReportID
	$2-var_ReportType
	$3-var_StartDate
	$4-var_ENDDate
	$5-var_RptCntryCD
	$6-var_MinUnitSpnd
	$7-var_MinTotSpnd
	$8-var_RfrshCntlCD
	$9-var_ScndryRptOrdrCol
	$10-var_LstRfrshDate
	$11-var_LowestRuleToRun */
	/* ========================================================================================================== */
    /* ========================================================================================================== */
    /* Step 1:  Initialization - Choose the Environment Level and Declare variables */
    /* ========================================================================================================== */
    
    /*
    [7811 - Severity CRITICAL - PostgreSQL doesn't support the @@SERVERNAME function. Review the converted code to make sure that the user-defined function produces the same results as the source code.]
    SET @LowestRuleToRun=(SELECT dbo.GetLowestRuleToRun(@@SERVERNAME))
    */
    /*var_ParmDefinition := '@ReportID          NVARCHAR (50),
                @ReportType        NVARCHAR (50),
                @StartDate         NVARCHAR(50),
                @EndDate           NVARCHAR(50),
                @RptCntryCD        NVARCHAR(2),
                @MinUnitSpnd       NUMERIC(12, 2),
                @MinTotSpnd        NUMERIC(12, 2),
                @RfrshCntlCD       NVARCHAR (50),
                @ScndryRptOrdrCol  NVARCHAR(500),
                @LstRfrshDate      NVARCHAR(50),
                @LowestRuleToRun   NVARCHAR(50),
                @EndCntOut         INT OUTPUT';*/

    /*IF NOT EXISTS(SELECT 1 from PG_CURSORS where NAME='Report_list') THEN
        IF NOT EXISTS(SELECT 1 from PG_CURSORS where NAME='Report_list') THEN
            CLOSE report_list;
        END IF;
		DEALLOCATE report_list; 
    END IF;*/
    /* ========================================================================================================== */
    /* Step 2:  Choose Reports to run and their Inclusion Rules */
    /* Select Latest Starting Rule that is effective within the report start and end date. */
    /* In addition we must choose a rule that is appropriate for the environment */
    /* that you are running in. */
    /* Only reports that are eligible for Loading new records are selected in the cursor */
    /* (based on RFRSH_CNTL_CD) */
    /* ========================================================================================================== */
--BEGIN

        OPEN report_list;
		
        FETCH NEXT FROM report_list INTO var_ReportID, var_ReportType, var_StartDate, var_EndDate, var_RptCntryCD, var_MinUnitSpnd, var_MinTotSpnd, var_RfrshCntlCD, var_ScndryRptOrdrCol, var_LstRfrshDate, var_RuleNumber, var_IS_SMPL, var_InclusionCriteria;
       
		/* ======================================================================================================== */
        /* Step 3:  Load Report Records for each selected report */
        /* */
        /* Special Rules/Considerations: */
        /* All variables used in this process are retrieved from the */
        /* RPT_CNTRL, RPT_INCLUSION_RULES, RPT_SUMMARY_RULES tables OR from Input parameters. */
        /* ======================================================================================================= */
        /*EXCEPTION
            WHEN OTHERS THEN
                error_catch$ERROR_NUMBER := '0';
                error_catch$ERROR_SEVERITY := '0';
                error_catch$ERROR_LINE := '0';
                error_catch$ERROR_PROCEDURE := 'LOAD_RPT_INFO';
                GET STACKED DIAGNOSTICS error_catch$ERROR_STATE = RETURNED_SQLSTATE,
                    error_catch$ERROR_MESSAGE = MESSAGE_TEXT;
                INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                VALUES (par_ParentProcess, 'Report Load', NULL, clock_timestamp(), current_database(), 'ERROR: ' || ' | Error Number = ' || COALESCE(CAST (error_catch$ERROR_NUMBER AS VARCHAR(10)), '') || ' | Error Line = ' || COALESCE(CAST (error_catch$ERROR_LINE AS VARCHAR(10)), '') || ' | Error Message = ' || COALESCE(error_catch$ERROR_MESSAGE, ''), 'ACT_OWNER.LOAD_RPT_INFO', NULL, NULL);
                RETURN;*/
				
    

    LOOP
	
		 EXIT WHEN var_ReportID IS NULL;
        /* ======================================================================================================== */
        /* Step 3(a):  Build Spend and Summary level Insert SQL for the selected report */
        /* (b):  SQL Query ammended for Sample data */
        /* ======================================================================================================== */
        
		IF (LOWER(var_IS_SMPL) = LOWER('SMPL')) THEN
            var_SQLSpendLoadString := 'INSERT INTO dbo.RPT_INFO
          				  (RPT_RCRD_ID, RPT_ID, RPT_TYPE, SMRY_RCRD_IND, SPND_ID, STATUS_CD, RCRD_CREATE_DT, LST_UPDT_DT)				           
          				 (SELECT  DISTINCT
          							   CONCAT($1::TEXT,''-''::TEXT,smpl.SMPL_ID) AS RPT_RCRD_ID,
          							   $1 AS RPT_ID,
          							   $2 AS RPT_TYPE,
          					           NULL AS SMRY_RCRD_IND,
          							   smpl.SMPL_ID AS SPND_ID,
          							   ''Unrestricted-Update'' AS STATUS_CD,
          							   clock_timestamp() AS RCRD_CREATE_DT,
          							   clock_timestamp() AS LST_UPDT_DT
          					  FROM dbo.SMPL_INFO smpl
          					 WHERE ''' || var_RfrshCntlCD || ''' = ''Add and Update From Source''
                       AND NOT EXISTS
          								  (SELECT 1
          									 FROM dbo.RPT_INFO ri_in
          									WHERE ri_in.SPND_ID = smpl.SMPL_ID
          										  AND ri_in.RPT_ID = $1)
              					AND EXISTS ( ' || var_InclusionCriteria || ')';
        ELSE
            var_SQLSpendLoadString := 'INSERT INTO dbo.RPT_INFO
          				  (RPT_RCRD_ID, RPT_ID, RPT_TYPE, SMRY_RCRD_IND, SPND_ID, STATUS_CD, RCRD_CREATE_DT, LST_UPDT_DT)
          				  (SELECT  DISTINCT
          							   CONCAT($1::TEXT,''-''::TEXT,si.SPND_ID) AS RPT_RCRD_ID,
          							   $1 AS RPT_ID,
          							   $2 AS RPT_TYPE,
          					       NULL AS SMRY_RCRD_IND,
          							   si.SPND_ID AS SPND_ID,
          							   ''Unrestricted-Update'' AS STATUS_CD,
          							   clock_timestamp() AS RCRD_CREATE_DT,
          							   clock_timestamp() AS LST_UPDT_DT
          					  FROM dbo.SPND_INFO si
          					 WHERE Lower( ''' || var_RfrshCntlCD || ''') = Lower(''Add and Update From Source'')
                       AND NOT EXISTS
          								  (SELECT 1
          									 FROM dbo.RPT_INFO ri_in
          									WHERE ri_in.SPND_ID = si.SPND_ID
          										  AND ri_in.RPT_ID = $1)
              					AND EXISTS ( ' || var_InclusionCriteria || ')';
        END IF;
		
        var_SQLSpendLoadString1 := var_SQLSpendLoadString || ' UNION

                    SELECT CONCAT($1::TEXT,''-''::TEXT,rrar.SPND_ID) AS RPT_RCRD_ID,
                           $1 AS RPT_ID,
                           $2 AS RPT_TYPE,
                           NULL AS SMRY_RCRD_IND,
                           rrar.SPND_ID AS SPND_ID,
                           ''Unrestricted-Update'' AS STATUS_CD,
                           clock_timestamp() AS RCRD_CREATE_DT,
                           clock_timestamp() AS LST_UPDT_DT
                      FROM dbo.RPT_RCRD_ADD_RQSTS rrar
                     WHERE     rrar.RPT_ID = $1
                           AND rrar.ADD_RQST_STATUS_CD = ''Approved''
                           AND NOT EXISTS
                                      (SELECT 1
                                         FROM dbo.RPT_INFO ri_in
                                        WHERE     ri_in.SPND_ID = rrar.SPND_ID
                                              AND ri_in.RPT_ID = rrar.RPT_ID))';
        
       var_SQLAggLoadString := 'INSERT INTO dbo.RPT_INFO
               (RPT_RCRD_ID, RPT_ID, RPT_TYPE, SMRY_RCRD_IND, SPND_ID, STATUS_CD, RCP_CNTRY, AGG_TYP_CD, 
                AGG_VAL, RCP_FULL_NM, AGG_FLG, RPTBLTY_CD,  RPT_SRT_ORDR, RCRD_CREATE_DT, LST_UPDT_DT)
                SELECT DISTINCT
                       CONCAT($1::TEXT,''-''::TEXT,rsr.AGG_TYP_CD)
                       AS RPT_RCRD_ID,
                       $1 AS RPT_ID,
					             $2 AS RPT_TYPE,
					             ''Y'' AS SMRY_RCRD_IND,
                       CONCAT(rc.RPT_CNTRY_CD::TEXT,''-''::TEXT,rsr.RULE_NBR::VARCHAR(50),''-''::TEXT,rsr.AGG_TYP_CD)
                       AS SPND_ID,
                       ''Unrestricted-Update'' AS STATUS_CD,
                       $5 AS RCP_CNTRY,
                       rsr.AGG_TYP_CD AS AGG_TYP_CD,
                       CONCAT(rc.RPT_CNTRY_CD::TEXT,''-''::TEXT,rsr.CNTRB_AGG_VAL) AS AGG_VAL,
                       rsr.SUMMARY_TITLE AS RCP_FULL_NM,
                       ''Y'' AS AGG_FLG,
                       ''REPORTABLE'' AS RPTBLTY_CD,
                       rsr.RPT_SRT_ORDR,
                       CLOCK_TIMESTAMP() AS RCRD_CREATE_DT,
                       CLOCK_TIMESTAMP() AS LST_UPDT_DT
                 FROM dbo.RPT_CNTRL rc
                      INNER JOIN dbo.RPT_SUMMARY_RULES rsr
                         ON rsr.Rpt_Type = rc.Rpt_Type AND rc.Rpt_ID = $1
                WHERE     rc.RFRSH_CNTL_CD = ''Add and Update From Source''
                      AND rsr.RULE_STRT_DT <= rc.RPT_END_DT
                      AND rsr.RULE_END_DT >= rc.RPT_STRT_DT
                      AND rsr.ENVRNMNT_LVL_CD >= $11
                      AND rc.RPT_ID = $1
                      AND NOT EXISTS
                                 (SELECT 1
                                    FROM dbo.RPT_SUMMARY_RULES rsr_in
                                   WHERE     rsr_in.RPT_TYPE = rsr.RPT_TYPE
                                         AND rsr_in.SUMMARY_TITLE = rsr.SUMMARY_TITLE
                                         AND rsr_in.RULE_STRT_DT <= rc.RPT_END_DT
                                         AND rsr_in.RULE_END_DT >= rc.RPT_STRT_DT
                                         AND rsr_in.ENVRNMNT_LVL_CD >= $11
                                         AND rsr_in.ENVRNMNT_LVL_CD < rsr.ENVRNMNT_LVL_CD)
                      AND NOT EXISTS
                                 (SELECT 1
                                    FROM dbo.RPT_SUMMARY_RULES rsr_in
                                   WHERE     rsr_in.RPT_TYPE = rsr.RPT_TYPE
                                         AND rsr_in.SUMMARY_TITLE = rsr.SUMMARY_TITLE
                                         AND rsr_in.RULE_STRT_DT <= rc.RPT_END_DT
                                         AND rsr_in.RULE_END_DT >= rc.RPT_STRT_DT
                                         AND rsr_in.ENVRNMNT_LVL_CD >= $11
                                         AND rsr_in.RULE_STRT_DT > rsr.RULE_STRT_DT)
                      AND NOT EXISTS
                                 (SELECT 1
                                    FROM dbo.RPT_INFO ri_in
                                   WHERE ri_in.SPND_ID =   CONCAT(rc.RPT_CNTRY_CD::TEXT,''-''::TEXT,rsr.RULE_NBR::VARCHAR(50),''-''::TEXT,rsr.AGG_TYP_CD)
                                   AND ri_in.RPT_ID = $1
                                  )
                      AND EXISTS
                             (SELECT 1
                                FROM dbo.RPT_INFO ri_in
                               WHERE ri_in.RPT_ID = $1)';
							   
        var_LoadUpdateRequestSQL := 'INSERT INTO dbo.RPT_RCRD_UPDT_RQSTS
        				  (RPT_RCRD_ID, RCRD_UPDT_SCOPE_CD, UPDT_RQST_STATUS_CD, UPDT_RQST_RSN_TXT, RCRD_CREATE_DT, UPDT_RQST_REQUESTER_ID)
        				  (SELECT CONCAT(rrar.RPT_ID::TEXT,''-''::TEXT,rrar.SPND_ID) AS RPT_RCRD_ID,
                         ''All-Fields'' AS RCRD_UPDT_SCOPE_CD,
                         ''Approved'' AS UPDT_RQST_STATUS_CD,
                         ''Requested as a result of a Report Add Record Request'' AS UPDT_RQST_RSN_TXT,
                         clock_timestamp() AS RCRD_CREATE_DT,
                         ''System Created'' AS UPDT_RQST_REQUESTER_ID
                    FROM dbo.RPT_RCRD_ADD_RQSTS rrar
                   WHERE     rrar.RPT_ID = $1
                         AND rrar.ADD_RQST_STATUS_CD = ''Approved''
                    )';
        var_AddRqstStatusSQLString := 'UPDATE dbo.RPT_RCRD_ADD_RQSTS
                      SET ADD_RQST_STATUS_CD = ''Processed''
                    WHERE ADD_RQST_STATUS_CD = ''Approved''
                      AND RPT_ID = ''' || var_ReportID || '''';
				  
        /* ======================================================================================================= */
        /* Step 3(b):  Execute the Dynamic SQL */
        /* If Debug = 1, this step displays values for each variable in the cursor */
        /* instead of running the SQL */
        /* Special Rules/Considerations: */
        /* 1. Before and after record counts from RPT_INFO are logged for each report processed */
        /* 2. When a SQL error is detected, it will be logged and the stored procedure */
        /* will be terminated and all inserts for the report being processed will be rolled back */
        /* ======================================================================================================== */

        IF par_Debug = 1 THEN
            INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            VALUES ('DebugMode', 'Report Load', 'RPT_INFO', clock_timestamp(), current_database(), '@SQLSpendLoadString: ' || ' | ' || var_SQLSpendLoadString1, 'ACT_OWNER.UPDATE_RPT_INFO', NULL, NULL);
            INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            VALUES ('DebugMode', 'Report Load', 'RPT_INFO', clock_timestamp(), current_database(), '@SQLAggLoadString: ' || var_SQLAggLoadString, 'ACT_OWNER.UPDATE_RPT_INFO', NULL, NULL);
            INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            VALUES ('DebugMode', 'Report Load', 'RPT_INFO', clock_timestamp(), current_database(), '@LoadUpdateRequestSQL: ' || var_LoadUpdateRequestSQL, 'ACT_OWNER.UPDATE_RPT_INFO', NULL, NULL);
            INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            VALUES ('DebugMode', 'Report Load', 'RPT_INFO', clock_timestamp(), current_database(), '@AddRqstStatusSQLString: ' || var_AddRqstStatusSQLString, 'ACT_OWNER.UPDATE_RPT_INFO', NULL, NULL);
        ELSE
            BEGIN
                /*
                [7807 - Severity CRITICAL - PostgreSQL does not support explicit transaction management commands such as BEGIN TRAN, SAVE TRAN in functions. Convert your source code manually.]
                BEGIN TRANSACTION
                */
                var_StartCnt := 0;
                var_EndCntOut := 0;
                var_AggSQLErrorMsg := NULL;
                var_SpendSQLErrorMsg := NULL;
                var_AddRqstStatusSQLErrorMsg := NULL;
                var_StartCnt := (SELECT
                    COUNT(*)
                    FROM dbo.rpt_info
                    WHERE LOWER(rpt_id) = LOWER(var_ReportID));
                INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                VALUES (par_ParentProcess, 'Report Load', 'RPT_INFO', clock_timestamp(), current_database(), 'Number of records in RPT_INFO before load: ' || var_ReportID, 'ACT_OWNER.LOAD_RPT_INFO', var_StartCnt, NULL);
                var_SpendSQLErrorMsg := 'Spend Records Query did not complete successfully';
           
				
				EXECUTE var_SQLSpendLoadString1 using var_ReportID,var_ReportType,var_StartDate,var_EndDate,var_RptCntryCD,var_MinUnitSpnd,var_MinTotSpnd,var_RfrshCntlCD,var_ScndryRptOrdrCol,var_LstRfrshDate,var_LowestRuleToRun,var_EndCntOut;
				
                var_SpendSQLErrorMsg := 'Spend Query Sucessfully Completed';
                var_AggSQLErrorMsg := 'Aggregate Records Query did not complete successfully';
               EXECUTE var_SQLAggLoadString  using var_ReportID,var_ReportType,var_StartDate,var_EndDate,var_RptCntryCD,var_MinUnitSpnd,var_MinTotSpnd,var_RfrshCntlCD,var_ScndryRptOrdrCol,var_LstRfrshDate,var_LowestRuleToRun,var_EndCntOut;
               
                var_AggSQLErrorMsg := 'Aggregate Query Sucessfully Completed';
                var_UpdtRqstSQLErrorMsg := 'Update Requests Query did not complete successfully';
                EXECUTE var_LoadUpdateRequestSQL  using var_ReportID,var_ReportType,var_StartDate,var_EndDate,var_RptCntryCD,var_MinUnitSpnd,var_MinTotSpnd,var_RfrshCntlCD,var_ScndryRptOrdrCol,var_LstRfrshDate,var_LowestRuleToRun,var_EndCntOut;
                var_UpdtRqstSQLErrorMsg := 'Update Requests Query Sucessfully Completed';
                var_AddRqstStatusSQLErrorMsg := 'Update Add Requests Status Query did not complete successfully';
                EXECUTE var_AddRqstStatusSQLString;
                var_UpdtRqstSQLErrorMsg := 'Update Add Requests Status Query Sucessfully Completed';
                var_EndCntOut := (SELECT
                    COUNT(*)
                    FROM dbo.rpt_info
                    WHERE LOWER(rpt_id) = LOWER(var_ReportID));
					--RAISE NOTICE 'END COUNT : %',var_EndCntOut;
                INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                VALUES (par_ParentProcess, 'Report Load', 'RPT_INFO', clock_timestamp(), current_database(), 'Number of records in RPT_INFO after load: ' || var_ReportID, 'ACT_OWNER.LOAD_RPT_INFO', var_EndCntOut, NULL);
                /*
                [7615 - Severity CRITICAL - Your code ends a transaction inside a block with exception handlers. Revise your code to move transaction control to the application side and try again.]
                COMMIT
                */
                EXCEPTION
                    WHEN OTHERS THEN
                        error_catch$ERROR_NUMBER := '0';
                        error_catch$ERROR_SEVERITY := '0';
                        error_catch$ERROR_LINE := '0';
                        error_catch$ERROR_PROCEDURE := 'LOAD_RPT_INFO';
                        GET STACKED DIAGNOSTICS error_catch$ERROR_STATE = RETURNED_SQLSTATE,
                            error_catch$ERROR_MESSAGE = MESSAGE_TEXT;
                        /*
                        [7811 - Severity CRITICAL - PostgreSQL doesn't support the @@TRANCOUNT function. Review the converted code to make sure that the user-defined function produces the same results as the source code.]
                        IF (@@TRANCOUNT > 0)
                                             BEGIN
                                                ROLLBACK
                                             END
                        */
                        INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                        VALUES (par_ParentProcess, 'Report Load', NULL, clock_timestamp(), current_database(), 'ERROR : @ReportID = ' || COALESCE(var_ReportID, '') || ' | @ReportType = ' || COALESCE(var_ReportType, '') || ' | @Refresh Control Code = ' || COALESCE(var_RfrshCntlCD, '') || ' | @LowestRuleToRun = ' || COALESCE(var_LowestRuleToRun, '') || ' | @RuleNumber = ' || COALESCE(CAST (var_RuleNumber AS VARCHAR(10)), '') || ' | @MinUnitSpnd = ' || COALESCE(CAST (COALESCE(var_MinUnitSpnd, 0) AS VARCHAR(30)), '') || ' | @MinTotSpnd = ' || COALESCE(CAST (COALESCE(var_MinTotSpnd, 0) AS VARCHAR(30)), '') || ' | @StartDate = ' || COALESCE(cast(var_StartDate as varchar(50)), '') || ' | @EndDate = ' || COALESCE(cast(var_EndDate as varchar(50)), '') || ' | @RptCntryCD = ' || COALESCE(var_RptCntryCD, '') || ' | ' || COALESCE(var_SpendSQLErrorMsg, '') || ' | ' || COALESCE(var_AggSQLErrorMsg, '') || ' | ' || COALESCE(var_UpdtRqstSQLErrorMsg, '') || ' | ' || COALESCE(var_AddRqstStatusSQLErrorMsg, '') || ' | Error Number = ' || COALESCE(CAST (error_catch$ERROR_NUMBER AS VARCHAR(10)), '') || ' | Error Line = ' || COALESCE(CAST (error_catch$ERROR_LINE AS VARCHAR(10)), '') || ' | Error Message = ' || COALESCE(error_catch$ERROR_MESSAGE, '') || ' | @SQLSpendLoadString = ' || COALESCE(var_SQLSpendLoadString, '') || ' | @SQLAggLoadString = ' || COALESCE(var_SQLAggLoadString, '') || ' | @LoadUpdateRequestSQL = ' || COALESCE(var_LoadUpdateRequestSQL, '') || ' | @AddRqstStatusSQLString = ' || COALESCE(var_AddRqstStatusSQLString, ''), 'ACT_OWNER.LOAD_RPT_INFO', NULL, NULL);
                        CLOSE report_list;
                        RETURN;
            END;
        END IF;
        FETCH NEXT FROM report_list INTO var_ReportID, var_ReportType, var_StartDate, var_EndDate, var_RptCntryCD, var_MinUnitSpnd, var_MinTotSpnd, var_RfrshCntlCD, var_ScndryRptOrdrCol, var_LstRfrshDate, var_RuleNumber, var_IS_SMPL, var_InclusionCriteria;
		
    END LOOP;
    CLOSE report_list;
    var_UpdateStatsFlag := (SELECT
        COALESCE(text_val, 'N')
        FROM dbo.pps_parms
        WHERE LOWER(parm_typ) = LOWER('LOAD_RPT_INFO STATS') AND LOWER(env_lvl) = LOWER(var_LowestRuleToRun));

    IF LOWER(var_UpdateStatsFlag) = LOWER('Y') THEN
        INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
        VALUES (par_ParentProcess, 'Report Load', 'RPT_INFO', clock_timestamp(), current_database(), 'Process Started - Update DB Statistics on dbo.RPT_INFO', 'ACT_OWNER.LOAD_RPT_INFO', NULL, NULL);
        /*
        [9996 - Severity CRITICAL - Transformer error occurred in statement. Please submit report to developers.]
        UPDATE STATISTICS dbo.RPT_INFO WITH FULLSCAN
        */
		--VACUUM FULL ANALYZE dbo.RPT_INFO;
        INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
        VALUES (par_ParentProcess, 'Report Load', 'RPT_INFO', clock_timestamp(), current_database(), 'Process Ended - Update DB Statistics on dbo.RPT_INFO', 'ACT_OWNER.LOAD_RPT_INFO', NULL, NULL);
    END IF;
    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES (par_ParentProcess, 'Report Load', 'RPT_INFO', clock_timestamp(), current_database(), 'Process Ended', 'ACT_OWNER.LOAD_RPT_INFO', NULL, NULL);
END;
$BODY$;
ALTER PROCEDURE dbo.load_rpt_info(integer, character varying, character varying)
    OWNER TO pgadmin;
