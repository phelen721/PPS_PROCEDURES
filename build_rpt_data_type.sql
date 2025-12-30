-- PROCEDURE: dbo.build_rpt_data_type(character varying)

-- DROP PROCEDURE IF EXISTS dbo.build_rpt_data_type(character varying);

CREATE OR REPLACE PROCEDURE dbo.build_rpt_data_type(
	IN par_singlereportid character varying DEFAULT NULL::character varying)
LANGUAGE 'plpgsql'
AS $BODY$
--============================================================================================================
	--   Process Name:  BUILD_RPT_DATA
	--
	--   Author:  Balakrishnan Sakthivel
	--
	--   Purpose: To control the order of execution of Report Load Modules
	--    For every module, Load dependencies are verified and
	--    Only when the dependant Load is complete will the next module be run
	--    This process can be run for any specified Report or can be run for all reports
	--
	--   Change Log
	--
	--   Change Date   Person making change       CR Number         Description of Change
	--   ----------------------------------------------------------------------------------------------------------
	--   14-May-2015   Balakrishnan Sakthivel      CHG0033509        Initial Development
	--   14-Nov-2015   Balakrishnan Sakthivel      CHG0049360        Included Report Submission Removal process as first step and 
	--                                                                 CREATE Submission Request Process as last step
	--                                                               Updated calls to predecessor module completion check 
	--                                                               to be verified based on Short Description instead of Process Name
	--  22-Jan-2016    Clark Wilson				  CHG0076005        Included Load PPS Code Values as first step
	--  08-Jun-2017	  Hanika Singh				  CHG1085942		Added step to run Auto Suspend process in 2 places:
	--                                                               1.	After Report Submission Removal is complete to determine which reports do not need to run
	--                                                               2.	At the end after Report Submission to reset all reports to be eligible for processing in the next run of Build Report
	--  06-Sep-2019	  Nishith Raval				  GTR-1307			Sample Information Enhancements
	--=======================================================================================================================
DECLARE
    var_LOAD_STATUS VARCHAR(50) DEFAULT NULL;
    var_LOAD_STATUS_2 VARCHAR(50) DEFAULT NULL;
	var_is_running char(1) DEFAULT NULL;
	var_ReportType VARCHAR(50) DEFAULT NULL;
	var_ReportType_new VARCHAR(50) DEFAULT NULL;
	var_rpt_type_table VARCHAR(50) DEFAULT NULL;
	var_create_script TEXT;
	var_script TEXT;
    error_catch$ERROR_NUMBER TEXT;
    error_catch$ERROR_SEVERITY TEXT;
    error_catch$ERROR_STATE TEXT;
    error_catch$ERROR_LINE TEXT;
    error_catch$ERROR_PROCEDURE TEXT;
    error_catch$ERROR_MESSAGE TEXT;
