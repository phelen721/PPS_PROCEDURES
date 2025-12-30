-- PROCEDURE: dbo.temp_npi_prvdr_lic_nbr_info_to_main()

-- DROP PROCEDURE IF EXISTS dbo.temp_npi_prvdr_lic_nbr_info_to_main();

CREATE OR REPLACE PROCEDURE dbo.temp_npi_prvdr_lic_nbr_info_to_main(
	)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE

    var_count_temp INTEGER;
	var_count_main INTEGER;
	
BEGIN

	SELECT COUNT(1)
	INTO var_count_temp 
	FROM dbo.temp_npi_prvdr_lic_nbr_info;
	
	IF (var_count_temp > 0) THEN
		
		SELECT COUNT(1)
		INTO var_count_main 
		FROM dbo.npi_prvdr_lic_nbr_info;
		
		-- insert pre-count to masterrunlog
		
		RAISE Notice '%', cast(var_count_main as varchar(20));
		
		TRUNCATE TABLE dbo.npi_prvdr_lic_nbr_info;
		
		INSERT INTO dbo.npi_prvdr_lic_nbr_info
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(hcp_tc_1, '') AS hcp_tc_1, NULLIF(license_1, '') AS license_1, NULLIF(state_code_1, '') AS state_code_1, NULLIF(hcp_switch_1, '') AS hcp_switch_1, NULLIF(hcp_group_1, '') AS hcp_group_1, NULLIF(state_code_1, '') || '-' || NULLIF(license_1, ''), NOW(), 'pg_admin' FROM dbo.temp_npi_prvdr_lic_nbr_info WHERE hcp_tc_1 IS NOT NULL AND hcp_tc_1 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(hcp_tc_2, '') AS hcp_tc_2, NULLIF(license_2, '') AS license_2, NULLIF(state_code_2, '') AS state_code_2, NULLIF(hcp_switch_2, '') AS hcp_switch_2, NULLIF(hcp_group_2, '') AS hcp_group_2, NULLIF(state_code_2, '') || '-' || NULLIF(license_2, ''), NOW(), 'pg_admin' FROM dbo.temp_npi_prvdr_lic_nbr_info WHERE hcp_tc_2 IS NOT NULL AND hcp_tc_2 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(hcp_tc_3, '') AS hcp_tc_3, NULLIF(license_3, '') AS license_3, NULLIF(state_code_3, '') AS state_code_3, NULLIF(hcp_switch_3, '') AS hcp_switch_3, NULLIF(hcp_group_3, '') AS hcp_group_3, NULLIF(state_code_3, '') || '-' || NULLIF(license_3, ''), NOW(), 'pg_admin' FROM dbo.temp_npi_prvdr_lic_nbr_info WHERE hcp_tc_3 IS NOT NULL AND hcp_tc_3 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(hcp_tc_4, '') AS hcp_tc_4, NULLIF(license_4, '') AS license_4, NULLIF(state_code_4, '') AS state_code_4, NULLIF(hcp_switch_4, '') AS hcp_switch_4, NULLIF(hcp_group_4, '') AS hcp_group_4, NULLIF(state_code_4, '') || '-' || NULLIF(license_4, ''), NOW(), 'pg_admin' FROM dbo.temp_npi_prvdr_lic_nbr_info WHERE hcp_tc_4 IS NOT NULL AND hcp_tc_4 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(hcp_tc_5, '') AS hcp_tc_5, NULLIF(license_5, '') AS license_5, NULLIF(state_code_5, '') AS state_code_5, NULLIF(hcp_switch_5, '') AS hcp_switch_5, NULLIF(hcp_group_5, '') AS hcp_group_5, NULLIF(state_code_5, '') || '-' || NULLIF(license_5, ''), NOW(), 'pg_admin' FROM dbo.temp_npi_prvdr_lic_nbr_info WHERE hcp_tc_5 IS NOT NULL AND hcp_tc_5 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(hcp_tc_6, '') AS hcp_tc_6, NULLIF(license_6, '') AS license_6, NULLIF(state_code_6, '') AS state_code_6, NULLIF(hcp_switch_6, '') AS hcp_switch_6, NULLIF(hcp_group_6, '') AS hcp_group_6, NULLIF(state_code_6, '') || '-' || NULLIF(license_6, ''), NOW(), 'pg_admin' FROM dbo.temp_npi_prvdr_lic_nbr_info WHERE hcp_tc_6 IS NOT NULL AND hcp_tc_6 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(hcp_tc_7, '') AS hcp_tc_7, NULLIF(license_7, '') AS license_7, NULLIF(state_code_7, '') AS state_code_7, NULLIF(hcp_switch_7, '') AS hcp_switch_7, NULLIF(hcp_group_7, '') AS hcp_group_7, NULLIF(state_code_7, '') || '-' || NULLIF(license_7, ''), NOW(), 'pg_admin' FROM dbo.temp_npi_prvdr_lic_nbr_info WHERE hcp_tc_7 IS NOT NULL AND hcp_tc_7 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(hcp_tc_8, '') AS hcp_tc_8, NULLIF(license_8, '') AS license_8, NULLIF(state_code_8, '') AS state_code_8, NULLIF(hcp_switch_8, '') AS hcp_switch_8, NULLIF(hcp_group_8, '') AS hcp_group_8, NULLIF(state_code_8, '') || '-' || NULLIF(license_8, ''), NOW(), 'pg_admin' FROM dbo.temp_npi_prvdr_lic_nbr_info WHERE hcp_tc_8 IS NOT NULL AND hcp_tc_8 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(hcp_tc_9, '') AS hcp_tc_9, NULLIF(license_9, '') AS license_9, NULLIF(state_code_9, '') AS state_code_9, NULLIF(hcp_switch_9, '') AS hcp_switch_9, NULLIF(hcp_group_9, '') AS hcp_group_9, NULLIF(state_code_9, '') || '-' || NULLIF(license_9, ''), NOW(), 'pg_admin' FROM dbo.temp_npi_prvdr_lic_nbr_info WHERE hcp_tc_9 IS NOT NULL AND hcp_tc_9 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(hcp_tc_10, '') AS hcp_tc_10, NULLIF(license_10, '') AS license_10, NULLIF(state_code_10, '') AS state_code_10, NULLIF(hcp_switch_10, '') AS hcp_switch_10, NULLIF(hcp_group_10, '') AS hcp_group_10, NULLIF(state_code_10, '') || '-' || NULLIF(license_10, ''), NOW(), 'pg_admin' FROM dbo.temp_npi_prvdr_lic_nbr_info WHERE hcp_tc_10 IS NOT NULL AND hcp_tc_10 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(hcp_tc_11, '') AS hcp_tc_11, NULLIF(license_11, '') AS license_11, NULLIF(state_code_11, '') AS state_code_11, NULLIF(hcp_switch_11, '') AS hcp_switch_11, NULLIF(hcp_group_11, '') AS hcp_group_11, NULLIF(state_code_11, '') || '-' || NULLIF(license_11, ''), NOW(), 'pg_admin' FROM dbo.temp_npi_prvdr_lic_nbr_info WHERE hcp_tc_11 IS NOT NULL AND hcp_tc_11 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(hcp_tc_12, '') AS hcp_tc_12, NULLIF(license_12, '') AS license_12, NULLIF(state_code_12, '') AS state_code_12, NULLIF(hcp_switch_12, '') AS hcp_switch_12, NULLIF(hcp_group_12, '') AS hcp_group_12, NULLIF(state_code_12, '') || '-' || NULLIF(license_12, ''), NOW(), 'pg_admin' FROM dbo.temp_npi_prvdr_lic_nbr_info WHERE hcp_tc_12 IS NOT NULL AND hcp_tc_12 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(hcp_tc_13, '') AS hcp_tc_13, NULLIF(license_13, '') AS license_13, NULLIF(state_code_13, '') AS state_code_13, NULLIF(hcp_switch_13, '') AS hcp_switch_13, NULLIF(hcp_group_13, '') AS hcp_group_13, NULLIF(state_code_13, '') || '-' || NULLIF(license_13, ''), NOW(), 'pg_admin' FROM dbo.temp_npi_prvdr_lic_nbr_info WHERE hcp_tc_13 IS NOT NULL AND hcp_tc_13 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(hcp_tc_14, '') AS hcp_tc_14, NULLIF(license_14, '') AS license_14, NULLIF(state_code_14, '') AS state_code_14, NULLIF(hcp_switch_14, '') AS hcp_switch_14, NULLIF(hcp_group_14, '') AS hcp_group_14, NULLIF(state_code_14, '') || '-' || NULLIF(license_14, ''), NOW(), 'pg_admin' FROM dbo.temp_npi_prvdr_lic_nbr_info WHERE hcp_tc_14 IS NOT NULL AND hcp_tc_14 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(hcp_tc_15, '') AS hcp_tc_15, NULLIF(license_15, '') AS license_15, NULLIF(state_code_15, '') AS state_code_15, NULLIF(hcp_switch_15, '') AS hcp_switch_15, NULLIF(hcp_group_15, '') AS hcp_group_15, NULLIF(state_code_15, '') || '-' || NULLIF(license_15, ''), NOW(), 'pg_admin' FROM dbo.temp_npi_prvdr_lic_nbr_info WHERE hcp_tc_15 IS NOT NULL AND hcp_tc_15 != '';

		var_count_main := 0;

		SELECT COUNT(1)
		INTO var_count_main 
		FROM dbo.npi_prvdr_lic_nbr_info;
		
		-- insert post-count to masterrunlog
		
		RAISE Notice '%', cast(var_count_main as varchar(20));
	
	END IF;
	  
END;
$BODY$;
ALTER PROCEDURE dbo.temp_npi_prvdr_lic_nbr_info_to_main()
    OWNER TO pgadmin;
