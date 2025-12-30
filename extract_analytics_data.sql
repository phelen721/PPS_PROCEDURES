-- PROCEDURE: dbo.extract_analytics_data(integer, character varying, character varying, character varying)

-- DROP PROCEDURE IF EXISTS dbo.extract_analytics_data(integer, character varying, character varying, character varying);

CREATE OR REPLACE PROCEDURE dbo.extract_analytics_data(
	IN par_debug integer DEFAULT NULL::integer,
	IN par_singleextractname character varying DEFAULT NULL::character varying,
	IN par_loadfrequency character varying DEFAULT NULL::character varying,
	IN par_parentprocess character varying DEFAULT NULL::character varying)
LANGUAGE 'plpgsql'
AS $BODY$

DECLARE
	text1 TEXT;
	text2 TEXT;
    var_ReportID VARCHAR(50) DEFAULT NULL;
    var_ReportType VARCHAR(250) DEFAULT NULL;
    var_StartDate VARCHAR(50) DEFAULT NULL;
    var_EndDate VARCHAR(50) DEFAULT NULL;
    var_RptCntryCD VARCHAR(50) DEFAULT NULL;
    var_MinUnitSpnd NUMERIC(12, 2) DEFAULT NULL;
    var_MinTotSpnd NUMERIC(12, 2) DEFAULT NULL;
    var_RfrshCntlCD VARCHAR(50) DEFAULT NULL;
    var_ScndryRptOrdrCol VARCHAR(500) DEFAULT NULL;
    var_LstRfrshDate VARCHAR(50) DEFAULT NULL;
    var_ExtNm VARCHAR(50) DEFAULT NULL;
    var_ExtType VARCHAR(50) DEFAULT NULL;
    var_ExtDesc VARCHAR(50) DEFAULT NULL;
    var_ExtRptType VARCHAR(250) DEFAULT NULL;
    var_ExtRptID VARCHAR(50) DEFAULT NULL;
    var_ExtRptSbmsnID INTEGER DEFAULT NULL;
    var_CurrSbmsnFlg VARCHAR(50) DEFAULT NULL;
    var_AggRcrdsFlg VARCHAR(50) DEFAULT NULL;
    var_RptblRcrdsFlg VARCHAR(50) DEFAULT NULL;
    var_AggTypScopeCd VARCHAR(50) DEFAULT NULL;
    var_FileBaseName VARCHAR(450) DEFAULT NULL;
    var_SummaryRcrdsFlg VARCHAR(50) DEFAULT NULL;
    var_ExtStrtDt VARCHAR(50) DEFAULT NULL;
    var_ExtEndDt VARCHAR(50) DEFAULT NULL;
    var_ExtStatus VARCHAR(50) DEFAULT NULL;
    var_ExtFlgColNm VARCHAR(50) DEFAULT NULL;
    var_ExtTblNm VARCHAR(50) DEFAULT NULL;
    var_ExtFreq VARCHAR(50) DEFAULT NULL;
    var_AttrList TEXT DEFAULT NULL;
    var_LoadExtTblSQLString TEXT;
    var_DropExtTblSQLString TEXT;
    var_BuildAttrListSQLString TEXT;
    var_RcrdCnt NUMERIC(12, 2) DEFAULT NULL;
    var_ParmDefinition TEXT;
    var_MsngObjParmDefn TEXT;
    var_BUILD_RPT_LOAD_STATUS VARCHAR(50) DEFAULT NULL;
    var_FILE_GEN_LOAD_STATUS VARCHAR(50) DEFAULT NULL;
    var_ExtRptTypeList TEXT DEFAULT NULL;
    var_ObjectVerificationSQLString TEXT;
    var_MissingTblName VARCHAR(100) DEFAULT NULL;
    var_MissingTblFlg VARCHAR(10) DEFAULT NULL;
    var_AggTypeCdList TEXT DEFAULT NULL;
    object_list CURSOR FOR
    SELECT
        'RPT_EXTRACT_GENL'
    UNION
    SELECT
        'RPT_EXTRACT_FLDS'
    UNION
    SELECT
        'RPT_CNTRL'
    UNION
    SELECT
        'RPT_INFO'
    UNION
    SELECT
        'CUST_GENL_INFO'
    UNION
    SELECT
        'CUST_STATE_INFO'
    UNION
    SELECT
        'SPND_INFO'
    UNION
    SELECT
        'RPT_CNTRY'
    UNION
    SELECT
        'GCO_CNTRY'
    UNION
    SELECT
        'RPT_SUBMSN'
    UNION
    SELECT
        'RPT_SUMMARY_RULES'
    UNION
    SELECT
        'RPT_FORMAT_RULES'
    UNION
    SELECT
        'SMPL_INFO';
    rpt_extracts CURSOR FOR
    SELECT
        reg.ext_nm, reg.ext_type, reg.ext_desc, reg.rpt_type, reg.rpt_id, reg.rpt_sbmsn_id, reg.inc_only_cur_sbmsn_rcrds, reg.inc_only_agg_flg_y_rcrds, reg.inc_smry_rcrds, reg.rptblty_scope_cd, reg.agg_typ_scope_cd, reg.file_base_nm, reg.ext_strt_dt, reg.ext_end_dt, reg.ext_sts_cd, reg.ext_flg_clmn_nm, reg.ext_tbl_nm, reg.ext_freq_cd
        FROM dbo.rpt_extract_genl AS reg
        WHERE LOWER(reg.ext_sts_cd) != LOWER('No-Update') AND reg.ext_freq_cd =
        CASE
            WHEN par_LoadFrequency IS NOT NULL THEN par_LoadFrequency
            ELSE reg.ext_freq_cd
        END AND reg.ext_nm =
        CASE
            WHEN par_SingleExtractName IS NOT NULL THEN par_SingleExtractName
            ELSE reg.ext_nm
        END
        ORDER BY reg.ext_nm NULLS FIRST;
    error_catch$ERROR_NUMBER TEXT;
    error_catch$ERROR_SEVERITY TEXT;
    error_catch$ERROR_STATE TEXT;
    error_catch$ERROR_LINE TEXT;
    error_catch$ERROR_PROCEDURE TEXT;
    error_catch$ERROR_MESSAGE TEXT;
    var_ExtFlgColHdg VARCHAR(100);
	
