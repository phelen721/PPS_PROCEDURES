-- PROCEDURE: dbo.verify_rpt_info_type(integer, character varying, character varying)

-- DROP PROCEDURE IF EXISTS dbo.verify_rpt_info_type(integer, character varying, character varying);

CREATE OR REPLACE PROCEDURE dbo.verify_rpt_info_type(
	IN par_debug integer DEFAULT NULL::integer,
	IN par_singlereportid character varying DEFAULT NULL::character varying,
	IN par_parentprocess character varying DEFAULT NULL::character varying)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE

    var_ReportID VARCHAR(50) DEFAULT NULL;
    var_ReportType VARCHAR(50) DEFAULT NULL;
    var_StartDate VARCHAR(50) DEFAULT NULL;
    var_EndDate VARCHAR(50) DEFAULT NULL;
    var_RptCntryCD VARCHAR(50) DEFAULT NULL;
    var_MinUnitSpnd NUMERIC(12, 2) DEFAULT NULL;
    var_MinTotSpnd NUMERIC(12, 2) DEFAULT NULL;
    var_RfrshCntlCD VARCHAR(50) DEFAULT NULL;
    var_ScndryRptOrdrCol VARCHAR(500) DEFAULT NULL;
    var_LstRfrshDate VARCHAR(50) DEFAULT NULL;
    var_LowestRuleToRun VARCHAR(50) DEFAULT '5-PRD';
    var_VrfctnRuleNumber INTEGER DEFAULT 0;
    var_VrfctnSQL TEXT;
    var_ErrDesc VARCHAR(256) DEFAULT NULL;
    var_ErrClsfctnCd VARCHAR(50) DEFAULT NULL;
    var_ErrImpctCd VARCHAR(50) DEFAULT NULL;
    var_VrfctnGrpCd VARCHAR(50) DEFAULT NULL;
    var_PrmryVrfctnFlg VARCHAR(50) DEFAULT NULL;
    var_DeleteErrorSQLString TEXT;
    var_SQLVerifyString TEXT;
    var_SpclInclsnVrfctn TEXT;
    var_ParmDefinition TEXT;
    var_ErrCnt INTEGER DEFAULT 0;
    var_InclsnErrCnt INTEGER DEFAULT 0;
    var_InclsnRuleNumber INTEGER DEFAULT 0;
    var_InclusionCriteriaSQL TEXT;
    var_CurrentReport VARCHAR(100) DEFAULT 'Initial';
	var_ReportType_new TEXT DEFAULT NULL;
	
    error_conditions CURSOR FOR
    SELECT
        rc.rpt_id, rc.rpt_type, rc.rpt_strt_dt, rc.rpt_end_dt, rc.rpt_cntry_cd, rc.min_unit_spnd, rc.min_tot_spnd, rc.rfrsh_cntl_cd, rc.scndry_rpt_ordr_cols, rc.lst_rfrsh_dt, rvr.rule_nbr, rvr.vrfctn_sql, rvr.err_desc, rvr.err_clsfctn_cd, rvr.err_impct_cd, rvr.vrfctn_grp_cd, COALESCE(rvr.prmry_vrfctn_flg, 'N'), rir.rule_nbr, rir.inclusion_criteria_sql
        FROM dbo.rpt_cntrl AS rc
        INNER JOIN dbo.rpt_vrfctn_rules AS rvr
            ON (rvr.rpt_type) = (rc.rpt_type)
        INNER JOIN dbo.rpt_inclusion_rules AS rir
            ON (rir.rpt_type) = (rc.rpt_type)
        WHERE (rc.run_flg) = ('Y') AND (rc.rfrsh_cntl_cd) <> ('Suspend Report Processing') AND rvr.rule_strt_dt <= rc.rpt_end_dt AND rvr.rule_end_dt >= rc.rpt_strt_dt AND (rvr.envrnmnt_lvl_cd) >= COALESCE(dbo.getlowestruletorun(CAST(inet_server_addr() AS VARCHAR)), '5-PRD') AND (COALESCE(rir.smpl_flg, '~~~')) != ('SMPL') AND rir.rule_strt_dt <= rc.rpt_end_dt AND rir.rule_end_dt >= rc.rpt_strt_dt AND (rir.envrnmnt_lvl_cd) >= COALESCE(dbo.getlowestruletorun(CAST(inet_server_addr() AS VARCHAR)), '5-PRD') AND rc.rpt_id =
        CASE
            WHEN par_SingleReportID IS NOT NULL THEN par_SingleReportID
            ELSE rc.rpt_id
        END		
		AND EXISTS (SELECT
            1
            FROM dbo.rpt_info AS ri
            WHERE (ri.rpt_id) = (rc.rpt_id)) AND NOT EXISTS (SELECT
            1
            FROM dbo.rpt_vrfctn_rules AS rvr_in
            WHERE (rvr_in.rpt_type) = (rvr.rpt_type) AND (rvr_in.err_desc) = (rvr.err_desc) AND rvr_in.rule_strt_dt <= rc.rpt_end_dt AND rvr_in.rule_end_dt >= rc.rpt_strt_dt AND (rvr_in.envrnmnt_lvl_cd) >= COALESCE(dbo.getlowestruletorun(CAST(inet_server_addr() AS VARCHAR)), '5-PRD') AND (rvr_in.envrnmnt_lvl_cd) < (rvr.envrnmnt_lvl_cd)) AND NOT EXISTS (SELECT
            1
            FROM dbo.rpt_vrfctn_rules AS rvr_in
            WHERE (rvr_in.rpt_type) = (rvr.rpt_type) AND (rvr_in.err_desc) = (rvr.err_desc) AND rvr_in.rule_strt_dt <= rc.rpt_end_dt AND rvr_in.rule_end_dt >= rc.rpt_strt_dt AND (rvr_in.envrnmnt_lvl_cd) >= COALESCE(dbo.getlowestruletorun(CAST(inet_server_addr() AS VARCHAR)), '5-PRD') AND rvr_in.rule_strt_dt > rvr.rule_strt_dt) AND NOT EXISTS (SELECT
            1
            FROM dbo.rpt_inclusion_rules AS rir_in
            WHERE (rir_in.rpt_type) = (rir.rpt_type) AND rir_in.rule_strt_dt <= rc.rpt_end_dt AND rir_in.rule_end_dt >= rc.rpt_strt_dt AND (rir_in.envrnmnt_lvl_cd) >= COALESCE(dbo.getlowestruletorun(CAST(inet_server_addr() AS VARCHAR)), '5-PRD') AND (rir_in.envrnmnt_lvl_cd) < (rir.envrnmnt_lvl_cd) AND (COALESCE(rir_in.smpl_flg, '~~~')) != ('SMPL')) AND NOT EXISTS (SELECT
            1
            FROM dbo.rpt_inclusion_rules AS rir_in
            WHERE (rir_in.rpt_type) = (rir.rpt_type) AND rir_in.rule_strt_dt <= rc.rpt_end_dt AND rir_in.rule_end_dt >= rc.rpt_strt_dt AND (rir_in.envrnmnt_lvl_cd) >= COALESCE(dbo.getlowestruletorun(CAST(inet_server_addr() AS VARCHAR)), '5-PRD') AND rir_in.rule_strt_dt > rir.rule_strt_dt AND (COALESCE(rir_in.smpl_flg, '~~~')) != ('SMPL'))
        ORDER BY rc.rpt_id DESC NULLS FIRST, rvr.prcsng_seq_nbr NULLS FIRST;
		
    error_catch$ERROR_NUMBER TEXT;
    error_catch$ERROR_SEVERITY TEXT;
    error_catch$ERROR_STATE TEXT;
    error_catch$ERROR_LINE TEXT;
    error_catch$ERROR_PROCEDURE TEXT;
    error_catch$ERROR_MESSAGE TEXT;
	
