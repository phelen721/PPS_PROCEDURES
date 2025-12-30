-- PROCEDURE: dbo.update_rpt_info(integer, text, text, text, text, text)

-- DROP PROCEDURE IF EXISTS dbo.update_rpt_info(integer, text, text, text, text, text);

CREATE OR REPLACE PROCEDURE dbo.update_rpt_info(
	IN par_debug integer DEFAULT NULL::integer,
	IN par_updtgrpcd text DEFAULT NULL::text,
	IN par_singlereportid text DEFAULT NULL::text,
	IN par_singlecolnm text DEFAULT NULL::text,
	IN par_parentprocess text DEFAULT NULL::text,
	IN par_loglevel text DEFAULT NULL::text)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    var_ReportID TEXT DEFAULT NULL;
    var_ReportType TEXT DEFAULT NULL;
    var_StartDate TEXT DEFAULT NULL;
    var_EndDate TEXT DEFAULT NULL;
    var_RptCntryCD TEXT DEFAULT NULL;
    var_MinUnitSpnd NUMERIC(12, 2) DEFAULT NULL;
    var_MinTotSpnd NUMERIC(12, 2) DEFAULT NULL;
    var_RfrshCntlCD TEXT DEFAULT NULL;
    var_ScndryRptOrdrCol TEXT DEFAULT NULL;
    var_LstRfrshDate TEXT DEFAULT NULL;
    var_LowestRuleToRun TEXT DEFAULT '1-DEV';
    var_RuleNumber INTEGER DEFAULT 0;
    var_DrctMapClmnNm TEXT;
    var_UpdtSQL TEXT;
    var_UpdtColNm TEXT DEFAULT NULL;
    var_UnRstrctdUpdtFlg TEXT DEFAULT NULL;
    var_InsertUpdtRqstSQLString TEXT;
    var_UpdateSQLString TEXT;
    var_OverrideSQLString TEXT;
    var_CustOverrideSQLString TEXT;
    var_UpdtRqstStatusSQLString TEXT;
    var_UpdateRqstCnt NUMERIC(12, 2) DEFAULT NULL;
    var_UpdateCnt NUMERIC(12, 2) DEFAULT NULL;
    var_OverrideCnt NUMERIC(12, 2) DEFAULT NULL;
    var_CustOverrideCnt NUMERIC(12, 2) DEFAULT NULL;
    var_ParmDefinition TEXT;
    var_InsertUpdtRqstErrorMsg TEXT DEFAULT NULL;
    var_UpdateSQLErrorMsg TEXT DEFAULT NULL;
    var_CustOverrideSQLErrorMsg TEXT DEFAULT NULL;
    var_OverrideSQLErrorMsg TEXT DEFAULT NULL;
    var_UpdtRqstStatusSQLErrorMsg TEXT DEFAULT NULL;
    var_CurrentReport TEXT DEFAULT 'Initial';
    var_CharColLength TEXT DEFAULT '';
	var_EndCntOut INTEGER DEFAULT 0;
    var_UpdateStatsFlag TEXT DEFAULT NULL;

    update_columns CURSOR FOR
    SELECT
		rc.RPT_ID,
		rc.RPT_TYPE,
		rc.RPT_STRT_DT,
		rc.RPT_END_DT,
		rc.RPT_CNTRY_CD,
		rc.MIN_UNIT_SPND,
		rc.MIN_TOT_SPND,
		rc.RFRSH_CNTL_CD,
		rc.SCNDRY_RPT_ORDR_COLS,
		COALESCE(
			rc.LST_RFRSH_DT,
			clock_timestamp()
		),
		rur.RULE_NBR,
		rur.UPDT_COL_NM,
		rur.DRCT_MAP_CLMN_NM,
		rur.UPDT_SQL,
		COALESCE(rur.UNRSTRCTD_UPDT_FLG, 'N')
	FROM
	dbo.rpt_cntrl AS rc
	INNER JOIN dbo.rpt_update_rules AS rur
		ON rur.RPT_TYPE = rc.RPT_TYPE
	WHERE
	rc.RUN_FLG = 'Y'
	AND rc.RFRSH_CNTL_CD <> 'Suspend Report Processing'
	AND rur.UPDT_GRP_CD = par_UpdtGrpCD :: TEXT
	AND rur.RULE_STRT_DT <= rc.RPT_END_DT
	AND rur.RULE_END_DT >= rc.RPT_STRT_DT
	AND rur.ENVRNMNT_LVL_CD >= var_LowestRuleToRun :: TEXT
	AND rc.RPT_ID = CASE WHEN par_SingleReportID IS NOT NULL THEN par_SingleReportID ELSE rc.RPT_ID END
	AND rur.UPDT_COL_NM = CASE WHEN par_SingleColNm IS NOT NULL THEN par_SingleColNm ELSE rur.UPDT_COL_NM END
		AND EXISTS (
		SELECT
		1
		FROM
		dbo.rpt_info AS ri
		WHERE
		ri.RPT_ID = rc.RPT_ID
	)
	AND NOT EXISTS (
    SELECT
      1
    FROM
      dbo.rpt_update_rules AS rur_in
    WHERE
      rur_in.RPT_TYPE = rur.RPT_TYPE
      AND rur_in.UPDT_COL_NM = rur.UPDT_COL_NM
      AND rur_in.RULE_STRT_DT <= rc.RPT_END_DT
      AND rur_in.RULE_END_DT >= rc.RPT_STRT_DT
      AND rur_in.ENVRNMNT_LVL_CD >= var_LowestRuleToRun :: VARCHAR
      AND rur_in.ENVRNMNT_LVL_CD < rur.ENVRNMNT_LVL_CD
  )
  AND NOT EXISTS (
    SELECT
      1
    FROM
      dbo.rpt_update_rules AS rur_in
    WHERE
      rur_in.RPT_TYPE = rur.RPT_TYPE
      AND rur_in.UPDT_COL_NM = rur.UPDT_COL_NM
      AND rur_in.RULE_STRT_DT <= rc.RPT_END_DT
      AND rur_in.RULE_END_DT >= rc.RPT_STRT_DT
      AND rur_in.ENVRNMNT_LVL_CD >= var_LowestRuleToRun :: VARCHAR
      AND rur_in.RULE_STRT_DT > rur.RULE_STRT_DT
  )
ORDER BY
  rc.RPT_ID DESC NULLS FIRST,
  rur.PRCSNG_SEQ_NBR NULLS FIRST;

    error_catch$ERROR_NUMBER TEXT;
    error_catch$ERROR_SEVERITY TEXT;
    error_catch$ERROR_STATE TEXT;
    error_catch$ERROR_LINE TEXT;
    error_catch$ERROR_PROCEDURE TEXT;
    error_catch$ERROR_MESSAGE TEXT;

