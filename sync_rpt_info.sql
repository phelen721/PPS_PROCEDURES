-- PROCEDURE: dbo.sync_rpt_info(character varying, character varying)

-- DROP PROCEDURE IF EXISTS dbo.sync_rpt_info(character varying, character varying);

CREATE OR REPLACE PROCEDURE dbo.sync_rpt_info(
	IN par_singlereport_type character varying DEFAULT NULL::character varying,
	IN par_parentprocess character varying DEFAULT NULL::character varying)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    
    var_ReportType VARCHAR(50) DEFAULT NULL;
	var_ReportTable VARCHAR(200) DEFAULT NULL;
	var_Cnt integer DEFAULT NULL;
	var_total_start_count integer DEFAULT NULL;
	var_total_end_count integer DEFAULT NULL;
	var_querystring Text;
    
    sync_tables CURSOR FOR
	Select distinct rpt_type from (
	Select 
	CASE WHEN par_singlereport_type  IS NOT NULL THEN par_singlereport_type 
	ELSE
	rc.rpt_type 
		END  as rpt_type
	FROM dbo.rpt_cntrl AS rc) as RT;
	
    error_catch$ERROR_NUMBER TEXT;
    error_catch$ERROR_SEVERITY TEXT;
    error_catch$ERROR_STATE TEXT;
    error_catch$ERROR_LINE TEXT;
    error_catch$ERROR_PROCEDURE TEXT;
    error_catch$ERROR_MESSAGE TEXT;
	
BEGIN
    
	INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES (par_ParentProcess, 'Report Info Table Sync', 'RPT_INFO', clock_timestamp(), current_database(), 'Process Started', 'dbo.sync_rpt_info', NULL, NULL);
    
	OPEN sync_tables;
	FETCH NEXT FROM sync_tables INTO var_ReportType;
	
	BEGIN	
	
		SELECT COUNT(*) INTO var_total_start_count FROM dbo.RPT_INFO;
		INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
					VALUES (par_ParentProcess, 'Report Info Table Sync', 'RPT_INFO', clock_timestamp(), current_database(), 'Record Count before execution', 'dbo.sync_rpt_info', var_total_start_count, NULL);
			
		LOOP
		EXIT WHEN var_ReportType IS NULL;
		
		var_ReportTable := 'rpt_info_' || REPLACE(LOWER(var_ReportType), '-', '_');
		
			IF EXISTS (SELECT 1
				FROM information_schema.tables
				WHERE table_schema = 'dbo'
				AND table_name = var_ReportTable
			) THEN

				DELETE FROM dbo.RPT_INFO where RPT_TYPE = var_ReportType;
				
				var_querystring := CONCAT('INSERT INTO dbo.RPT_INFO
				OVERRIDING SYSTEM VALUE
				SELECT * from dbo.' , var_ReportTable);
				EXECUTE var_querystring;
			
				GET DIAGNOSTICS var_Cnt = ROW_COUNT;
				
				var_querystring := 'DELETE FROM dbo.' || var_ReportTable || ' where RPT_TYPE = ''' || var_ReportType || '''';
				EXECUTE var_querystring;
				
				INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
					VALUES (par_ParentProcess, 'Report Info Table Sync', var_ReportTable, clock_timestamp(), current_database(), 'Record Count', 'dbo.sync_rpt_info', var_Cnt, NULL);
					
			END IF;
		
		FETCH NEXT FROM sync_tables INTO var_ReportType;
		END LOOP;
		
	CLOSE sync_tables;

	EXCEPTION
            WHEN OTHERS THEN
                error_catch$ERROR_NUMBER := '0';
                error_catch$ERROR_SEVERITY := '0';
                error_catch$ERROR_LINE := '0';
                error_catch$ERROR_PROCEDURE := 'sync_rpt_info';
                GET STACKED DIAGNOSTICS error_catch$ERROR_STATE = RETURNED_SQLSTATE,
                    error_catch$ERROR_MESSAGE = MESSAGE_TEXT;
                INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                VALUES (par_ParentProcess, 'Report Info Table Sync', NULL, clock_timestamp(), current_database(), 'ERROR: ' || ' | Error Number = ' || COALESCE(CAST (error_catch$ERROR_NUMBER AS VARCHAR(10)), '') || ' | Error Line = ' || COALESCE(CAST (error_catch$ERROR_LINE AS VARCHAR(10)), '') || ' | Error Message = ' || COALESCE(error_catch$ERROR_MESSAGE, ''), 'dbo.RPT_INFO', NULL, NULL);
                RETURN;
    END;

	SELECT COUNT(*) INTO var_total_end_count FROM dbo.RPT_INFO;
	
	INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
		VALUES (par_ParentProcess, 'Report Info Table Sync', 'RPT_INFO', clock_timestamp(), current_database(), 'Record Count After execution', 'dbo.sync_rpt_info', var_total_end_count, NULL);
			   
	INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
		VALUES (par_ParentProcess, 'Report Info Table Sync', 'RPT_INFO', clock_timestamp(), current_database(), 'Process Ended', 'dbo.sync_rpt_info', NULL, NULL);

END;
$BODY$;
ALTER PROCEDURE dbo.sync_rpt_info(character varying, character varying)
    OWNER TO pgadmin;