BEGIN

    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES (par_ParentProcess, 'Report Extract', NULL, clock_timestamp(), current_database(), 'Process Started', 'dbo.extract_analytics_data', cast(NULL as integer), NULL);
    
    OPEN object_list;
    FETCH NEXT FROM object_list INTO var_MissingTblName;

    WHILE (CASE FOUND::INT
        WHEN 0 THEN - 1
        ELSE 0
    END) = 0 LOOP
        var_ObjectVerificationSQLString := 'IF NOT EXISTS (SELECT * FROM information_schema.tables WHERE table_name = ''' || var_MissingTblName || ''') THEN INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method) VALUES ($1, ''Report Extract'', NULL, clock_timestamp(), current_database(), '' ' || var_MissingTblName || ' WS_STUB is missing'', ''dbo.extract_analytics_data'', NULL, NULL); $2 := ''Y''; END IF';
        
        FETCH NEXT FROM object_list INTO var_MissingTblName;
    END LOOP;
    CLOSE object_list;

    IF LOWER(var_MissingTblFlg) = LOWER('Y') THEN
        RETURN;
    END IF;
	
      --==========================================================================================================
      -- Process Name: EXTRACT_ANALYTICS_DATA
      --
      -- Author: Balakrishnan Sakthivel
      --
      -- Purpose: To generate Analytics extracts
      --
      -- Process Flow within this module:
      --        Step 1: Initialization - Choose the environment level and declare variables
      --        Step 2: Choose Analytics extract to run and attributes required for each extract
      --        Step 3: Generate Analytics extract for each selected Report
      --            (a) Identify list of attributes required for each report, Build dynamic SQL for
      --                selected Report/Column
      --            (b) Execute the Dynamic SQL
      --                (1) Process 'Inactive' extracts
      --                (2) Process 'Active' extracts
      --
      -- Special Rules/Considerations:
      --       1.Run Analytics Extract Module if Latest Build Report Data run is complete.
      --         Otherwise, Extract process Shall not be run
      --       2.This software provides option to either run a desired extract or to run all the extracts in
      --         a batch.
      --       3.Multiple values separated by comma can be provided for the following selection criteria in dbo.RPT_EXTRACT_GENL table
      --         RPT_TYPE, AGG_TYP_SCOPE_CD
      --       4.When "Include Only current submission" is set, it is mandatory to supply a Report ID
      --       5.The following selection criteria accepts more than one value to be supplied, comma separated
      --         RPT_TYPE, AGG_TYP_SCOPE_CD. Only the records matching listed values for respective selection criteria 
      --         would be included in the extracts
      --       6.If no values are supplied for selection criteria, the program would fetch every piece of data 
      --         to be considered for evaluation
      --
      -- Change Log
      --
      -- Change         Date Person making change       CR Number        Description of Change
      -- ---------------------------------------------------------------------------------------------------------
      -- 1-May-2015     Balakrishnan Sakthivel          CHG0033509       Initial Development
      -- 1-Nov-2015     Balakrishnan Sakthivel          CHG0049360       Included options to limit the extract data based on one or more of
      --                                                                 the following criteria : Report ID, Report Type, Report Submission ID,
      --                                                                 Current Submission Records for any report ID, Aggregate/Non aggregate
      --                                                                 records, Summary/ Non Summary records, Reportability
      --                                                                 Modified logic to process all extracts if no Frequence code is supplied
      --                                                                 The Flag Field now contains the sequence number that represents the order of 
      --                                                                 columns created in the extract table
      --                                                                 Moved pivoting logic inside the cursor so that only one extract table definition
      --                                                                 is processed at a time
      --                                                                 Verify completion of File Generation process, in addition to Build Report Data
      --                                                                 as predecessor completion check
      -- 15-Dec-2016   Balie                            CHG0780895       @ReporType variable length changed from NVARCHAR(50) to NVARCHAR(250)
	  -- 10-Oct-2018   Chandresh Chauhan				CHG1326724		 Release 8.0
	  --																 RCP_CNTRY Update rule: Need to add brackets around country code: [FR] (GTR-69)
	  --																 Modify stored procedure to match ri.RCP_CNTRY with gc2.CNTRY_CD	
	  -- 17-Jan-2020	Nishith Raval					GTS-802			 Modify stored procedure to accomodate Sample (SMPL_INFO table) data in extract.
      --==========================================================================================================
	  
    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES (par_ParentProcess, 'Report Extract', NULL, clock_timestamp(), current_database(), 'Check Build Report Data / File Generation Process Completion', 'dbo.extract_analytics_data', NULL, NULL);
    
	--CALL dbo.verify_process_completion('Build Report', var_BUILD_RPT_LOAD_STATUS);
    --CALL dbo.verify_process_completion('Report Generation', var_FILE_GEN_LOAD_STATUS);

	var_BUILD_RPT_LOAD_STATUS := 'COMPLETE';
	var_FILE_GEN_LOAD_STATUS := 'COMPLETE';

    IF LOWER(var_BUILD_RPT_LOAD_STATUS) = LOWER('COMPLETE') AND LOWER(var_FILE_GEN_LOAD_STATUS) = LOWER('COMPLETE') THEN
	
        INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
        VALUES (par_ParentProcess, 'Report Extract', NULL, clock_timestamp(), current_database(), 'Build Report Data / File Generation Process Completion Confirmed', 'dbo.extract_analytics_data', NULL, NULL);
        
		--==========================================================================================================
        -- Step 1: Initialization - Choose the Environment Level and Declare variables
        --==========================================================================================================
			
        
         --==========================================================================================================
         -- Step 2: Choose Extracts to run and determine the list of attributes required for the each extracts
         --
         -- Special Considerations:
         --        1.For every extract that is to be processed, the list of attributes are defined in the table
         --          RPT_EXTRACT_FLDS. The universe of Analytics attributes comprises attributes from the
         --          following tables:
         --          RPT_CNTRL, CUST_GENL_INFO, CUST_STATE_INFO, SPND_INFO, RPT_CNTRY, GCO_OWNER.GCO_CNTRY.
         --        2.Determining the list of attributes required for an extract is implemented using PIVOT function
         --          which selects all attributes that are defined as a NOT NULL value in RPT_EXTRACT_FLDS
         --          COLUMN value should be set to NULL for any attribute that is not required in the extracts.
         --          Any NOT NULL values (example 'N', 'N/A' etc...) would be chosen and listed in attributes
         --          identified for given extract
         --        3.An attribute can be a single column name from a source table OR concatenation of values of columns
         --          from one or more tables. In case of concatenation, the source table Alias name should be
         --          set to NULL
         --        4.When No Attributes were selected for an Extract, the PIVOT returns a NULL value for that extract Column.
         --          There is no record selected from GENL table because the EXT_FLG_CLMN_NM does not equal any column
         --          in the pivot. This is a planned exclusion from the cursor, not to try to produce a table when
         --          no attribute is listed
         --        5.When Column Heading is Not Supplied, The column name in target table is set to EXTRACT_TGT_CLMN_NM
         --          for that attribute as defined in RPT_EXTRACT_FLDS table
         --        6.When Load Frequency is not supplied, All extracts are considered for processing
         --==========================================================================================================

        BEGIN
            OPEN rpt_extracts;
            FETCH NEXT FROM rpt_extracts INTO var_ExtNm, var_ExtType, var_ExtDesc, var_ExtRptType, var_ExtRptID, var_ExtRptSbmsnID, var_CurrSbmsnFlg, var_AggRcrdsFlg, var_SummaryRcrdsFlg, var_RptblRcrdsFlg, var_AggTypScopeCd, var_FileBaseName, var_ExtStrtDt, var_ExtEndDt, var_ExtStatus, var_ExtFlgColNm, var_ExtTblNm, var_ExtFreq;
            EXCEPTION
                WHEN OTHERS THEN
                    error_catch$ERROR_NUMBER := '0';
                    error_catch$ERROR_SEVERITY := '0';
                    error_catch$ERROR_LINE := '0';
                    error_catch$ERROR_PROCEDURE := 'EXTRACT_ANALYTICS_DATA';
                    GET STACKED DIAGNOSTICS error_catch$ERROR_STATE = RETURNED_SQLSTATE,
                        error_catch$ERROR_MESSAGE = MESSAGE_TEXT;
                    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                    VALUES (par_ParentProcess, 'Report Extract', NULL, clock_timestamp(), current_database(), 'ERROR: ' || ' | Error Number = ' || COALESCE(CAST (error_catch$ERROR_NUMBER AS VARCHAR(10)), '') || ' | Error Line = ' || COALESCE(CAST (error_catch$ERROR_LINE AS VARCHAR(10)), '') || ' | Error Message = ' || COALESCE(error_catch$ERROR_MESSAGE, ''), 'dbo.extract_analytics_data', NULL, NULL);
                    RETURN;
        END;

        WHILE (CASE FOUND::INT
            WHEN 0 THEN - 1
            ELSE 0
        END) = 0 LOOP
            BEGIN
                
				--==========================================================================================================
                --   CREATE table containing required attributes for each Extract based on specific Extract being run
                -- Drop table EXTRACT_COLUMNS_TEMP before building the attribute list for each Extract
                -- Special Considerations:
                --        1.While pivoting the Attributes for any report from EXTRACT_COLUMNS_TEMP
                --          SELECT statement is required to have finite number of records. 
                --          So TOP 10000 is listed in the selection statement
                --          This should never be a constraint as RPT_EXTRACT_FLDS table would never have more than 10000
                --          attributes defined for any given extract
                --==========================================================================================================
				  
                DROP TABLE IF EXISTS dbo.extract_columns_temp;
				
                var_ExtFlgColHdg := var_ExtFlgColNm || '_HDG';
				
				CREATE TABLE dbo.EXTRACT_COLUMNS_TEMP
				(SRC_TBL_ALIAS VARCHAR(50), SRC_CLMN_NM VARCHAR(128), EXT_FLG_HDG VARCHAR(4000),
				 EXTRACT_TGT_CLMN_NM VARCHAR(128), Attribute_Order VARCHAR(50));
							 
				var_BuildAttrListSQLString := 
        		'INSERT INTO dbo.EXTRACT_COLUMNS_TEMP (SRC_TBL_ALIAS, SRC_CLMN_NM, EXT_FLG_HDG, EXTRACT_TGT_CLMN_NM, Attribute_Order) ' ||
        		'SELECT SRC_TBL_ALIAS, SRC_CLMN_NM, ' || var_ExtFlgColHdg || ' AS EXT_FLG_HDG, EXTRACT_TGT_CLMN_NM, ' || var_ExtFlgColNm || ' AS Attribute_Order ' ||
        		'FROM dbo.RPT_EXTRACT_FLDS ' ||
        		'WHERE ' || var_ExtFlgColNm || ' IS NOT NULL';
							 
				EXECUTE var_BuildAttrListSQLString;
				
				SELECT STRING_AGG(
				COALESCE(ec.SRC_TBL_ALIAS || '.', '') || ec.SRC_CLMN_NM || ' AS [' || lower(ec.TGT_COL_LBL) || ']',
				', '
				) INTO var_AttrList
				FROM (
				SELECT SRC_TBL_ALIAS,
				SRC_CLMN_NM,
				COALESCE(EXT_FLG_HDG, EXTRACT_TGT_CLMN_NM) AS TGT_COL_LBL,
				cast(Attribute_Order as integer)
				FROM dbo.EXTRACT_COLUMNS_TEMP
				ORDER BY 4, 3
				LIMIT 10000
				) AS ec;

				--RAISE Notice '%', var_AttrList;
				
                EXCEPTION
                    WHEN OTHERS THEN
						error_catch$ERROR_NUMBER := '0';
                    	error_catch$ERROR_SEVERITY := '0';
                    	error_catch$ERROR_LINE := '0';
                    	error_catch$ERROR_PROCEDURE := 'BUILD_CUST_INFO_TBLS';
                    	GET STACKED DIAGNOSTICS error_catch$ERROR_STATE = RETURNED_SQLSTATE,
                        error_catch$ERROR_MESSAGE = MESSAGE_TEXT;
						
                        INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                        VALUES (par_ParentProcess, 'Report Extract', NULL, clock_timestamp(), current_database(), 'ERROR: Failed for ' || COALESCE(var_ExtTblNm, '') || 'ERROR: | Error Number = ' || COALESCE(CAST (error_catch$ERROR_NUMBER AS VARCHAR(10)), '') || ' | Error Line = ' || COALESCE(CAST (error_catch$ERROR_LINE AS VARCHAR(10)), '') || ' | Error Message = ' || COALESCE(error_catch$ERROR_MESSAGE, ''), 'dbo.extract_analytics_data', NULL, NULL);
                        RETURN;
            END;
			
            var_ExtFlgColHdg := NULL;
			
            --======================================================================================================
            -- Step 3: Generate Analytics Table for each extract selected in the main cursor
            --
            -- Special Rules/Considerations:
            --         1.For each extract, Analytics Data is populated into table as listed in the extracts table
            --         2.When Extract records status is set to 'Inactive', corresponding Analytics table is dropped
            --           When the status is 'Active', corresponding Analytics table is dropped and recreated
            --           When the status is 'No-Update' No action is taken
            --         3.When multiple values are supplied for RPT_TYPE and AGG_TYP_SCOPE_CD, they are parsed and 
            --           programmed to fetch all records matching all values listed in selection criteria
            --         4.The second LEFT OUTER JOIN to dbo.RPT_SUBMSN rs2 is required to identify the submission records
            --           with 'Requested' Status and Submission request date less than current date.
            --           No column is selected from this table JOIN.
            --         5.When include Summary records flag is set, Summary records are also included in the extract 
            --           in addition to ToV transactions that meet all selection criteria. When include Summary records flag 
            --           is not set, then Summary records are not included.
            --======================================================================================================
			   
            var_ExtRptTypeList :=
            CASE
                WHEN var_ExtRptType IS NOT NULL THEN '''' || REPLACE(var_ExtRptType, ',', ''',''') || ''''
                ELSE 'SELECT DISTINCT RPT_TYPE FROM dbo.RPT_CNTRL'
            END;
            var_AggTypeCdList :=
            CASE
                WHEN var_AggTypScopeCd IS NOT NULL THEN '''' || REPLACE(var_AggTypScopeCd, ',', ''',''') || ''''
                ELSE 'SELECT DISTINCT COALESCE(AGG_TYP_CD,''~~~'') FROM dbo.RPT_INFO'
            END;
			
			text1:= '';
			
			--RAISE Notice '%', var_ExtTblNm;

			text1 := 'DROP TABLE IF EXISTS dbo.' || var_ExtTblNm;
			
			text2 := 'CREATE TABLE dbo.' || COALESCE(var_ExtTblNm, '')  || ' AS
				SELECT DISTINCT ' || COALESCE(var_AttrList, '') || '
				FROM dbo.RPT_INFO ri
				LEFT OUTER JOIN dbo.CUST_GENL_INFO cgi ON ri.CUST_ID = cgi.CUST_ID AND ri.CUST_RCRD_TYP_CD = cgi.RCRD_TYP_CD
				LEFT OUTER JOIN dbo.SPND_INFO si ON ri.SPND_ID = si.SPND_ID
				LEFT OUTER JOIN dbo.SMPL_INFO smpl ON ri.TRNSCTN_TYP = ''SMPL'' AND ri.SPND_ID = smpl.SMPL_ID
				LEFT OUTER JOIN dbo.RPT_CNTRY rctl ON ri.RCP_CNTRY = rctl.CNTRY_CD
				
				LEFT OUTER JOIN
								(SELECT CNTRY_CD, CNTRY_NM AS PI_ADRS_CNTRY_NM FROM GCO_OWNER.GCO_CNTRY) gc1
								ON ri.PI_ADRS_CNTRY = gc1.CNTRY_CD
							LEFT OUTER JOIN
								(SELECT CNTRY_CD, CNTRY_NM AS RCP_CNTRY_NM FROM GCO_OWNER.GCO_CNTRY) gc2								
								ON REPLACE(REPLACE(ri.RCP_CNTRY, ''['' , ''''), '']'' ,'''')  = gc2.CNTRY_CD
							LEFT OUTER JOIN
								(SELECT CNTRY_CD, CNTRY_NM AS TRVL_CNTRY_NM FROM GCO_OWNER.GCO_CNTRY) gc3
								ON ri.TRVL_CNTRY = gc3.CNTRY_CD
							LEFT OUTER JOIN
								(SELECT CNTRY_CD, CNTRY_NM AS ADRS_CNTRY_NM FROM GCO_OWNER.GCO_CNTRY) gc4
								ON cgi.ADRS_CNTRY_CD = gc4.CNTRY_CD
							LEFT OUTER JOIN
								(SELECT CNTRY_CD, CNTRY_NM AS CNTRY_NM FROM GCO_OWNER.GCO_CNTRY) gc5
								ON cgi.CNTRY_CD = gc5.CNTRY_CD
							LEFT OUTER JOIN
								(SELECT CNTRY_CD, CNTRY_NM AS EVNT_LOC_CNTRY_NM FROM GCO_OWNER.GCO_CNTRY) gc6
								ON si.EVNT_LOC_CNTRY_CD = gc6.CNTRY_CD
							LEFT OUTER JOIN
								(SELECT CNTRY_CD, CNTRY_NM AS PRNT_EVNT_LOC_CNTRY_NM FROM GCO_OWNER.GCO_CNTRY) gc7
								ON si.PRNT_EVNT_LOC_CNTRY_CD = gc7.CNTRY_CD
							LEFT OUTER JOIN
								(SELECT CNTRY_CD, CNTRY_NM AS SPND_LOC_CNTRY_NM FROM GCO_OWNER.GCO_CNTRY) gc8
								ON si.SPND_LOC_CNTRY_CD = gc8.CNTRY_CD
				
				LEFT OUTER JOIN dbo.RPT_FORMAT_RULES rfr ON rfr.DB_CLMN_NM = ri.TGT_COL_NM
				AND rfr.RPT_TYPE = ri.RPT_TYPE
				AND rfr.RPT_LANGUAGE = ''English''
				LEFT OUTER JOIN dbo.RPT_SUBMSN rs ON rs.RPT_ID = ri.RPT_ID
				AND rs.RPT_SBMSN_ID = ri.RPT_SBMSN_ID
				LEFT OUTER JOIN dbo.RPT_SUBMSN rs2 ON rs2.RPT_ID = ri.RPT_ID
				AND rs2.RPT_SBMSN_STATUS_CD = ''Requested''
				AND rs2.RPT_SBMSN_RQSTD_GEN_DT <= NOW()
				WHERE COALESCE(ri.RPTBLTY_CD, ''~~~'') =
				CASE
					WHEN COALESCE(''' || COALESCE(var_RptblRcrdsFlg, 'ALL') || ''', ''ALL'') = ''REPORTABLE'' THEN ''REPORTABLE''
					WHEN COALESCE(''' || COALESCE(var_RptblRcrdsFlg, 'ALL') || ''', ''ALL'') = ''NON-REPORTABLE'' THEN ''NON-REPORTABLE''
					ELSE COALESCE(ri.RPTBLTY_CD, ''~~~'')
				END
				AND COALESCE(ri.AGG_FLG, ''~~~'') =
				CASE
					WHEN COALESCE(''' || COALESCE(var_AggRcrdsFlg, 'N') || ''', ''N'') = ''Y'' THEN ''Y''
					ELSE COALESCE(ri.AGG_FLG, ''~~~'')
				END
				AND COALESCE(ri.RPT_ID, ''~~~'') =
				CASE
					WHEN ''' || COALESCE(var_ExtRptID, 'NULL') || ''' IS NOT NULL THEN ''' || COALESCE(var_ExtRptID, 'NULL') || '''
					ELSE COALESCE(ri.RPT_ID, ''~~~'')
				END
				AND COALESCE(ri.RPT_SBMSN_ID, 123456789) =
				CASE
					WHEN ' || COALESCE(cast(var_ExtRptSbmsnID as varchar(100)), 'NULL') || ' IS NOT NULL THEN ' || COALESCE(cast(var_ExtRptSbmsnID as varchar(100)), 'NULL') || '
					WHEN ''' || COALESCE(var_CurrSbmsnFlg, 'NULL') || ''' = ''Y'' AND ''' || COALESCE(var_ExtRptID, 'NULL') || ''' IS NOT NULL THEN rs2.RPT_SBMSN_ID
					ELSE COALESCE(ri.RPT_SBMSN_ID, 123456789)
				END
				AND ''Include'' =
				CASE
					WHEN ''' || COALESCE(var_SummaryRcrdsFlg, 'NULL') || ''' IS NOT NULL THEN ''Include''
					WHEN ''' || COALESCE(var_SummaryRcrdsFlg, 'NULL') || ''' IS NULL AND ri.SMRY_RCRD_IND IS NULL THEN ''Include''
					WHEN ''' || COALESCE(var_SummaryRcrdsFlg, 'NULL') || ''' IS NULL AND ri.SMRY_RCRD_IND IS NOT NULL THEN ''Exclude''
				END
				--AND COALESCE(ri.AGG_TYP_CD, ''~~~'') IN (' || REPLACE(var_AggTypeCdList, ',', ''',''') || ')';

							
							
            var_DropExtTblSQLString := 'DROP TABLE IF EXISTS dbo.' || var_ExtTblNm;
			
            --=======================================================================================================
            -- Step 3(b): Execute the Dynamic SQL
            --     If Debug = 1, this step displays values for each variable in the cursor instead of running the SQL
            --
            -- Special Rules/Considerations:
            --     1. When a SQL error is detected, it will be logged and the stored procedure will be terminated
            --        and all updates for the Report/Column being processed will be rolled back
            --=========================================================================================================
						
            IF par_Debug = 1 THEN
                INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                VALUES ('DebugMode', 'Report Extract', var_ExtTblNm, clock_timestamp(), current_database(), ' Extract SQL: ' || var_LoadExtTblSQLString, 'dbo.extract_analytics_data', NULL, NULL);
            ELSE
			
                --=================================================================================================
                -- Step 3(b.1): Delete Analytics Extract Tables for Inactivated Extracts
                --=================================================================================================
				
                IF LOWER(var_ExtStatus) = LOWER('Inactive') THEN
                    BEGIN
                        
                        EXECUTE var_DropExtTblSQLString;
                        INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                        VALUES (par_ParentProcess, 'Report Extract', var_ExtTblNm, clock_timestamp(), current_database(), 'Table ' || var_ExtTblNm || ' Dropped for Inactivated Extract ' || var_ExtNm, 'dbo.extract_analytics_data', NULL, NULL);
                        
                        EXCEPTION
                            WHEN OTHERS THEN
                                
                                INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                                VALUES (par_ParentProcess, 'Report Extract', NULL, clock_timestamp(), current_database(), 'ERROR: @DropExtTblSQLString Failed @ExtTblNm = ' || COALESCE(var_ExtTblNm, ''), 'dbo.extract_analytics_data', NULL, NULL);
                                CLOSE rpt_extracts;
                                RETURN;
                    END;
                END IF;
                
				--================================================================================================
                -- Step 3(b.2): Load Analytics Extract Tables for Active Extracts
                --================================================================================================
				
                IF LOWER(var_ExtStatus) = LOWER('Active') AND var_AttrList IS NOT NULL THEN
                    BEGIN
					
						text2 := replace(replace(text2, '[', '"'), ']','"');
						
						--RAISE Notice '%', text1;
						RAISE Notice '%', text2;
						
						EXECUTE text1;
						EXECUTE text2;
						
                        INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                        VALUES (par_ParentProcess, 'Report Extract', var_ExtTblNm, clock_timestamp(), current_database(), 'Analytics Extract ' || var_ExtNm || ' is complete. Analytics Table: ' || var_ExtTblNm, 'dbo.extract_analytics_data', NULL, NULL);

                        EXCEPTION
                            WHEN OTHERS THEN
                                error_catch$ERROR_NUMBER := '0';
                                error_catch$ERROR_SEVERITY := '0';
                                error_catch$ERROR_LINE := '0';
                                error_catch$ERROR_PROCEDURE := 'EXTRACT_ANALYTICS_DATA';
                                GET STACKED DIAGNOSTICS error_catch$ERROR_STATE = RETURNED_SQLSTATE,
                                    error_catch$ERROR_MESSAGE = MESSAGE_TEXT;

                                INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
								VALUES (par_ParentProcess, 'Report Extract', NULL, clock_timestamp(), current_database(), 'ERROR: Load Extract Table Failed ' || COALESCE(CAST (error_catch$ERROR_LINE AS VARCHAR(10)), '') || ' | Error Message = ' || COALESCE(error_catch$ERROR_MESSAGE, '') || ' | Error procedure = ' || COALESCE(error_catch$ERROR_PROCEDURE, '') || ' | @LoadExtTblSQLString = ' || COALESCE(var_LoadExtTblSQLString, '') || ' | @DropExtTblSQLString = ' || COALESCE(var_DropExtTblSQLString, ''), 'dbo.extract_analytics_data', NULL, NULL);
                                
								CLOSE rpt_extracts;
                                RETURN;
                    END;
                END IF;
            END IF;
            FETCH NEXT FROM rpt_extracts INTO var_ExtNm, var_ExtType, var_ExtDesc, var_ExtRptType, var_ExtRptID, var_ExtRptSbmsnID, var_CurrSbmsnFlg, var_AggRcrdsFlg, var_SummaryRcrdsFlg, var_RptblRcrdsFlg, var_AggTypScopeCd, var_FileBaseName, var_ExtStrtDt, var_ExtEndDt, var_ExtStatus, var_ExtFlgColNm, var_ExtTblNm, var_ExtFreq;
        END LOOP;
        CLOSE rpt_extracts;
        var_BUILD_RPT_LOAD_STATUS := NULL;
        var_FILE_GEN_LOAD_STATUS := NULL;
    ELSE
        INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
        VALUES (NULL, 'Report Extract', NULL, clock_timestamp(), current_database(), 'Build Report Data / File Generation Process Completion Not Confirmed', 'dbo.extract_analytics_data', NULL, NULL);
    END IF;

    DROP TABLE IF EXISTS dbo.extract_columns_temp;
	
    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES (par_ParentProcess, 'Report Extract', NULL, clock_timestamp(), current_database(), 'Process Ended', 'dbo.extract_analytics_data', NULL, NULL);
END;
$BODY$;
ALTER PROCEDURE dbo.extract_analytics_data(integer, character varying, character varying, character varying)
    OWNER TO pgadmin;