BEGIN
    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES (par_ParentProcess, 'Report Update - ' || par_UpdtGrpCD, 'RPT_INFO', clock_timestamp(), current_database(), 'Process Started', 'ACT_OWNER.UPDATE_RPT_INFO', NULL, NULL);

	/* ======================================================================================================== */
    /* Process Name:  UPDATE_RPT_INFO */
    /* */
    /* Author:        Clark D Wilson */
    /* */
    /* Purpose:       To provide appropriate values for the fields in the RPT_INFO table based on */
    /* report update rules. */
    /* Update of records in the RPT_INFO table can be run for any specified Report/Column */
    /* or can be run for all Reports/Columns */
    /* */
    /* Process Flow within this module: */
    /* Step 1:  Initialization - Choose the environment level and declare variables */
    /* Step 2:  Choose Reports/Columns to run and their Update Rules */
    /* Step 3:  Update report records for each selected Report/Column */
    /* (a)  Build Update and Override SQL for the selected Report/Column */
    /* (b)  Execute the Dynamic SQL */
    /* */
    /* Special Rules/Considerations: */
    /* 1.This software provides option to either run a desired Report/Column or to run */
    /* all the Reports/Columns in a batch. */
    /* 2.For every report that is to be processed, the update rules are defined */
    /* in the table RPT_UPDATE_RULES. Records will only be updated that satisfy the */
    /* above update criteria and that have changed in value as a result. */
    /* 3.Rules are processed in a specific order based upon the sequence number */
    /* provided by rule record. */
    /* 4.Defining, Opening and Fetching base records into Cursor is handled within a TRY CATCH Block */
    /* So that the UPDATE process is triggered only when the cursor returns any records. */
    /* This would capture errors related to table availability and accessibility and */
    /* logs a message into LOG table. */
    /* */
    /* Change Log */
    /* */
    /* Change Date    Person making change       CR Number         Description of Change */
    /* --------------------------------------------------------------------------------------------------------------------------------------------------------- */
    /* 1-May-2015    Clark D Wilson              CHG0033509        Initial Development */
    /* 15-Nov-2015   Balie                       CHG0049360        Updated Short Description in log  table entry to include */
    /* Verification Group Code */
    /* Modified the dynamic SQL for update and override to adapt */
    /* new structure of RPT_OVERRIDES table. */
    /* 14-Dec-2015   Jeff Volz                   CHG               Changing update order to rc.RPT_ID Descending, rur.PRCSNG_SEQ_NBR Ascending */
    /* 11-May-2016   Balakrishnan Sakthivel      CHG0224300        Bug Fix - Overrides to VARCHAR columns were limited to 30 characters by default. */
    /* The character override values will now be limited to the length of the field being overridden. */
    /* Removed Unused variable @ColmnDataType */
    /* 19-Sep-2016  Rahul Thakur                 CHG0982661        If the value chosen was based on an Override, then update this field on the */
    /* record instead the update should always be applied if it has changed. */
    /* 1-Dec-2016   Balie                        CHG0780895        Prohibited Updates to Reports with refresh control code is 'Suspend Report Processing' */
    /* Added capability to process update requests for a particular report record */
    /* Added capability to perform Customer level overrides */
    /* Revised meaning and name of refresh control code values in applying updates */
    /* Added parameter to control execution of database statistics */
    /* Added functionality to exclude processing reports that do not have any record in RPT_INFO */
    /* 11-Jan-2017  Balie                        CHG0780895        Fixed a bug that stops updates from happening when an active 'Report Customer' overide is available */
    /* for the same report record id, but for a different column. */
    /* 16-Jan-2017  Balie                        CHG0780895        Fixed a bug that caused updates to be performed always when Refresh Control code is set to */
    /* 'Lock with Consent Update'. Added new exclusion condition to disregard updates in this case, */
    /* unless the consent has actually changed. */
    /* 15-May-2017	Jeff Volz					 CHG1090088		   Fixed bug which caused update request records to be processed in the pre-verify phase */
    /* but not the post-verify phase.  All update request records will now move to Processed */
    /* status only when this stored procedure is run in Post-Verify phase. */
    /* Fixed bug that prevents multiple customer-level overrides from being processed; under */
    /* current code, only the column with the most recent create date is being processed. */
    /* 24-May-2017  Rahul Thakur				 CHG1085942		   Updated the cursor selection logic to add RUN_FLAG = 'Y' from RPT_CRNTL table in order to skip */
    /* processing suspended Report IDs */
    /* 20-Feb-2019  Anand Somaiya				 CHG1382493		   Replace a code with a "dbo.GetLowestRuleToRun" to get an Environment Level */
    /* ============================================================================================================================================================ */
    /* ======================================================================================================== */
    /* Step 1:  Initialization - Choose the Environment Level and Declare variables */
    /* ======================================================================================================== */