BEGIN
    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES (par_ParentProcess, 'Report Verify', 'RPT_ERRORS', clock_timestamp(), current_database(), 'Process Started', 'dbo.VERIFY_RPT_INFO', NULL, NULL);
    
	/* =========================================================================================================
        Process Name:  VERIFY_RPT_INFO
      
        Author:  Clark D Wilson
      
        Purpose:  To Verify all spend transactions in RPT_INFO table and capture Errors into
         RPT_ERRORS table.
         Verification Rules can be run for any specified Report or can be run for all reports
      
        Process Flow within this module:
               Step 1:  Initialization - Choose the environment level and declare variables
               Step 2:  Choose Reports to run and their Verification Rules
               Step 3:  Verify report records and capture Errors for each selected report
                   (a)  Build verification rules SQL for the selected report
                   (b)  Execute the Dynamic SQL
      
        Special Rules/Considerations:
                    1.This software provides option to either run a desired report or to run all the reports
                      in a batch.
                    2.For every report that is to be processed, the verification rules are defined in the table
                      RPT_VRFCTN_RULES
                    3.Verification rules are defined at report type level.
                    4.Rules are processed in a specific order based upon the sequence number
                    5.Defining, Opening and Fetching base records into Cursor is handled within a TRY CATCH Block
                      So that the VERIFY process is triggered only when the cursor returns any records.
                      This would capture errors related to table availability and accessibility and logs a
                      message into LOG table.
                    6.A special verification rule that identifies the spend transactions that no longer
                      meets the inclusion criteria is run defined. This rule is built-in into the stored
                      procedure, not available in the RPT_VRFCTN_RULES
                    7.When a transaction is identified as in error, the same transaction is not Verifyd
                      for other rules within the same verification group.
                    8.While logging an error, date of first occurrence of the error is retained in the
                      RPT_ERRORS table
                    9.When records no longer meet inclusion rule criteria, all other error or warning messages
                      are removed from the RPT_ERRORS table for that RPT_RCRD_ID value.
      
        Change Log
      
        Change Date   Person making change       CR Number         Description of Change
		---------------------------------------------------------------------------------------------------------
        1-May-2015   Clark D Wilson              CHG0033509         Initial Development
        2-Dec-2015   Balie                       CHG0049360         Bug Fix - the framework logic prohibited
                                                                    more than one error message for the same verification group
                                                                    from being stored in RPT_ERRORS because it did not properly consider PRMRY_VRFCTN_FLG.
                                                                    The code is modified to prohibit more than one error message for the same verification group being stored in
                                                                    RPT_ERRORS if one of the existing error records captured for this verification group
                                                                    is originally defined in the RPT_VRFCTN_RULES with a PRMRY_VRFCTN_FLG = 'Y'.
        14-Dec-2015   Jeff Volz                   CHG0062028         Changing verify order to rc.RPT_ID Descending, rvr.PRCSNG_SEQ_NBR Ascending
        11-Aug-2016   Jeff Volz                   CHG0982661         Consolidated Reporting Release 2.2
                                                                    Adding code to delete all error messages related to a record
                                                                    that has a no longer meets inclusion error, except for the inclusion error record.
        1-Dec-2016   Balie                       CHG0780895         Prohibited verification of Reports with refresh control code is 'Suspend Report Processing'
                                                                    Report specific Error records are deleted during the start of the specific report processing
                                                                    Added functionality to exclude processing reports that do not have any record in RPT_INFO
	    10-Mar-2017   Jeff Volz				    CHG1057769         Adding code to force query recompile for every verification rule
	    13-Apr-2017	Jeff Volz					CHG1040664   	   Defect 768:  Restoring changes originally delivered under Feb 2017 release (CHG0780895):
	  															   Prohibited verification of Reports with refresh control code is 'Suspend Report Processing'
                                                                     Report specific Error records are deleted during the start of the specific report processing
                                                                     Added functionality to exclude processing reports that do not have any record in RPT_INFO
	    24-May-2017   Rahul Thakur				CHG1085942		   Updated the cursor selection logic to add RUN_FLAG = 'Y' from RPT_CRNTL table in order to skip
	                                                                 processing suspended Report IDs
	    20-Dec-2017	Rahul Thakur				CHG1197602		   Added option recompile hint to @SpclInclsnVrfctn
	  
	    08-Aug-2018	Chandresh Chauhan			CHG1286272		   Prevent unnecessary updates of LAST_UPDT_DT and LAST_UPDT_USR column in RPT_ERRORS table, 
	  															   if the related report record is not processed by the consolidated reporting system.
	  															           CREATE and drop temp table(#ByPassTrigger) in procedure to bypass standard trigger for 
	  															   LAST_UPDT_DT and LAST_UPDT_USR column on dbo.RPT_ERRORS table and also modified standard
	  															   triggers of dbo.RPT_ERRORS table accordingly
	    06-Sep-2019	Nishith Raval				GTR-1307			Sample Information Enhancements
	    20-Feb-2019   Anand Somaiya				CHG1382493		   Replace a code with a "dbo.GetLowestRuleToRun" to get an Environment Level
	    14-Mar-2022	Pratik Muliya				CHG1885821         Added COALESCE(rir.SMPL_FLG,'~~~')!='SMPL' in Step 2 (GTR-4455, GTR-4456, GTR-4457)
	  																Bugs-InclusionRules- March2022
		10-Jan-2024 Rahul Thakur                                   Migration to PPS Modernization
	============================================================================================================= */
	
	/*   
	$1-var_ReportID
	$2-var_ReportType
	$3-var_StartDate
	$4-var_StartDate
	$5-var_RptCntryCD
	$6-var_MinUnitSpnd
	$7-var_MinTotSpnd
	$8-var_RfrshCntlCD
	$9-var_ScndryRptOrdrCol
	$10-var_LstRfrshDate
	$11-var_LowestRuleToRun */
	
	/* =========================================================================================================
       Step 1:  Initialization - Choose the Environment Level and Declare variables
    ============================================================================================================ */
	
	var_LowestRuleToRun := dbo.getlowestruletorun(CAST(inet_server_addr() AS VARCHAR));

    /* =========================================================================================================
        Step 2:  Choose Reports to run and their Verification Rules
                 Select Latest Starting Rule that is effective within the report start and end date.
                 In addition we must choose a rule that is appropriate for the environment
                 that you are running in.
    ============================================================================================================ */

		DROP TABLE IF EXISTS dbo.rpt_errors_prev_vrsn;

        CREATE TABLE dbo.rpt_errors_prev_vrsn
        AS
        SELECT
            *
            FROM dbo.rpt_errors;
			
        OPEN error_conditions;
		
        FETCH NEXT FROM error_conditions INTO
			var_ReportID,
			var_ReportType,
			var_StartDate,
			var_EndDate,
			var_RptCntryCD,
			var_MinUnitSpnd,
			var_MinTotSpnd,
			var_RfrshCntlCD,
			var_ScndryRptOrdrCol,
			var_LstRfrshDate,
			var_VrfctnRuleNumber,
			var_VrfctnSQL,
			var_ErrDesc,
			var_ErrClsfctnCd,
			var_ErrImpctCd,
			var_VrfctnGrpCd,
			var_PrmryVrfctnFlg,
			var_InclsnRuleNumber,
			var_InclusionCriteriaSQL;	 
	   
		/* =========================================================================================================
           Step 3:  Verify Report Records for each selected report and log errors
        
           Special Rules/Considerations:
                 1.All variables used in this process are retrieved from the RPT_CNTRL, RPT_VRFCTN_RULES
                   OR from Input parameters
                 2.To retain the date of first occurrence of an error, For every report, the error table is
                   copied as a previous version table, truncated and loaded with errors captured from
                   current load, and original occurrence date is obtained from the backed up table
        ============================================================================================================ */   

    LOOP
	EXIT WHEN var_ReportID IS NULL;
		
		var_ReportType_new := REPLACE(var_ReportType, '-', '_');
	 
        /* =======================================================================================================
           Step 3(a):  Build Verification SQL for the selected report
        ========================================================================================================== */
		
		var_DeleteErrorSQLString := 'DELETE FROM dbo.RPT_ERRORS
                     WHERE RPT_RCRD_ID IN 
                            (SELECT RPT_RCRD_ID
                               FROM dbo.RPT_INFO ri
                              WHERE ri.RPT_ID =$1) ';
							  
		var_SQLVerifyString := 'INSERT INTO dbo.RPT_ERRORS
				   (RPT_RCRD_ID, ERR_DESC, ERR_CLSFCTN_CD, ERR_IMPACT_CD, VRFCTN_GRP_CD, RCRD_CREATE_DT )
				   (SELECT  
							ri.RPT_RCRD_ID, 
    						$14,
    						$15,
    						$16,
    						$17,
    						clock_timestamp() AS RCRD_CREATE_DT
					  FROM dbo.RPT_INFO ri
					 WHERE ri.RPT_ID = $1
					   AND EXISTS ( ' || var_VrfctnSQL || ')
					   AND (   $18 = ''Y''
							    OR $17 IS NULL
							    OR NOT EXISTS (
        								 SELECT 1
        								   FROM dbo.RPT_ERRORS re
                           INNER JOIN dbo.RPT_VRFCTN_RULES rvr
                               ON re.ERR_DESC = rvr.ERR_DESC
        								  WHERE ri.RPT_RCRD_ID = re.RPT_RCRD_ID
        									   AND $17 = re.VRFCTN_GRP_CD
                             AND rvr.PRMRY_VRFCTN_FLG = ''Y'')))
							 ';
		
		var_SpclInclsnVrfctn := 'INSERT INTO dbo.RPT_ERRORS
          				  (RPT_RCRD_ID, ERR_DESC, ERR_CLSFCTN_CD, ERR_IMPACT_CD, VRFCTN_GRP_CD, RCRD_CREATE_DT )
          				  (SELECT 
                          ri.RPT_RCRD_ID,
                				  ''Record No Longer Meets Inclusion Criteria'',
                				  ''Inclusion Error'',
                				  ''Error'',
                				  NULL,
                				  current_timestamp AS RCRD_CREATE_DT
          					 FROM dbo.RPT_INFO ri
          						    INNER JOIN dbo.RPT_INFO si
          							     ON si.RPT_RCRD_ID = ri.RPT_RCRD_ID
          					WHERE ri.RPT_ID = $1
								  AND COALESCE(ri.TRNSCTN_TYP,''~~~'')!=''SMPL''
          						  AND NOT EXISTS (' || var_InclusionCriteriaSQL || ')
          						  AND NOT EXISTS
          							  (SELECT 1
          								  FROM dbo.RPT_SUMMARY_RULES sr
          								 WHERE ri.RPT_RCRD_ID = concat($1::TEXT,''-''::TEXT, CAST(sr.RULE_NBR AS VARCHAR(50)),''-''::TEXT, sr.AGG_TYP_CD)
          									  AND sr.RPT_TYPE = $2) )';
        
		/* =========================================================================================================
            Step 3(b):  Execute the Dynamic SQL
                        If Debug = 1, this step displays values for each variable in the cursor instead
                        of running the SQL
            Special Rules/Considerations:
                     1. When a SQL error is detected, it will be logged and the stored procedure
                        will be terminated and all updates for the Report/Column being processed
                        will be rolled back
                     2. In addition to the verification rules from RPT_VRFCTN_RULES table,
                        a special rule to verify the transactions which still meet the Inclusion criteria is
                        executed, once for every Report being processed
        ============================================================================================================ */
		
		var_DeleteErrorSQLString := replace(var_DeleteErrorSQLString, '.rpt_info', concat('.rpt_info_', var_ReportType_new, ''));
		var_SQLVerifyString := replace(var_SQLVerifyString, '.rpt_info', concat('.rpt_info_', var_ReportType_new, ''));
		var_SpclInclsnVrfctn := replace(var_SpclInclsnVrfctn, '.rpt_info', concat('.rpt_info_', var_ReportType_new, ''));

		var_DeleteErrorSQLString := replace(var_DeleteErrorSQLString, '.RPT_INFO', concat('.rpt_info_', var_ReportType_new, ''));
		var_SQLVerifyString := replace(var_SQLVerifyString, '.RPT_INFO', concat('.rpt_info_', var_ReportType_new, ''));
		var_SpclInclsnVrfctn := replace(var_SpclInclsnVrfctn, '.RPT_INFO', concat('.rpt_info_', var_ReportType_new, ''));

        IF par_Debug = 1 THEN
		
            INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            VALUES ('DebugMode', 'Report Verify', 'RPT_ERRORS', clock_timestamp(), current_database(), '@ReportID = ' || COALESCE(var_ReportID, '') || ' | @DeleteErrorSQLString: ' || var_DeleteErrorSQLString || ' | @ErrDesc = ' || COALESCE(var_ErrDesc, '') || ' | @PrmryVrfctnFlg =' || COALESCE(var_PrmryVrfctnFlg, '') || ' | @@VrfctnGrpCd =' || COALESCE(var_VrfctnGrpCd, ''), 'dbo.VERIFY_RPT_INFO', NULL, NULL);
			
            INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            VALUES ('DebugMode', 'Report Verify', 'RPT_ERRORS', clock_timestamp(), current_database(), '@ReportID = ' || COALESCE(var_ReportID, '') || ' | @SQLVerifyString: ' || var_SQLVerifyString || ' | @ErrDesc = ' || COALESCE(var_ErrDesc, '') || ' | @PrmryVrfctnFlg =' || COALESCE(var_PrmryVrfctnFlg, '') || ' | @@VrfctnGrpCd =' || COALESCE(var_VrfctnGrpCd, ''), 'dbo.VERIFY_RPT_INFO', NULL, NULL);
			
            INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            VALUES ('DebugMode', 'Report Verify', 'RPT_ERRORS', clock_timestamp(), current_database(), '@SpclInclsnVrfctn: ' || ' | ' || var_SpclInclsnVrfctn, 'dbo.VERIFY_RPT_INFO', NULL, NULL);
			
        ELSE
			BEGIN
               
            var_ErrCnt := 0;
            var_InclsnErrCnt := 0;

			IF ((var_CurrentReport) != (var_ReportID)) THEN
				
				EXECUTE var_DeleteErrorSQLString using
					var_ReportID;
				
				GET DIAGNOSTICS var_ErrCnt = ROW_COUNT;

				INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                    VALUES (par_ParentProcess, 'Report Verify', 'RPT_ERRORS', clock_timestamp(), current_database(), CONCAT(var_ReportID::TEXT, ' | Records Deleted From dbo.RPT_ERRORS'), 'dbo.VERIFY_RPT_INFO', var_ErrCnt, NULL);

				EXECUTE var_SpclInclsnVrfctn using 
					var_ReportID,
					var_ReportType,
					var_StartDate,
					var_EndDate,
					var_RptCntryCD,
					var_MinUnitSpnd,
					var_MinTotSpnd,
					var_RfrshCntlCD,
					var_ScndryRptOrdrCol,
					var_LstRfrshDate,
					var_LowestRuleToRun,
					var_VrfctnRuleNumber,
					var_VrfctnSQL,
					var_ErrDesc,
					var_ErrClsfctnCd,
					var_ErrImpctCd,
					var_VrfctnGrpCd,
					var_PrmryVrfctnFlg,
					var_InclsnRuleNumber,
					var_InclusionCriteriaSQL,
					var_ReportType_new;
				
				GET DIAGNOSTICS var_InclsnErrCnt = ROW_COUNT;

				INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                    VALUES (par_ParentProcess, 'Report Verify', 'RPT_ERRORS', clock_timestamp(), current_database(), CONCAT(var_ReportID::TEXT, ' | Inclusion Rule Verification'), 'dbo.VERIFY_RPT_INFO', var_InclsnErrCnt, NULL);
                END IF;

				EXECUTE var_SQLVerifyString using
					var_ReportID,
					var_ReportType,
					var_StartDate,
					var_EndDate,
					var_RptCntryCD,
					var_MinUnitSpnd,
					var_MinTotSpnd,
					var_RfrshCntlCD,
					var_ScndryRptOrdrCol,
					var_LstRfrshDate,
					var_LowestRuleToRun,
					var_VrfctnRuleNumber,
					var_VrfctnSQL,
					var_ErrDesc,
					var_ErrClsfctnCd,
					var_ErrImpctCd,
					var_VrfctnGrpCd,
					var_PrmryVrfctnFlg,
					var_InclsnRuleNumber,
					var_InclusionCriteriaSQL,
					var_ReportType_new;
				
				GET DIAGNOSTICS var_ErrCnt = ROW_COUNT;
							 
				INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
					VALUES (par_ParentProcess, 'Report Verify', 'RPT_ERRORS', clock_timestamp(), current_database(), CONCAT(var_ReportID::TEXT, ' | '::TEXT,var_ErrDesc), 'dbo.VERIFY_RPT_INFO', var_ErrCnt, NULL);
				
                EXCEPTION
                    WHEN OTHERS THEN
                        error_catch$ERROR_NUMBER := '0';
                        error_catch$ERROR_SEVERITY := '0';
                        error_catch$ERROR_LINE := '0';
                        error_catch$ERROR_PROCEDURE := 'VERIFY_RPT_INFO';
                        GET STACKED DIAGNOSTICS error_catch$ERROR_STATE = RETURNED_SQLSTATE,
                            error_catch$ERROR_MESSAGE = MESSAGE_TEXT;
							 INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                        VALUES (par_ParentProcess, 'Report Verify', 'RPT_ERRORS', clock_timestamp(), current_database(), 'ERROR: @ReportID = ' || COALESCE(var_ReportID, '') || ' | @VrfctnRuleNumber = ' || COALESCE(CAST (var_VrfctnRuleNumber AS VARCHAR(10)), '') || ' | @ErrImpctCd = ' || COALESCE(var_ErrImpctCd, '') || ' | @ErrClsfctnCd = ' || COALESCE(var_ErrClsfctnCd, '') || ' | @ErrDesc = ' || COALESCE(var_ErrDesc, '') || ' | Error Number = ' || COALESCE(CAST (error_catch$ERROR_NUMBER AS VARCHAR(10)), '') || ' | Error Line = ' || COALESCE(CAST (error_catch$ERROR_LINE AS VARCHAR(10)), '') || ' | Error Message = ' || COALESCE(error_catch$ERROR_MESSAGE, '') || ' | @SQLVerifyString = ' || COALESCE(var_SQLVerifyString, '') || ' | @InclusionCriteriaSQL = ' || COALESCE(var_InclusionCriteriaSQL, ''), 'dbo.VERIFY_RPT_INFO', NULL, NULL);
                        CLOSE error_conditions;
                        RETURN;
            END;
        END IF;
		
        var_CurrentReport := var_ReportID;
		
        FETCH NEXT FROM error_conditions INTO
			var_ReportID,
			var_ReportType,
			var_StartDate,
			var_EndDate,
			var_RptCntryCD,
			var_MinUnitSpnd,
			var_MinTotSpnd,
			var_RfrshCntlCD,
			var_ScndryRptOrdrCol,
			var_LstRfrshDate,
			var_VrfctnRuleNumber,
			var_VrfctnSQL,
			var_ErrDesc,
			var_ErrClsfctnCd,
			var_ErrImpctCd,
			var_VrfctnGrpCd,
			var_PrmryVrfctnFlg,
			var_InclsnRuleNumber,
			var_InclusionCriteriaSQL;
			
    END LOOP;
    CLOSE error_conditions;
