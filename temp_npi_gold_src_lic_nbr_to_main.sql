-- PROCEDURE: dbo.temp_npi_gold_src_lic_nbr_to_main()

-- DROP PROCEDURE IF EXISTS dbo.temp_npi_gold_src_lic_nbr_to_main();

CREATE OR REPLACE PROCEDURE dbo.temp_npi_gold_src_lic_nbr_to_main(
	)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE

    var_count_temp INTEGER;
	var_count_main INTEGER;
	
BEGIN

	SELECT COUNT(1)
	INTO var_count_temp 
	FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR;
	
	IF (var_count_temp > 0) THEN
		
		SELECT COUNT(1)
		INTO var_count_main 
		FROM dbo.NPI_GOLD_SRC_LIC_NBR;
		
		-- insert pre-count to masterrunlog
		
		RAISE Notice '%', cast(var_count_main as varchar(20));
		
		TRUNCATE TABLE dbo.NPI_GOLD_SRC_LIC_NBR;
		
		INSERT INTO dbo.NPI_GOLD_SRC_LIC_NBR
		SELECT gs_npi_nbr, state_1 AS gs_state_code, lcns_1 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_1 IS NOT NULL AND state_1 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_2 AS gs_state_code, lcns_2 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_2 IS NOT NULL AND state_2 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_3 AS gs_state_code, lcns_3 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_3 IS NOT NULL AND state_3 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_4 AS gs_state_code, lcns_4 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_4 IS NOT NULL AND state_4 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_5 AS gs_state_code, lcns_5 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_5 IS NOT NULL AND state_5 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_6 AS gs_state_code, lcns_6 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_6 IS NOT NULL AND state_6 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_7 AS gs_state_code, lcns_7 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_7 IS NOT NULL AND state_7 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_8 AS gs_state_code, lcns_8 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_8 IS NOT NULL AND state_8 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_9 AS gs_state_code, lcns_9 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_9 IS NOT NULL AND state_9 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_10 AS gs_state_code, lcns_10 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_10 IS NOT NULL AND state_10 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_11 AS gs_state_code, lcns_11 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_11 IS NOT NULL AND state_11 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_12 AS gs_state_code, lcns_12 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_12 IS NOT NULL AND state_12 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_13 AS gs_state_code, lcns_13 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_13 IS NOT NULL AND state_13 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_14 AS gs_state_code, lcns_14 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_14 IS NOT NULL AND state_14 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_15 AS gs_state_code, lcns_15 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_15 IS NOT NULL AND state_15 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_16 AS gs_state_code, lcns_16 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_16 IS NOT NULL AND state_16 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_17 AS gs_state_code, lcns_17 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_17 IS NOT NULL AND state_17 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_18 AS gs_state_code, lcns_18 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_18 IS NOT NULL AND state_18 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_19 AS gs_state_code, lcns_19 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_19 IS NOT NULL AND state_19 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_20 AS gs_state_code, lcns_20 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_20 IS NOT NULL AND state_20 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_21 AS gs_state_code, lcns_21 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_21 IS NOT NULL AND state_21 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_22 AS gs_state_code, lcns_22 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_22 IS NOT NULL AND state_22 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_23 AS gs_state_code, lcns_23 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_23 IS NOT NULL AND state_23 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_24 AS gs_state_code, lcns_24 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_24 IS NOT NULL AND state_24 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_25 AS gs_state_code, lcns_25 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_25 IS NOT NULL AND state_25 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_26 AS gs_state_code, lcns_26 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_26 IS NOT NULL AND state_26 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_27 AS gs_state_code, lcns_27 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_27 IS NOT NULL AND state_27 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_28 AS gs_state_code, lcns_28 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_28 IS NOT NULL AND state_28 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_29 AS gs_state_code, lcns_29 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_29 IS NOT NULL AND state_29 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_30 AS gs_state_code, lcns_30 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_30 IS NOT NULL AND state_30 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_31 AS gs_state_code, lcns_31 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_31 IS NOT NULL AND state_31 != ''
		UNION ALL
		SELECT gs_npi_nbr, state_32 AS gs_state_code, lcns_32 AS gs_state_lic_nbr, NOW(), 'pg_admin' FROM dbo.temp_NPI_GOLD_SRC_LIC_NBR WHERE state_32 IS NOT NULL AND state_32 != '';

		var_count_main := 0;

		SELECT COUNT(1)
		INTO var_count_main 
		FROM dbo.NPI_GOLD_SRC_LIC_NBR;
		
		-- insert post-count to masterrunlog
		
		RAISE Notice '%', cast(var_count_main as varchar(20));
	
	END IF;
	  
END;
$BODY$;
ALTER PROCEDURE dbo.temp_npi_gold_src_lic_nbr_to_main()
    OWNER TO pgadmin;