/* 15-FEB-2023   Rahul Thakur                                        Migration to Postgres    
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

    /*
    [7811 - Severity CRITICAL - PostgreSQL doesn't support the @@SERVERNAME function. Review the converted code to make sure that the user-defined function produces the same results as the source code.]
    SET @LowestRuleToRun = (SELECT dbo.GetLowestRuleToRun(@@SERVERNAME))
    */
	
	
	
    var_ParmDefinition := '
							@ReportID 		    VARCHAR (50),
							@ReportType		    VARCHAR (50),
							@StartDate 		    VARCHAR(50),
							@EndDate 		    VARCHAR(50),
							@RptCntryCD 	    VARCHAR(2),
							@MinUnitSpnd 	    NUMERIC(12, 2),
							@MinTotSpnd 	    NUMERIC(12, 2),
							@RfrshCntlCD	    VARCHAR (50),
							@ScndryRptOrdrCol VARCHAR(500),
							@LstRfrshDate     VARCHAR(50),
							@LowestRuleToRun  VARCHAR(50),
							@UpdtColNm        VARCHAR(100),
							@UnRstrctdUpdtFlg VARCHAR (2),
              @UpdateRqstCnt    NUMERIC(12, 2) OUTPUT,
							@UpdateCnt 		    NUMERIC(12, 2) OUTPUT,
              @CustOverrideCnt 	NUMERIC(12, 2) OUTPUT,
							@OverrideCnt 	    NUMERIC(12, 2) OUTPUT';

    --IF (SELECT
    --    CURSOR_STATUS('global', 'Update_columns')) >= - 1 THEN
    --    IF (SELECT
    --        CURSOR_STATUS('global', 'Update_columns')) > - 1 THEN
    --        CLOSE update_columns;
    --    END IF;
    --END IF;
    /* ======================================================================================================== */
    /* Step 2:  Choose Reports/Columns to run and their Update Rules */
    /* Select Latest Starting Rule that is effective within the report start and end date. */
    /* In addition we must choose a rule that is appropriate for the environment */
    /* that you are running in. */
    /* ======================================================================================================== */

    BEGIN
        OPEN update_columns;
        FETCH NEXT FROM update_columns INTO var_ReportID, var_ReportType, var_StartDate, var_EndDate, var_RptCntryCD, var_MinUnitSpnd, 
		var_MinTotSpnd, var_RfrshCntlCD, var_ScndryRptOrdrCol, var_LstRfrshDate, var_RuleNumber, var_UpdtColNm, var_DrctMapClmnNm, var_UpdtSQL, var_UnRstrctdUpdtFlg;
        
				
		/* ======================================================================================================== */
        /* Step 3:  Update records for each selected Report/Column */
        /* */
        /* Special Rules/Considerations: */
        /* 1) All variables used in this process are retrieved from the RPT_CNTRL, RPT_UPDATE_RULES, */
        /* RPT_OVERRIDES tables OR from Input parameters. */
        /* 2) Some rules will be applied to report records regardless of their status when the Unrestricted */
        /* Update Flag on the rule is set to 'Y'. */
        /* 3) The dynamic SQL will be generated based on the presence of a Direct Mapping Column */
        /* OR the presence of a Update SQL */
        /* ======================================================================================================== */
        
		/*EXCEPTION
            WHEN OTHERS THEN
                error_catch$ERROR_NUMBER := '0';
                error_catch$ERROR_SEVERITY := '0';
                error_catch$ERROR_LINE := '0';
                error_catch$ERROR_PROCEDURE := 'UPDATE_RPT_INFO';
                GET STACKED DIAGNOSTICS error_catch$ERROR_STATE = RETURNED_SQLSTATE,
                    error_catch$ERROR_MESSAGE = MESSAGE_TEXT;
                --INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                --VALUES (par_ParentProcess, 'Report Update - ' || par_UpdtGrpCD, NULL, clock_timestamp(), current_database(), 'ERROR :' || ' | Error Number = ' || COALESCE(CAST (error_catch$ERROR_NUMBER AS VARCHAR(10)), '') || ' | Error Line = ' || COALESCE(CAST (error_catch$ERROR_LINE AS VARCHAR(10)), '') || ' | Error Message = ' || COALESCE(error_catch$ERROR_MESSAGE, ''), 'ACT_OWNER.UPDATE_RPT_INFO', NULL, NULL);
                
				
				RETURN; */
    END;

    /*WHILE (CASE FOUND::INT
        WHEN 0 THEN - 1
        ELSE 0
    END) = 0 */
	
	LOOP
	
	EXIT WHEN var_ReportID IS NULL;
	--Raise Notice 'var_ReportID : %,var_UpdtColNm : %',var_ReportID,var_UpdtColNm;
	
		/* ======================================================================================================== */
        /* Step 3(a):  Build Update and Override SQL for the selected Reports/Columns */
        /* Special Rules/Considerations: */
        /* 1) In override SQL the value for columns of different data types are converted into VARCHAR */
        /* Implicit type conversion of SQL Server would convert the values into appropriate datatypes */
        /* 2) Option to NULLify a column via overrides takes precedence over any value supplied for that column */
        /* ======================================================================================================== */
        var_InsertUpdtRqstSQLString := 'INSERT INTO dbo.RPT_RCRD_UPDT_RQSTS (RPT_RCRD_ID,
                                     RCRD_UPDT_SCOPE_CD,
                                     UPDT_RQST_STATUS_CD,
                                     UPDT_RQST_RSN_TXT,
                                     RCRD_CREATE_DT,
                                     UPDT_RQST_REQUESTER_ID)
                   (SELECT DISTINCT ro.RPT_RCRD_ID,
                           ''Customer-Fields-Only'' AS RCRD_UPDT_SCOPE_CD,
                           ''Approved'' AS UPDT_RQST_STATUS_CD,
                           ''Requested as a result of a Customer ID Override in order to keep all customer fields in line with changed Customer ID''
                              AS UPDT_RQST_RSN_TXT,
                           clock_timestamp() AS RCRD_CREATE_DT,
                           ''System Created'' AS UPDT_RQST_REQUESTER_ID
                      FROM dbo.RPT_OVERRIDES ro
                           LEFT OUTER JOIN
                           (SELECT RPT_RCRD_ID,
                                   MAX (RCRD_PRCSSD_DT) OVER (PARTITION BY RPT_RCRD_ID)
                                      AS MAX_RCRD_PRCSSD_DT
                              FROM dbo.RPT_RCRD_UPDT_RQSTS) rrur
                              ON ro.RPT_RCRD_ID = rrur.RPT_RCRD_ID
                     WHERE     ro.RPT_RCRD_ID LIKE ''' || var_ReportID || '%''
                           AND ro.OVR_COL_NM = ''CUST_ID''
                           AND ro.OVR_STATUS_CD = ''Approved''
                           AND ro.OVR_CREATE_DT > COALESCE(rrur.MAX_RCRD_PRCSSD_DT, ''1/1/1960'')
                           AND NOT EXISTS (SELECT 1
                                             FROM dbo.RPT_RCRD_UPDT_RQSTS rrur_in
                                            WHERE rrur_in.RPT_RCRD_ID = rrur.RPT_RCRD_ID
                                              AND rrur_in.UPDT_RQST_STATUS_CD = ''Approved''
                                              AND rrur_in.RCRD_UPDT_SCOPE_CD = ''Customer-Fields-Only''))' ;
											  --|| ' SET @UpdateRqstCnt = (select @@ROWCOUNT)';

        IF var_DrctMapClmnNm IS NOT NULL AND LOWER(var_DrctMapClmnNm) != LOWER('') THEN
            var_UpdateSQLString := 'UPDATE dbo.RPT_INFO riu
                  				     SET ' || var_UpdtColNm || ' = UpdateData.DirectUPDT_VAL,
                  				          LST_UPDT_DT = clock_timestamp()
                  				     FROM 
									 (
									 SELECT ri.RPT_RCRD_ID, ' || var_DrctMapClmnNm || ' AS DirectUPDT_VAL
									 FROM
									 dbo.RPT_INFO ri
                  					   LEFT OUTER JOIN dbo.CUST_GENL_INFO cgi
                  							     ON   ri.CUST_ID = cgi.CUST_ID
                  							      AND ri.CUST_RCRD_TYP_CD = cgi.RCRD_TYP_CD
                  					   LEFT OUTER JOIN dbo.SPND_INFO si
                  							   ON     si.SPND_ID = ri.SPND_ID
                    					WHERE ri.RPT_ID = ''' || var_ReportID || '''
                    						  AND CASE
                    									WHEN ' || var_DrctMapClmnNm || ' IS NULL AND ri.' || var_UpdtColNm || ' IS NULL
                    									THEN ''Exclude''
                    									WHEN ' || var_DrctMapClmnNm || ' = ri.' || var_UpdtColNm || '
                    									THEN ''Exclude''
                                      WHEN EXISTS ( SELECT 1 FROM dbo.RPT_RCRD_UPDT_RQSTS rrur
                                                     WHERE rrur.RPT_RCRD_ID = ri.RPT_RCRD_ID
                                                       AND rrur.RCRD_UPDT_SCOPE_CD = ''Customer-Fields-Only''
                                                       AND rrur.UPDT_RQST_STATUS_CD = ''Approved''
                                                       AND ''' || var_UpdtColNm || ''' IN
                                                              (SELECT CD_FLD_VAL FROM dbo.PPS_CODE_VALUES
                                                                WHERE CD_FLD_NM = ''CUSTOMER_FIELD_NM''
                                                                  AND STATUS_CD = ''Active''))
                                      THEN ''Include''
                                      WHEN EXISTS ( SELECT 1 FROM dbo.RPT_RCRD_UPDT_RQSTS rrur
                                                     WHERE rrur.RPT_RCRD_ID = ri.RPT_RCRD_ID
                                                       AND rrur.RCRD_UPDT_SCOPE_CD = ''All-Fields''
                                                       AND rrur.UPDT_RQST_STATUS_CD = ''Approved'')
                                      THEN ''Include''
                    									WHEN ''' || var_UnRstrctdUpdtFlg || ''' = ''Y''
                    									THEN ''Include''
                    									WHEN ''' || var_RfrshCntlCD || ''' = ''Lock with Consent Update''
                    										   
															   AND ri.AGG_TYP_LST_UPDT_DT >=  ''' || var_LstRfrshDate || '''
                    									THEN ''Include''
                    									WHEN ''' || var_RfrshCntlCD || ''' = ''Lock with Consent Update''
                    									THEN ''Exclude''
                    									WHEN ''' || var_RfrshCntlCD || ''' = ''Lock with No Automatic Adds or Updates''
                    									THEN ''Exclude''
                    									WHEN ''' || var_RfrshCntlCD || ''' = ''Partial Lock Submitted Records Only''
                                           AND ri.STATUS_CD = ''Submitted''
                    									THEN ''Exclude''
                    									ELSE ''Include''
                    								END = ''Include''';
            var_UpdateSQLString := var_UpdateSQLString || '
                    						  AND NOT EXISTS
                    							(SELECT 1
                    							   FROM dbo.RPT_OVERRIDES ro_rpt
                    							  WHERE     ro_rpt.RPT_RCRD_ID = ri.RPT_RCRD_ID
                    									AND ro_rpt.OVR_COL_NM = ''' || var_UpdtColNm || '''
                    									AND ro_rpt.OVR_STATUS_CD = ''Approved''
                                      AND ro_rpt.OVR_TYPE = ''Report Record'')
                    						  AND NOT EXISTS
                    							(SELECT 1
                    							   FROM dbo.RPT_OVERRIDES ro_cust
                    							  WHERE     ro_cust.RPT_ID = ri.RPT_ID
                                      AND ro_cust.CUST_ID = ri.CUST_ID
                    									AND ro_cust.OVR_COL_NM = ''' || var_UpdtColNm || '''
                    									AND ''' || var_UpdtColNm || ''' IN
                                          (SELECT CD_FLD_VAL
                                             FROM dbo.PPS_CODE_VALUES
                                            WHERE CD_FLD_NM = ''CUSTOMER_FIELD_NM''
                                              AND STATUS_CD = ''Active'')
                    									AND ro_cust.OVR_STATUS_CD = ''Approved''
                                      AND ro_cust.OVR_TYPE = ''Report Customer'')) UpdateData
									  WHERE riu.RPT_RCRD_ID = UpdateData.RPT_RCRD_ID
									  ' ;
									  --|| ' SET @UpdateCnt = (select @@ROWCOUNT)';
        ELSE
		
            var_UpdateSQLString := 'UPDATE dbo.RPT_INFO riu
                				   SET ' || var_UpdtColNm || ' = UpdateData.UPDT_VAL,
                				        LST_UPDT_DT = clock_timestamp()
										FROM
										(SELECT ri.RPT_RCRD_ID, UPDT_SELECT.UPDT_VAL
                				  FROM dbo.RPT_INFO ri
                					   INNER JOIN ' || var_UpdtSQL || '
                							   ON     UPDT_SELECT.RPT_RCRD_ID = ri.RPT_RCRD_ID
                							  AND CASE
                										WHEN UPDT_SELECT.UPDT_VAL IS NULL AND ri.' || var_UpdtColNm || ' IS NULL
                										THEN ''Exclude''
                										WHEN UPDT_SELECT.UPDT_VAL = ri.' || var_UpdtColNm || '
                										THEN ''Exclude''
                                    WHEN EXISTS ( SELECT 1 FROM dbo.RPT_RCRD_UPDT_RQSTS rrur
                                                   WHERE rrur.RPT_RCRD_ID = ri.RPT_RCRD_ID
                                                     AND rrur.RCRD_UPDT_SCOPE_CD = ''Customer-Fields-Only''
                                                     AND rrur.UPDT_RQST_STATUS_CD = ''Approved''
                                                     AND ''' || var_UpdtColNm || ''' IN
                                                            (SELECT CD_FLD_VAL FROM dbo.PPS_CODE_VALUES
                                                              WHERE CD_FLD_NM = ''CUSTOMER_FIELD_NM''
                                                                AND STATUS_CD = ''Active''))
                                    THEN ''Include''
                                    WHEN EXISTS ( SELECT 1 FROM dbo.RPT_RCRD_UPDT_RQSTS rrur
                                                   WHERE rrur.RPT_RCRD_ID = ri.RPT_RCRD_ID
                                                     AND rrur.RCRD_UPDT_SCOPE_CD = ''All-Fields''
                                                     AND rrur.UPDT_RQST_STATUS_CD = ''Approved'')
                                    THEN ''Include''
                										WHEN ''' || var_UnRstrctdUpdtFlg || ''' = ''Y''
                										THEN ''Include''
                										WHEN ''' || var_RfrshCntlCD || ''' = ''Lock with Consent Update''
                											   
															   AND ri.AGG_TYP_LST_UPDT_DT >=  ''' || var_LstRfrshDate || '''
                										THEN ''Include''
                    								WHEN ''' || var_RfrshCntlCD || ''' = ''Lock with Consent Update''
                    								THEN ''Exclude''
                										WHEN ''' || var_RfrshCntlCD || ''' = ''Lock with No Automatic Adds or Updates''
                										THEN ''Exclude''
                										WHEN ''' || var_RfrshCntlCD || ''' = ''Partial Lock Submitted Records Only''
                                         AND ri.STATUS_CD = ''Submitted''
                										THEN ''Exclude''
                										ELSE ''Include''
                									END = ''Include''
                					WHERE ri.RPT_ID = ''' || var_ReportID || '''
                						  AND NOT EXISTS
                							(SELECT 1
                							   FROM dbo.RPT_OVERRIDES ro_rpt
                							  WHERE     ro_rpt.RPT_RCRD_ID = ri.RPT_RCRD_ID
                									AND ro_rpt.OVR_COL_NM = ''' || var_UpdtColNm || '''
                									AND ro_rpt.OVR_STATUS_CD = ''Approved''
                                  AND ro_rpt.OVR_TYPE = ''Report Record'')
                						  AND NOT EXISTS
                							(SELECT 1
                							   FROM dbo.RPT_OVERRIDES ro_cust
                							  WHERE     ro_cust.RPT_ID = ri.RPT_ID
                                  AND ro_cust.CUST_ID = ri.CUST_ID
                    							AND ro_cust.OVR_COL_NM = ''' || var_UpdtColNm || '''
                									AND ro_cust.OVR_STATUS_CD = ''Approved''
                                  AND ro_cust.OVR_TYPE = ''Report Customer''
                									AND ''' || var_UpdtColNm || ''' IN
                                      (SELECT CD_FLD_VAL
                                         FROM dbo.PPS_CODE_VALUES
                                        WHERE CD_FLD_NM = ''CUSTOMER_FIELD_NM''
                                          AND STATUS_CD = ''Active''))) UpdateData
										  WHERE riu.RPT_RCRD_ID = UpdateData.RPT_RCRD_ID' ;
										  --|| ' SET @UpdateCnt = (select @@ROWCOUNT)';

        END IF;
        /*
        [7774 - Severity CRITICAL - AWS SCT can't convert arithmetic operations with mixed types of operands. Revise your code to use cast operands to the expected type, and try again.]
        SET @CharColLength =
                        (SELECT cast (c.MAX_LENGTH / 2 AS VARCHAR (50))
                           FROM sys.tables AS t
                                INNER JOIN sys.columns c ON t.OBJECT_ID = c.OBJECT_ID
                          WHERE t.NAME = 'RPT_INFO' AND c.NAME = @UpdtColNm)
        */

		var_CharColLength := '500';

        var_CustOverrideSQLString := 'UPDATE dbo.RPT_INFO 
    				         SET ' || var_UpdtColNm || ' = 
        									CASE
        											  WHEN COALESCE (ro.NULL_FLG, ''N'') = ''Y''
        												THEN NULL
        											  WHEN ro.CHAR_COL_VAL IS NOT NULL
        												THEN CAST(ro.CHAR_COL_VAL AS VARCHAR(' || var_CharColLength || '))
        											  WHEN ro.DCML_COL_VAL IS NOT NULL
        												THEN CAST(ro.DCML_COL_VAL AS VARCHAR)
        											  WHEN ro.INT_COL_VAL IS NOT NULL
        												THEN CAST(ro.INT_COL_VAL AS VARCHAR)
        											  WHEN ro.DT_TIM_COL_VAL IS NOT NULL
        												THEN CAST(ro.DT_TIM_COL_VAL AS VARCHAR)
        											  WHEN ro.DT_COL_VAL IS NOT NULL
        												THEN CAST(ro.DT_COL_VAL AS VARCHAR)
        									END,
        						   LST_UPDT_DT = clock_timestamp()
        					  FROM dbo.RPT_INFO ri
        						   INNER JOIN dbo.RPT_OVERRIDES ro
        							       ON ro.RPT_ID = ri.RPT_ID
                            AND ro.CUST_ID = ri.CUST_ID
          									AND ro.OVR_STATUS_CD = ''Approved''
                            AND ro.OVR_TYPE = ''Report Customer''
                            AND ro.OVR_COL_NM = ''' || var_UpdtColNm || '''
          									AND ''' || var_UpdtColNm || ''' IN 
                                (SELECT CD_FLD_VAL 
                                   FROM dbo.PPS_CODE_VALUES 
                                  WHERE CD_FLD_NM = ''CUSTOMER_FIELD_NM'' 
                                    AND STATUS_CD = ''Active'')
             								AND CASE
            										WHEN COALESCE(CAST(ri.' || var_UpdtColNm || ' AS VARCHAR(4000)), ''~~~'')  = 
            										COALESCE(
            											CASE
            													  WHEN COALESCE (ro.NULL_FLG, ''N'') = ''Y''
            													  THEN NULL
            													  WHEN ro.CHAR_COL_VAL IS NOT NULL
            													  THEN CAST(ro.CHAR_COL_VAL AS VARCHAR(' || var_CharColLength || '))
            													  WHEN ro.DCML_COL_VAL IS NOT NULL
            													  THEN CAST(ro.DCML_COL_VAL AS VARCHAR)
            													  WHEN ro.INT_COL_VAL IS NOT NULL
            													  THEN CAST(ro.INT_COL_VAL AS VARCHAR)
            													  WHEN ro.DT_TIM_COL_VAL IS NOT NULL
            													  THEN CAST(ro.DT_TIM_COL_VAL AS VARCHAR)
            													  WHEN ro.DT_COL_VAL IS NOT NULL
            													  THEN CAST(ro.DT_COL_VAL AS VARCHAR)
            											END
            										,''~~~'')
            										THEN ''Exclude''
            										ELSE ''Include''
            									END = ''Include''
        						  AND NOT EXISTS
        							(SELECT 1
        							   FROM dbo.RPT_OVERRIDES ro_rpt
        							  WHERE ro_rpt.RPT_RCRD_ID = ri.RPT_RCRD_ID
        									AND ro_rpt.OVR_COL_NM = ''' || var_UpdtColNm || '''
        									AND ro_rpt.OVR_STATUS_CD = ''Approved''
                          AND ro_rpt.OVR_TYPE = ''Report Record'')
        								 AND NOT EXISTS
        											(SELECT 1
        											   FROM dbo.RPT_OVERRIDES ro_in
        											  WHERE ro_in.RPT_ID = ri.RPT_ID
														    AND ro_in.CUST_ID = ri.CUST_ID
        													AND ro_in.OVR_TYPE = ''Report Customer''
															AND ro_in.OVR_COL_NM = ''' || var_UpdtColNm || '''
        													AND ro_in.OVR_STATUS_CD = ''Approved''
        													AND ro_in.OVR_CREATE_DT > ro.OVR_CREATE_DT)
        						WHERE ri.RPT_ID = ''' || var_ReportID || '''' ;
								--|| ' SET @CustOverrideCnt = (select @@ROWCOUNT)';
        var_OverrideSQLString := 'UPDATE dbo.RPT_INFO 
    				         SET ' || var_UpdtColNm || ' = 
    									CASE
    											  WHEN COALESCE (ro.NULL_FLG, ''N'') = ''Y''
    												THEN NULL
    											  WHEN ro.CHAR_COL_VAL IS NOT NULL
    												THEN CAST(ro.CHAR_COL_VAL AS VARCHAR(' || var_CharColLength || '))
    											  WHEN ro.DCML_COL_VAL IS NOT NULL
    												THEN CAST(ro.DCML_COL_VAL AS VARCHAR)
    											  WHEN ro.INT_COL_VAL IS NOT NULL
    												THEN CAST(ro.INT_COL_VAL AS VARCHAR)
    											  WHEN ro.DT_TIM_COL_VAL IS NOT NULL
    												THEN CAST(ro.DT_TIM_COL_VAL AS VARCHAR)
    											  WHEN ro.DT_COL_VAL IS NOT NULL
    												THEN CAST(ro.DT_COL_VAL AS VARCHAR)
    									END,
    						   LST_UPDT_DT = clock_timestamp()
        					  FROM dbo.RPT_INFO ri
        						   INNER JOIN dbo.RPT_OVERRIDES ro
        							       ON     ro.RPT_RCRD_ID = ri.RPT_RCRD_ID
        						              AND ro.OVR_COL_NM = ''' || var_UpdtColNm || '''
         								AND CASE
        										WHEN COALESCE(CAST(ri.' || var_UpdtColNm || ' AS VARCHAR(4000)), ''~~~'')  = 
        										COALESCE(
        											CASE
        													  WHEN COALESCE (ro.NULL_FLG, ''N'') = ''Y''
        													  THEN NULL
        													  WHEN ro.CHAR_COL_VAL IS NOT NULL
        													  THEN CAST(ro.CHAR_COL_VAL AS VARCHAR(' || var_CharColLength || '))
        													  WHEN ro.DCML_COL_VAL IS NOT NULL
        													  THEN CAST(ro.DCML_COL_VAL AS VARCHAR)
        													  WHEN ro.INT_COL_VAL IS NOT NULL
        													  THEN CAST(ro.INT_COL_VAL AS VARCHAR)
        													  WHEN ro.DT_TIM_COL_VAL IS NOT NULL
        													  THEN CAST(ro.DT_TIM_COL_VAL AS VARCHAR)
        													  WHEN ro.DT_COL_VAL IS NOT NULL
        													  THEN CAST(ro.DT_COL_VAL AS VARCHAR)
        											END
        										,''~~~'')
        										THEN ''Exclude''
        										ELSE ''Include''
        									END = ''Include''
                         AND ro.OVR_TYPE = ''Report Record''
        								 AND ro.OVR_STATUS_CD = ''Approved''
        								 AND NOT EXISTS
        											(SELECT 1
        											   FROM dbo.RPT_OVERRIDES ro_in
        											  WHERE ro_in.RPT_RCRD_ID = ri.RPT_RCRD_ID
        													AND ro_in.OVR_COL_NM = ro.OVR_COL_NM
                                  AND ro_in.OVR_TYPE = ''Report Record''
        													AND ro_in.OVR_STATUS_CD = ''Approved''
        													AND ro_in.OVR_CREATE_DT > ro.OVR_CREATE_DT)
        						WHERE ri.RPT_ID = ''' || var_ReportID || '''' ;
								--|| ' SET @OverrideCnt = (select @@ROWCOUNT)';
        var_UpdtRqstStatusSQLString := 'UPDATE dbo.RPT_RCRD_UPDT_RQSTS
                      SET UPDT_RQST_STATUS_CD = ''Processed'',
                          RCRD_PRCSSD_DT = clock_timestamp()
                    WHERE UPDT_RQST_STATUS_CD = ''Approved''
					AND ''' || par_UpdtGrpCD || '''  = ''Post-Verify''
                      AND RPT_RCRD_ID IN 
                            (SELECT RPT_RCRD_ID
                               FROM dbo.RPT_INFO ri
                              WHERE ri.RPT_ID = ''' || var_ReportID || ''')';
        /* ======================================================================================================== */
        /* Step 3(b):  Execute the Dynamic SQL */
        /* If Debug = 1, this step displays values for each variable in the cursor */
        /* instead of running the SQL */
        /* Special Rules/Considerations: */
        /* 1. When a SQL error is detected, it will be logged and the stored procedure will be */
        /* terminated and all updates for the Report/Column being processed will be rolled back */
        /* ======================================================================================================== */

        IF par_Debug = 1 THEN
            INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            VALUES ('DebugMode', 'Report Update - ' || par_UpdtGrpCD, 'RPT_INFO', clock_timestamp(), current_database(), ' | ReportID: ' || COALESCE(var_ReportID, '') || ' | Update Column: ' || var_UpdtColNm || ' | Insert Update Requests SQL: ' || var_InsertUpdtRqstSQLString, 'ACT_OWNER.UPDATE_RPT_INFO', NULL, NULL);
            INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            VALUES ('DebugMode', 'Report Update - ' || par_UpdtGrpCD, 'RPT_INFO', clock_timestamp(), current_database(), ' | ReportID: ' || COALESCE(var_ReportID, '') || ' | Update Column: ' || var_UpdtColNm || ' | Update SQL: ' || var_UpdateSQLString || ' | Rule Number: ' || CAST (var_RuleNumber AS VARCHAR(30)), 'ACT_OWNER.UPDATE_RPT_INFO', NULL, NULL);
            --INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            --VALUES ('DebugMode', 'Report Update - ' || par_UpdtGrpCD, 'RPT_INFO', clock_timestamp(), current_database(), ' | ReportID: ' || COALESCE(var_ReportID, '') || ' | Update Column: ' || var_UpdtColNm || ' | Customer Override SQL: ' || var_CustOverrideSQLString, 'ACT_OWNER.UPDATE_RPT_INFO', NULL, NULL);
            --INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            --VALUES ('DebugMode', 'Report Update - ' || par_UpdtGrpCD, 'RPT_INFO', clock_timestamp(), current_database(), ' | ReportID: ' || COALESCE(var_ReportID, '') || ' | Update Column: ' || var_UpdtColNm || ' | Regular Override SQL: ' || var_OverrideSQLString, 'ACT_OWNER.UPDATE_RPT_INFO', NULL, NULL);
            INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            VALUES ('DebugMode', 'Report Update - ' || par_UpdtGrpCD, 'RPT_INFO', clock_timestamp(), current_database(), ' | ReportID: ' || COALESCE(var_ReportID, '') || ' | Update Requests Status Update SQL: ' || var_UpdtRqstStatusSQLString, 'ACT_OWNER.UPDATE_RPT_INFO', NULL, NULL);
        ELSE
            BEGIN
                /*
                [7807 - Severity CRITICAL - PostgreSQL does not support explicit transaction management commands such as BEGIN TRAN, SAVE TRAN in functions. Convert your source code manually.]
                BEGIN TRANSACTION
                */
                var_InsertUpdtRqstErrorMsg := NULL;
                var_UpdateSQLErrorMsg := NULL;
                var_CustOverrideSQLErrorMsg := NULL;
                var_OverrideSQLErrorMsg := NULL;
                var_UpdtRqstStatusSQLErrorMsg := NULL;

                IF LOWER(var_UpdtColNm) = LOWER('CUST_ID') THEN
                    var_InsertUpdtRqstErrorMsg := 'Insert Update Requests Query did not complete successfully';
                    --CALL sp_executesql(var_InsertUpdtRqstSQLString, var_ParmDefinition, "@ReportID" := var_ReportID, "@ReportType" := var_ReportType, "@StartDate" := var_StartDate, "@EndDate" := var_EndDate, "@RptCntryCD" := var_RptCntryCD, "@MinUnitSpnd" := var_MinUnitSpnd, "@MinTotSpnd" := var_MinTotSpnd, "@RfrshCntlCD" := var_RfrshCntlCD, "@ScndryRptOrdrCol" := var_ScndryRptOrdrCol, "@LstRfrshDate" := var_LstRfrshDate, "@LowestRuleToRun" := var_LowestRuleToRun, "@UpdtColNm" := var_UpdtColNm, "@UnRstrctdUpdtFlg" := var_UnRstrctdUpdtFlg, "@UpdateRqstCnt" => var_UpdateRqstCnt, "@UpdateCnt" => var_UpdateCnt, "@CustOverrideCnt" => var_CustOverrideCnt, "@OverrideCnt" => var_OverrideCnt);

					--EXECUTE var_InsertUpdtRqstSQLString;
					
					EXECUTE var_InsertUpdtRqstSQLString using var_ReportID,var_ReportType,var_StartDate,var_EndDate,var_RptCntryCD,var_MinUnitSpnd,var_MinTotSpnd,var_RfrshCntlCD,var_ScndryRptOrdrCol,var_LstRfrshDate,var_LowestRuleToRun,var_UpdtColNm, var_UnRstrctdUpdtFlg;

					var_InsertUpdtRqstErrorMsg := 'Insert Update Requests Query Sucessfully Completed';
                    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                    VALUES (par_ParentProcess, 'Report Update - ' || par_UpdtGrpCD, 'RPT_INFO', clock_timestamp(), current_database(), var_ReportID || ' | Update Request for CUST ID overrides' || ' | @UpdateRqstCnt: ' || CAST (COALESCE(var_UpdateRqstCnt, 0) AS VARCHAR(15)) || ' | ', 'ACT_OWNER.UPDATE_RPT_INFO', NULL, NULL);
                END IF;
                var_UpdateSQLErrorMsg := 'Update Query did not complete successfully';
                --CALL sp_executesql(var_UpdateSQLString, var_ParmDefinition, "@ReportID" := var_ReportID, "@ReportType" := var_ReportType, "@StartDate" := var_StartDate, "@EndDate" := var_EndDate, "@RptCntryCD" := var_RptCntryCD, "@MinUnitSpnd" := var_MinUnitSpnd, "@MinTotSpnd" := var_MinTotSpnd, "@RfrshCntlCD" := var_RfrshCntlCD, "@ScndryRptOrdrCol" := var_ScndryRptOrdrCol, "@LstRfrshDate" := var_LstRfrshDate, "@LowestRuleToRun" := var_LowestRuleToRun, "@UpdtColNm" := var_UpdtColNm, "@UnRstrctdUpdtFlg" := var_UnRstrctdUpdtFlg, "@UpdateRqstCnt" => var_UpdateRqstCnt, "@UpdateCnt" => var_UpdateCnt, "@CustOverrideCnt" => var_CustOverrideCnt, "@OverrideCnt" => var_OverrideCnt);

				--EXECUTE var_UpdateSQLString;
				
				IF var_UpdateSQLString IS NOT NULL
				THEN
				EXECUTE var_UpdateSQLString using var_ReportID,var_ReportType,var_StartDate,var_EndDate,var_RptCntryCD,var_MinUnitSpnd,var_MinTotSpnd,var_RfrshCntlCD,var_ScndryRptOrdrCol,var_LstRfrshDate,var_LowestRuleToRun,var_UpdtColNm, var_UnRstrctdUpdtFlg;
				END IF;
				
				var_UpdateSQLErrorMsg := 'Update Query Sucessfully Completed';
                var_CustOverrideSQLErrorMsg := 'Customer Override Query did not complete successfully';
                --CALL sp_executesql(var_CustOverrideSQLString, var_ParmDefinition, "@ReportID" := var_ReportID, "@ReportType" := var_ReportType, "@StartDate" := var_StartDate, "@EndDate" := var_EndDate, "@RptCntryCD" := var_RptCntryCD, "@MinUnitSpnd" := var_MinUnitSpnd, "@MinTotSpnd" := var_MinTotSpnd, "@RfrshCntlCD" := var_RfrshCntlCD, "@ScndryRptOrdrCol" := var_ScndryRptOrdrCol, "@LstRfrshDate" := var_LstRfrshDate, "@LowestRuleToRun" := var_LowestRuleToRun, "@UpdtColNm" := var_UpdtColNm, "@UnRstrctdUpdtFlg" := var_UnRstrctdUpdtFlg, "@UpdateRqstCnt" => var_UpdateRqstCnt, "@UpdateCnt" => var_UpdateCnt, "@CustOverrideCnt" => var_CustOverrideCnt, "@OverrideCnt" => var_OverrideCnt);

				--EXECUTE var_CustOverrideSQLString;
				
				--EXECUTE var_CustOverrideSQLString using var_ReportID,var_ReportType,var_StartDate,var_EndDate,var_RptCntryCD,var_MinUnitSpnd,var_MinTotSpnd,var_RfrshCntlCD,var_ScndryRptOrdrCol,var_LstRfrshDate,var_LowestRuleToRun,var_UpdtColNm, var_UnRstrctdUpdtFlg;

				var_CustOverrideSQLErrorMsg := 'Customer Override Query Sucessfully Completed';
                var_OverrideSQLErrorMsg := 'Override Query did not complete successfully';
                --CALL sp_executesql(var_OverrideSQLString, var_ParmDefinition, "@ReportID" := var_ReportID, "@ReportType" := var_ReportType, "@StartDate" := var_StartDate, "@EndDate" := var_EndDate, "@RptCntryCD" := var_RptCntryCD, "@MinUnitSpnd" := var_MinUnitSpnd, "@MinTotSpnd" := var_MinTotSpnd, "@RfrshCntlCD" := var_RfrshCntlCD, "@ScndryRptOrdrCol" := var_ScndryRptOrdrCol, "@LstRfrshDate" := var_LstRfrshDate, "@LowestRuleToRun" := var_LowestRuleToRun, "@UpdtColNm" := var_UpdtColNm, "@UnRstrctdUpdtFlg" := var_UnRstrctdUpdtFlg, "@UpdateRqstCnt" => var_UpdateRqstCnt, "@UpdateCnt" => var_UpdateCnt, "@CustOverrideCnt" => var_CustOverrideCnt, "@OverrideCnt" => var_OverrideCnt);

				--EXECUTE var_OverrideSQLString;
				
				--EXECUTE var_OverrideSQLString using var_ReportID,var_ReportType,var_StartDate,var_EndDate,var_RptCntryCD,var_MinUnitSpnd,var_MinTotSpnd,var_RfrshCntlCD,var_ScndryRptOrdrCol,var_LstRfrshDate,var_LowestRuleToRun,var_UpdtColNm, var_UnRstrctdUpdtFlg;

				var_OverrideSQLErrorMsg := 'Override Query Sucessfully Completed';

                --IF LOWER(par_LogLevel) = LOWER('Detail') THEN
                  --  INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                    --VALUES (par_ParentProcess, 'Report Update - ' || par_UpdtGrpCD, 'RPT_INFO', clock_timestamp(), current_database(), var_ReportID || ' | ' || par_UpdtGrpCD || ' | ' || var_UpdtColNm || ' | ' || ' | @UpdateCnt: ' || CAST (COALESCE(var_UpdateCnt, 0) AS VARCHAR(15)) || ' | ' || ' | @CustOverrideCnt: ' || CAST (COALESCE(var_CustOverrideCnt, 0) AS VARCHAR(15)) || ' | ' || ' | @OverrideCnt: ' || CAST (COALESCE(var_OverrideCnt, 0) AS VARCHAR(15)), 'ACT_OWNER.UPDATE_RPT_INFO', NULL, NULL);
                --END IF;
                /*
                [7615 - Severity CRITICAL - Your code ends a transaction inside a block with exception handlers. Revise your code to move transaction control to the application side and try again.]
                COMMIT
                */
                /*EXCEPTION
                    WHEN OTHERS THEN
                        error_catch$ERROR_NUMBER := '0';
                        error_catch$ERROR_SEVERITY := '0';
                        error_catch$ERROR_LINE := '0';
                        error_catch$ERROR_PROCEDURE := 'UPDATE_RPT_INFO';
                        GET STACKED DIAGNOSTICS error_catch$ERROR_STATE = RETURNED_SQLSTATE,
                            error_catch$ERROR_MESSAGE = MESSAGE_TEXT;
                        /*
                        [7811 - Severity CRITICAL - PostgreSQL doesn't support the @@TRANCOUNT function. Review the converted code to make sure that the user-defined function produces the same results as the source code.]
                        IF (@@TRANCOUNT > 0)
                                             BEGIN
                                                ROLLBACK
                                             END
                        */
                        --INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                        --VALUES (par_ParentProcess, 'Report Update - ' || par_UpdtGrpCD, NULL, clock_timestamp(), current_database(), + ' ERROR: @ReportID = ' || COALESCE(var_ReportID, '') || ' | @UpdtColNm = ' || COALESCE(var_UpdtColNm, '') || ' | @ReportType = ' || COALESCE(var_ReportType, '') || ' | @Refresh Control Code = ' || COALESCE(var_RfrshCntlCD, '') || ' | @LowestRuleToRun = ' || COALESCE(var_LowestRuleToRun, '') || ' | @RuleNumber = ' || COALESCE(CAST (var_RuleNumber AS VARCHAR(10)), '') || ' | @MinUnitSpnd = ' || COALESCE(CAST (COALESCE(var_MinUnitSpnd, 0) AS VARCHAR(30)), '') || ' | @MinTotSpnd = ' || COALESCE(CAST (COALESCE(var_MinTotSpnd, 0) AS VARCHAR(30)), '') || ' | @StartDate = ' || COALESCE(var_StartDate, '') || ' | @EndDate = ' || COALESCE(var_EndDate, '') || ' | @RptCntryCD = ' || COALESCE(var_RptCntryCD, '') || ' | ' || COALESCE(var_InsertUpdtRqstErrorMsg, '') || ' | ' || COALESCE(var_UpdateSQLErrorMsg, '') || ' | ' || COALESCE(var_CustOverrideSQLErrorMsg, '') || ' | ' || COALESCE(var_OverrideSQLErrorMsg, '') || ' | Error Number = ' || COALESCE(CAST (error_catch$ERROR_NUMBER AS VARCHAR(10)), '') || ' | Error Line = ' || COALESCE(CAST (error_catch$ERROR_LINE AS VARCHAR(10)), '') || ' | Error Message = ' || COALESCE(error_catch$ERROR_MESSAGE, '') || ' | @InsertUpdtRqstSQLString = ' || COALESCE(var_InsertUpdtRqstSQLString, '') || ' | @UpdateSQLString = ' || COALESCE(var_UpdateSQLString, '') || ' | @CustOverrideSQLString = ' || COALESCE(var_OverrideSQLString, '') || ' | @OverrideSQLString = ' || COALESCE(var_CustOverrideSQLString, ''), 'ACT_OWNER.UPDATE_RPT_INFO', NULL, NULL);
                        
						*/
						
                        --RETURN;
            END;
        END IF;
		
		--CLOSE update_columns;

        IF (LOWER(var_CurrentReport) = LOWER('Initial')) THEN
            var_CurrentReport := var_ReportID;
        END IF;
        FETCH NEXT FROM update_columns INTO var_ReportID, var_ReportType, var_StartDate, var_EndDate, var_RptCntryCD, var_MinUnitSpnd, var_MinTotSpnd, var_RfrshCntlCD, var_ScndryRptOrdrCol, var_LstRfrshDate, var_RuleNumber, var_UpdtColNm, var_DrctMapClmnNm, var_UpdtSQL, var_UnRstrctdUpdtFlg;

        IF (LOWER(var_CurrentReport) != LOWER(var_ReportID) OR (CASE FOUND::INT
            WHEN 0 THEN - 1
            ELSE 0
        END) = - 1) AND par_Debug = 0 THEN
            IF LOWER(par_UpdtGrpCD) = LOWER('Post-Verify') THEN
                UPDATE dbo.rpt_cntrl
                SET LST_RFRSH_DT = clock_timestamp()
                    WHERE RPT_ID = var_CurrentReport::VARCHAR;
                INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                VALUES (par_ParentProcess, 'Report Update - ' || par_UpdtGrpCD, 'RPT_INFO', clock_timestamp(), current_database(), 'Report Last Refresh Date for ' || var_CurrentReport || ' is updated', 'ACT_OWNER.UPDATE_RPT_INFO', NULL, NULL);
            END IF;
            INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            VALUES (par_ParentProcess, 'Report Update - ' || par_UpdtGrpCD, 'RPT_INFO', clock_timestamp(), current_database(), 'Column Updates for ' || var_CurrentReport || ' is complete', 'ACT_OWNER.UPDATE_RPT_INFO', NULL, NULL);
            var_UpdtRqstStatusSQLErrorMsg := 'Update Requests Status Update Query did not complete successfully';
            --CALL sp_executesql(var_UpdtRqstStatusSQLString, var_ParmDefinition, "@ReportID" := var_ReportID, "@ReportType" := var_ReportType, "@StartDate" := var_StartDate, "@EndDate" := var_EndDate, "@RptCntryCD" := var_RptCntryCD, "@MinUnitSpnd" := var_MinUnitSpnd, "@MinTotSpnd" := var_MinTotSpnd, "@RfrshCntlCD" := var_RfrshCntlCD, "@ScndryRptOrdrCol" := var_ScndryRptOrdrCol, "@LstRfrshDate" := var_LstRfrshDate, "@LowestRuleToRun" := var_LowestRuleToRun, "@UpdtColNm" := var_UpdtColNm, "@UnRstrctdUpdtFlg" := var_UnRstrctdUpdtFlg, "@UpdateRqstCnt" => var_UpdateRqstCnt, "@UpdateCnt" => var_UpdateCnt, "@CustOverrideCnt" => var_CustOverrideCnt, "@OverrideCnt" => var_OverrideCnt);
            
			--EXECUTE var_UpdtRqstStatusSQLString;
			
			EXECUTE var_UpdtRqstStatusSQLString using var_ReportID,var_ReportType,var_StartDate,var_EndDate,var_RptCntryCD,var_MinUnitSpnd,var_MinTotSpnd,var_RfrshCntlCD,var_ScndryRptOrdrCol,var_LstRfrshDate,var_LowestRuleToRun,var_UpdtColNm, var_UnRstrctdUpdtFlg;
			
			
			var_UpdtRqstStatusSQLErrorMsg := 'Update Requests Status Update Query Sucessfully Completed';
            --INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            --VALUES (par_ParentProcess, 'Report Update - ' || par_UpdtGrpCD, 'RPT_INFO', clock_timestamp(), current_database(), var_ReportID || ' | Update Request Record Status updated', 'ACT_OWNER.UPDATE_RPT_INFO', NULL, NULL);
        
		END IF;
        var_CurrentReport := var_ReportID;
		
		--FETCH NEXT FROM update_columns INTO var_ReportID, var_ReportID, var_StartDate, var_EndDate, var_RptCntryCD, var_MinUnitSpnd, 
		--var_MinTotSpnd, var_RfrshCntlCD, var_ScndryRptOrdrCol, var_LstRfrshDate, var_RuleNumber, var_UpdtColNm, var_DrctMapClmnNm, var_UpdtSQL, var_UnRstrctdUpdtFlg;
        
		
    END LOOP;
    CLOSE update_columns;
    var_UpdateStatsFlag := (SELECT
        COALESCE(TEXT_VAL, 'N')
        FROM dbo.pps_parms
        WHERE PARM_TYP = 'UPDATE_RPT_INFO STATS' AND ENV_LVL = var_LowestRuleToRun::VARCHAR);

    IF LOWER(var_UpdateStatsFlag) = LOWER('Y') THEN
        INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
        VALUES (par_ParentProcess, 'Report Update - ' || par_UpdtGrpCD, 'RPT_INFO', clock_timestamp(), current_database(), 'Process Started - Update DB Statistics on dbo.RPT_INFO', 'ACT_OWNER.UPDATE_RPT_INFO', NULL, NULL);
        /*
        [9996 - Severity CRITICAL - Transformer error occurred in statement. Please submit report to developers.]
        UPDATE STATISTICS dbo.RPT_INFO WITH FULLSCAN
        */
        INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
        VALUES (par_ParentProcess, 'Report Update - ' || par_UpdtGrpCD, 'RPT_INFO', clock_timestamp(), current_database(), 'Process Ended - Update DB Statistics on dbo.RPT_INFO', 'ACT_OWNER.UPDATE_RPT_INFO', NULL, NULL);
    END IF;
    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES (par_ParentProcess, 'Report Update - ' || par_UpdtGrpCD, 'RPT_INFO', clock_timestamp(), current_database(), 'Process Ended', 'ACT_OWNER.UPDATE_RPT_INFO', NULL, NULL);
END;
$BODY$;
ALTER PROCEDURE dbo.update_rpt_info(integer, text, text, text, text, text)
    OWNER TO pgadmin;