BEGIN

		CREATE TEMPORARY TABLE bypasstrigger
        (id INTEGER);
		
        UPDATE dbo.rpt_errors AS re
        SET rcrd_create_dt = repv.rcrd_create_dt, last_updt_dt = repv.last_updt_dt, last_updt_usr = repv.last_updt_usr
        FROM dbo.rpt_errors_prev_vrsn AS repv
            WHERE (re.rpt_rcrd_id) = (repv.rpt_rcrd_id) AND (re.err_desc) = (repv.err_desc);
        DROP TABLE bypasstrigger;

    END;
BEGIN

	DELETE FROM dbo.rpt_errors
            WHERE rpt_rcrd_id IN (SELECT
                re.rpt_rcrd_id
                FROM dbo.rpt_errors AS re
                WHERE (re.err_desc) = ('Record No Longer Meets Inclusion Criteria')) AND (err_desc) <> ('Record No Longer Meets Inclusion Criteria');

    END;
    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES (par_ParentProcess, 'Report Verify', 'RPT_ERRORS', clock_timestamp(), current_database(), 'Process Ended', 'dbo.VERIFY_RPT_INFO', NULL, NULL);

END;
$BODY$;
ALTER PROCEDURE dbo.verify_rpt_info_type(integer, character varying, character varying)
    OWNER TO pgadmin;