BEGIN

    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Process Started', 'dbo.BUILD_RPT_DATA', NULL, NULL);

    BEGIN
	
		IF ((par_singlereportid IS NOT NULL) AND (par_singlereportid != '')) THEN
		
			SELECT is_running into var_is_running 
			FROM dbo.rpt_cntrl_status rcs
			INNER JOIN dbo.rpt_cntrl rc
			ON rcs.rpt_type = rc.rpt_type
			WHERE rc.rpt_id = par_singlereportid;
			
			IF ((var_is_running = '0') OR (var_is_running IS NULL)) THEN
			
				UPDATE dbo.rpt_cntrl_status AS rcs
				SET is_running = 1,
					last_status = 'Running',
					last_updt_dt = clock_timestamp()
				FROM dbo.rpt_cntrl AS rc
				WHERE rcs.rpt_type = rc.rpt_type
					AND rc.rpt_id = par_singlereportid;
					
				--RAISE Notice '%', 'testA';
					
				SELECT rpt_type into var_ReportType
				FROM dbo.rpt_cntrl
				WHERE rpt_id = par_singlereportid;
				
				var_ReportType_new := REPLACE(var_ReportType, '-', '_');
				
				var_rpt_type_table := 'rpt_info_' || LOWER(var_ReportType_new);
					
				IF NOT EXISTS (
					SELECT 1
					FROM information_schema.tables
					WHERE table_schema = 'dbo'
					AND table_name = var_rpt_type_table
				) THEN
				
					var_create_script := 'CREATE TABLE dbo.' || var_rpt_type_table || ' AS SELECT * FROM dbo.rpt_info WHERE 1=2';
					--RAISE Notice '%', var_create_script;
					EXECUTE var_create_script;
					--RAISE Notice '%', 'testA1';
					
					--EXECUTE 'CREATE TABLE ' || quote_ident('dbo.' || var_rpt_type_table) || ' AS SELECT * FROM dbo.rpt_info WHERE 1=2';
					
				END IF;
				
				--RAISE Notice '%', 'testB';
				
				var_script := 'DELETE FROM dbo.' || var_rpt_type_table || ' where rpt_type = ''' || var_ReportType || '''';
				
				EXECUTE var_script;
				
				var_script := NULL;
				
				var_script := 'insert into dbo.' || var_rpt_type_table || '
				select * from dbo.rpt_info
				where rpt_type =  ''' || var_ReportType || '''';
				
				EXECUTE var_script;
				
				--RAISE Notice '%', 'testC';
		
				/* c1
				--==========================================================================================================
				--   Start Report Submission Removal Module if Latest Spend and Customer Load is complete
				--==========================================================================================================
				
				INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
				VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Check Spend Load / Customer Load Completion', 'dbo.BUILD_RPT_DATA', NULL, NULL);
				
				CALL dbo.verify_process_completion('Spend Load', var_LOAD_STATUS);
				CALL dbo.verify_process_completion('Customer Load', var_LOAD_STATUS_2);
		
				IF LOWER(var_LOAD_STATUS) = LOWER('COMPLETE') AND LOWER(var_LOAD_STATUS_2) = LOWER('COMPLETE') THEN
					
					INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
					VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Spend Load / Customer Load Completion Confirmed', 'dbo.BUILD_RPT_DATA', NULL, NULL);
					
					CALL dbo.load_pps_code_values('Build Report');
					CALL dbo.rpt_submsn_rmvl('Build Report');
					
					var_LOAD_STATUS := NULL;
					var_LOAD_STATUS_2 := NULL;
					
				ELSE
					
					INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
					VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Spend Load Completion / Customer Load Not Confirmed', 'dbo.BUILD_RPT_DATA', NULL, NULL);
					
					RETURN;
					
				END IF;
		
				--=====================================================================================================
				--   Start Auto Suspend Module if Latest Report Submission Removal is complete
				--=====================================================================================================
				
				INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
				VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Check Report Submission Removal Completion', 'dbo.BUILD_RPT_DATA', NULL, NULL);
				
				CALL dbo.verify_process_completion('Report Submission Removal', var_LOAD_STATUS);
		
				IF LOWER(var_LOAD_STATUS) = LOWER('COMPLETE') THEN
				
					INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
					VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Report Submission Removal Completion Confirmed', 'dbo.BUILD_RPT_DATA', NULL, NULL);
					
					CALL dbo.auto_suspend('N', 'Build Report');
					
					var_LOAD_STATUS := NULL;
					
				ELSE
					
					INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
					VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Report Submission Removal Not Confirmed', 'dbo.BUILD_RPT_DATA', NULL, NULL);
					
					RETURN;
					
				END IF;
				
				--==========================================================================================================
				--   Start Report Load Module if Latest Auto-Suspend is complete
				--==========================================================================================================
				
				INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
				VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Check Auto Suspend Completion', 'dbo.BUILD_RPT_DATA', NULL, NULL);
				
				CALL dbo.verify_process_completion('Auto Suspend', var_LOAD_STATUS);
				
				c1 */
				
				var_LOAD_STATUS := 'COMPLETE';
		
				IF LOWER(var_LOAD_STATUS) = LOWER('COMPLETE') THEN
				
					/* c2
					
					INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
					VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Auto Suspend Completion Confirmed', 'dbo.BUILD_RPT_DATA', NULL, NULL);
					
					c2 */
					
					CALL dbo.load_rpt_info_type(0, par_SingleReportID, 'Build Report');
					
					var_LOAD_STATUS := NULL;
					
				ELSE
				
					INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
					VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Auto Suspend Not Confirmed', 'dbo.BUILD_RPT_DATA', NULL, NULL);
					
					RETURN;
					
				END IF;
				
				--RAISE Notice '%', 'testD';
				
				--==========================================================================================================
				--   Start Report Update Module - Pre Verify if Latest Report Load Module is complete
				--==========================================================================================================
				
				INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
				VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Check Report Load Completion', 'dbo.BUILD_RPT_DATA', NULL, NULL);
				
				-- CALL dbo.verify_process_completion('Report Load', var_LOAD_STATUS);
				
				var_LOAD_STATUS := 'COMPLETE';
		
				IF LOWER(var_LOAD_STATUS) = LOWER('COMPLETE') THEN
					
					INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
					VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Report Load Completion Confirmed', 'dbo.BUILD_RPT_DATA', NULL, NULL);
					
					CALL dbo.update_rpt_info_type(0, 'Pre-Verify', par_SingleReportID, NULL, 'Build Report', 'Detail');
					
					var_LOAD_STATUS := NULL;
					
				ELSE
				
					INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
					VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Report Load Completion Not Confirmed', 'dbo.BUILD_RPT_DATA', NULL, NULL);
					
					RETURN;
					
				END IF;
				
				--RAISE Notice '%', 'testE';
				
				--==========================================================================================================
				--   Start Verify Module if Latest Report Update Module - Pre Verify is complete
				--==========================================================================================================
				
				INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
				VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Check Report Update - Pre-Verify Completion', 'dbo.BUILD_RPT_DATA', NULL, NULL);
				
				-- CALL dbo.verify_process_completion('Report Update - Pre-Verify', var_LOAD_STATUS);
				
				var_LOAD_STATUS := 'COMPLETE';
				
				IF LOWER(var_LOAD_STATUS) = LOWER('COMPLETE') THEN
					
					INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
					VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Report Update - Pre-Verify Completion Confirmed', 'dbo.BUILD_RPT_DATA', NULL, NULL);
					
					-- CALL dbo.verify_rpt_info_type(0, par_SingleReportID, 'Build Report');
					
					--==========================================================================================================================
					--   Report Verify has been completed for Spend transactions and will do the Inclusion rule validation for Sample transaction 
					--==========================================================================================================================
					-- CALL dbo.verify_rpt_info_smpl_type(0, par_SingleReportID, 'Build Report');
					
					var_LOAD_STATUS := NULL;
					
				ELSE
					
					INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
					VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Report Update - Pre-Verify Completion Not Confirmed', 'dbo.BUILD_RPT_DATA', NULL, NULL);
					
					RETURN;
					
				END IF;
				
				--RAISE Notice '%', 'testF';
				
				--==========================================================================================================
				--   Start Report Update Module - Post Verify if Latest  Verify Module is complete
				--==========================================================================================================
				
				INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
				VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Check Error Verification Completion', 'dbo.BUILD_RPT_DATA', NULL, NULL);
				
				--CALL dbo.verify_process_completion('Report Verify', var_LOAD_STATUS);
				
				var_LOAD_STATUS := 'COMPLETE';
		
				IF LOWER(var_LOAD_STATUS) = LOWER('COMPLETE') THEN
					
					INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
					VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Error Verification Completion Confirmed', 'dbo.BUILD_RPT_DATA', NULL, NULL);
					
					CALL dbo.update_rpt_info_type(0, 'Post-Verify', par_SingleReportID, NULL, 'Build Report', 'Detail');
					
					var_LOAD_STATUS := NULL;
					
				ELSE
					
					INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
					VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Error Verification Completion Not Confirmed', 'dbo.BUILD_RPT_DATA', NULL, NULL);
					
					RETURN;
					
				END IF;
		
				--==========================================================================================================
				--   Start Submission Request if Latest Update Module - Post Verify is complete
				--==========================================================================================================
				
				/* c3
				
				INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
				VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Check Report Update - Post-Verify Completion', 'dbo.BUILD_RPT_DATA', NULL, NULL);
				
				CALL dbo.verify_process_completion('Report Update - Post-Verify', var_LOAD_STATUS);
		
				IF LOWER(var_LOAD_STATUS) = LOWER('COMPLETE') THEN
					
					INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
					VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Report Update - Post-Verify Completion Confirmed', 'dbo.BUILD_RPT_DATA', NULL, NULL);
					
					CALL dbo.create_submsn_rqst('Build Report');
					
					var_LOAD_STATUS := NULL;
					
				ELSE
					
					INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
					VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Report Update - Post-Verify Completion Not Confirmed', 'dbo.BUILD_RPT_DATA', NULL, NULL);
					
					RETURN;
					
				END IF;
				
				--==========================================================================================================
				--   Start Auto Suspend with @RunAllReports parameter set to ‘Y’ if Latest Submission Request is complete
				--==========================================================================================================
				
				INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
				VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Check Report Submission Completion', 'dbo.BUILD_RPT_DATA', NULL, NULL);
				
				CALL dbo.verify_process_completion('Report Submission', var_LOAD_STATUS);
		
				IF LOWER(var_LOAD_STATUS) = LOWER('COMPLETE') THEN
					
					INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
					VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Report Submission Completion Confirmed', 'dbo.BUILD_RPT_DATA', NULL, NULL);
					
					CALL dbo.auto_suspend('Y', 'Build Report');
					
					var_LOAD_STATUS := NULL;
					
				ELSE
					
					INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
					VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Submission Requests Completion Not Confirmed', 'dbo.BUILD_RPT_DATA', NULL, NULL);
					
					RETURN;
					
				END IF;
				
				c3 */
				
				CALL dbo.sync_rpt_info (var_ReportType, 'Build Report');
				
				UPDATE dbo.rpt_cntrl_status AS rcs
				SET is_running = 0,
					last_status = 'Success',
					last_updt_dt = clock_timestamp()
				FROM dbo.rpt_cntrl AS rc
				WHERE rcs.rpt_type = rc.rpt_type
					AND rc.rpt_id = par_singlereportid;
						
			ELSE
			
				RAISE Notice '%', 'Same RPT_TYPE of ' || par_singlereportid || ' is In-Progress';
			
			END IF;
					
		ELSE
			
			RAISE Notice '%', 'No RPT_ID passed to run';
			
		END IF;
		
	EXCEPTION
		WHEN OTHERS THEN
			
			--ROLLBACK;
			
			error_catch$ERROR_NUMBER := '0';
			error_catch$ERROR_SEVERITY := '0';
			error_catch$ERROR_LINE := '0';
			error_catch$ERROR_PROCEDURE := 'BUILD_RPT_DATA';
		
			GET STACKED DIAGNOSTICS error_catch$ERROR_STATE = RETURNED_SQLSTATE,
				error_catch$ERROR_MESSAGE = MESSAGE_TEXT;
				
			/* c4
			
			CALL dbo.auto_suspend('Y', 'Build Report');
			
			c4 */
			
			UPDATE dbo.rpt_cntrl_status AS rcs
			SET is_running = 0,
				last_status = 'Failed',
				last_updt_dt = clock_timestamp()
			FROM dbo.rpt_cntrl AS rc
			WHERE rcs.rpt_type = rc.rpt_type
				AND rc.rpt_id = par_singlereportid;
			
			INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
			VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'ERROR :' || ' | Error Number = ' || COALESCE(CAST (error_catch$ERROR_NUMBER AS VARCHAR(10)), '') || ' | Error Line = ' || COALESCE(CAST (error_catch$ERROR_LINE AS VARCHAR(10)), '') || ' | Error Message = ' || COALESCE(CAST (error_catch$ERROR_MESSAGE AS VARCHAR(1000)), ''), 'dbo.BUILD_RPT_DATA', NULL, NULL);
		
			RETURN;
	
    END;
	
    --========================================================================================================
	
    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES ('Build Report', 'Build Report', NULL, clock_timestamp(), current_database(), 'Process Ended', 'dbo.BUILD_RPT_DATA', NULL, NULL);
	
END;
$BODY$;
ALTER PROCEDURE dbo.build_rpt_data_type(character varying)
    OWNER TO pgadmin;
