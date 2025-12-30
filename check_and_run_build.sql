-- PROCEDURE: dbo.check_and_run_build()

-- DROP PROCEDURE IF EXISTS dbo.check_and_run_build();

CREATE OR REPLACE PROCEDURE dbo.check_and_run_build(
	)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
	var_RPT_SBMSN_ID INTEGER;
	var_rcrd_key INTEGER;
	var_rpt_id VARCHAR(100);
	var_RPT_SBMSN_PREFERENCE VARCHAR(10);
	var_EXT_NM VARCHAR(100);
BEGIN
    -- Fetch the earliest requested build that is not running
	DROP TABLE IF EXISTS dbo.rec_table;
	
	CREATE TABLE dbo.rec_table (rpt_type varchar(100), rpt_id varchar(100), rcrd_key integer, RPT_SBMSN_PREFERENCE varchar(10));
	
	INSERT INTO dbo.rec_table
    SELECT 
        rss.rpt_type, 
        rss.rpt_id,
		rss.rcrd_key,
		rss.RPT_SBMSN_PREFERENCE
    FROM 
        dbo.RPT_SUBMSN_STATUS rss
    INNER JOIN 
        dbo.rpt_cntrl_status rcs 
    ON 
        rss.rpt_type = rcs.rpt_type
    WHERE 
        rss.build_status = 'Requested'
        AND rcs.is_running = '0'
    ORDER BY 
        rss.RCRD_CRTD_DT ASC
    LIMIT 1;
	
	select rcrd_key into var_rcrd_key from dbo.rec_table;
	select rpt_id into var_rpt_id from dbo.rec_table;
	select RPT_SBMSN_PREFERENCE into var_RPT_SBMSN_PREFERENCE from dbo.rec_table;

    -- If a build request is found, run the build procedure
    IF var_rpt_id IS NOT NULL THEN
	
		INSERT INTO dbo.rpt_submsn (RPT_SBMSN_STATUS_CD, RPT_SBMSN_TYP_CD, RPT_ID, EXT_NM, RPT_SBMSN_DESC, FILE_CONFIG_CD, RPT_SBMSN_RSN_CD, RPT_SBMSN_RQSTD_GEN_DT,
			DEST_FILE_ID, SUBMIT_ENTY_ID, SUBMIT_ENTY_NM, CNSLDTD_RPT_IND, LAST_UPDT_DT, LAST_UPDT_USR, RCRD_CRTD_DT, RCRD_CRTD_USR, RATIONALE)

		SELECT 'Requested', RPT_SBMSN_TYP_CD, rs.RPT_ID, reg.EXT_NM, RPT_SBMSN_DESC, FILE_CONFIG_CD, 'Manual' AS RPT_SBMSN_RSN_CD, NOW() AS RPT_SBMSN_RQSTD_GEN_DT,
			NULL AS DEST_FILE_ID, NULL AS SUBMIT_ENTY_ID, NULL AS SUBMIT_ENTY_NM, NULL AS CNSLDTD_RPT_IND, NOW() AS LAST_UPDT_DT, RCRD_CRTD_USR AS LAST_UPDT_USR,
			RCRD_CRTD_DT, RCRD_CRTD_USR, 'On-Demand_' || rs.RCRD_KEY
		FROM dbo.RPT_SUBMSN_STATUS rs
		LEFT JOIN dbo.RPT_EXTRACT_GENL reg
			ON rs.RPT_ID = reg.RPT_ID
		WHERE rs.RCRD_KEY = var_rcrd_key
		LIMIT 1;
	
		UPDATE dbo.RPT_SUBMSN_STATUS
        SET build_status = 'In Progress'
        WHERE rcrd_key = var_rcrd_key;
	
        -- CALL dbo.build_rpt_data_type(var_rpt_id);
		-- RAISE Notice '%', 'Running Build';
		
		UPDATE dbo.RPT_SUBMSN_STATUS
        SET build_status = 'Build Completed'
        WHERE rcrd_key = var_rcrd_key;
		
		select EXT_NM into var_EXT_NM from dbo.rpt_submsn
		where RPT_ID = var_rpt_id
		and RATIONALE = 'On-Demand_' || var_rcrd_key;
		
		-- Run extarct for particualar report
		-- CALL dbo.EXTRACT_ANALYTICS_DATA (0, var_EXT_NM, 'Daily', NULL)
		
		select RPT_SBMSN_ID into var_RPT_SBMSN_ID from dbo.rpt_submsn
		where RPT_ID = var_rpt_id
		and RATIONALE = 'On-Demand_' || var_rcrd_key;
		
		UPDATE dbo.RPT_SUBMSN_STATUS
        SET ref_sbmsn_id = var_RPT_SBMSN_ID
        WHERE rcrd_key = var_rcrd_key; 
		
		IF (var_RPT_SBMSN_PREFERENCE = 'N') THEN
		
			DELETE from dbo.rpt_submsn
			WHERE RPT_SBMSN_ID = var_RPT_SBMSN_ID;
			
			UPDATE dbo.rpt_info
			set RPT_SBMSN_ID = NULL
			WHERE RPT_SBMSN_ID = var_RPT_SBMSN_ID;
			
		END IF;
		
    ELSE
        RAISE NOTICE 'No build requested or all requested builds are currently running.';
    END IF;
END;
$BODY$;
ALTER PROCEDURE dbo.check_and_run_build()
    OWNER TO pgadmin;
