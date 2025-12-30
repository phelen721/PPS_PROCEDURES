-- PROCEDURE: dbo.temp_npi_othr_prvdr_info_to_main()

-- DROP PROCEDURE IF EXISTS dbo.temp_npi_othr_prvdr_info_to_main();

CREATE OR REPLACE PROCEDURE dbo.temp_npi_othr_prvdr_info_to_main(
	)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE

    var_count_temp INTEGER;
	var_count_main INTEGER;
	
BEGIN

	SELECT COUNT(1)
	INTO var_count_temp 
	FROM dbo.temp_npi_othr_prvdr_info;
	
	IF (var_count_temp > 0) THEN
		
		SELECT COUNT(1)
		INTO var_count_main 
		FROM dbo.npi_othr_prvdr_info;
		
		-- insert pre-count to masterrunlog
		
		RAISE Notice '%', cast(var_count_main as varchar(20));
		
		TRUNCATE TABLE dbo.npi_othr_prvdr_info;
		
		INSERT INTO dbo.npi_othr_prvdr_info
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_1, '') AS prvdr_id_1, NULLIF(prvdr_id_typ_cd_1, '') AS prvdr_id_typ_cd_1, NULLIF(prvdr_st_cd_1, '') AS prvdr_st_cd_1, NULLIF(prcdr_issuer_nm_1, '') AS prcdr_issuer_nm_1, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_1 IS NOT NULL AND prvdr_id_1 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_2, '') AS prvdr_id_2, NULLIF(prvdr_id_typ_cd_2, '') AS prvdr_id_typ_cd_2, NULLIF(prvdr_st_cd_2, '') AS prvdr_st_cd_2, NULLIF(prcdr_issuer_nm_2, '') AS prcdr_issuer_nm_2, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_2 IS NOT NULL AND prvdr_id_2 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_3, '') AS prvdr_id_3, NULLIF(prvdr_id_typ_cd_3, '') AS prvdr_id_typ_cd_3, NULLIF(prvdr_st_cd_3, '') AS prvdr_st_cd_3, NULLIF(prcdr_issuer_nm_3, '') AS prcdr_issuer_nm_3, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_3 IS NOT NULL AND prvdr_id_3 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_4, '') AS prvdr_id_4, NULLIF(prvdr_id_typ_cd_4, '') AS prvdr_id_typ_cd_4, NULLIF(prvdr_st_cd_4, '') AS prvdr_st_cd_4, NULLIF(prcdr_issuer_nm_4, '') AS prcdr_issuer_nm_4, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_4 IS NOT NULL AND prvdr_id_4 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_5, '') AS prvdr_id_5, NULLIF(prvdr_id_typ_cd_5, '') AS prvdr_id_typ_cd_5, NULLIF(prvdr_st_cd_5, '') AS prvdr_st_cd_5, NULLIF(prcdr_issuer_nm_5, '') AS prcdr_issuer_nm_5, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_5 IS NOT NULL AND prvdr_id_5 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_6, '') AS prvdr_id_6, NULLIF(prvdr_id_typ_cd_6, '') AS prvdr_id_typ_cd_6, NULLIF(prvdr_st_cd_6, '') AS prvdr_st_cd_6, NULLIF(prcdr_issuer_nm_6, '') AS prcdr_issuer_nm_6, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_6 IS NOT NULL AND prvdr_id_6 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_7, '') AS prvdr_id_7, NULLIF(prvdr_id_typ_cd_7, '') AS prvdr_id_typ_cd_7, NULLIF(prvdr_st_cd_7, '') AS prvdr_st_cd_7, NULLIF(prcdr_issuer_nm_7, '') AS prcdr_issuer_nm_7, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_7 IS NOT NULL AND prvdr_id_7 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_8, '') AS prvdr_id_8, NULLIF(prvdr_id_typ_cd_8, '') AS prvdr_id_typ_cd_8, NULLIF(prvdr_st_cd_8, '') AS prvdr_st_cd_8, NULLIF(prcdr_issuer_nm_8, '') AS prcdr_issuer_nm_8, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_8 IS NOT NULL AND prvdr_id_8 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_9, '') AS prvdr_id_9, NULLIF(prvdr_id_typ_cd_9, '') AS prvdr_id_typ_cd_9, NULLIF(prvdr_st_cd_9, '') AS prvdr_st_cd_9, NULLIF(prcdr_issuer_nm_9, '') AS prcdr_issuer_nm_9, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_9 IS NOT NULL AND prvdr_id_9 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_10, '') AS prvdr_id_10, NULLIF(prvdr_id_typ_cd_10, '') AS prvdr_id_typ_cd_10, NULLIF(prvdr_st_cd_10, '') AS prvdr_st_cd_10, NULLIF(prcdr_issuer_nm_10, '') AS prcdr_issuer_nm_10, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_10 IS NOT NULL AND prvdr_id_10 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_11, '') AS prvdr_id_11, NULLIF(prvdr_id_typ_cd_11, '') AS prvdr_id_typ_cd_11, NULLIF(prvdr_st_cd_11, '') AS prvdr_st_cd_11, NULLIF(prcdr_issuer_nm_11, '') AS prcdr_issuer_nm_11, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_11 IS NOT NULL AND prvdr_id_11 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_12, '') AS prvdr_id_12, NULLIF(prvdr_id_typ_cd_12, '') AS prvdr_id_typ_cd_12, NULLIF(prvdr_st_cd_12, '') AS prvdr_st_cd_12, NULLIF(prcdr_issuer_nm_12, '') AS prcdr_issuer_nm_12, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_12 IS NOT NULL AND prvdr_id_12 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_13, '') AS prvdr_id_13, NULLIF(prvdr_id_typ_cd_13, '') AS prvdr_id_typ_cd_13, NULLIF(prvdr_st_cd_13, '') AS prvdr_st_cd_13, NULLIF(prcdr_issuer_nm_13, '') AS prcdr_issuer_nm_13, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_13 IS NOT NULL AND prvdr_id_13 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_14, '') AS prvdr_id_14, NULLIF(prvdr_id_typ_cd_14, '') AS prvdr_id_typ_cd_14, NULLIF(prvdr_st_cd_14, '') AS prvdr_st_cd_14, NULLIF(prcdr_issuer_nm_14, '') AS prcdr_issuer_nm_14, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_14 IS NOT NULL AND prvdr_id_14 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_15, '') AS prvdr_id_15, NULLIF(prvdr_id_typ_cd_15, '') AS prvdr_id_typ_cd_15, NULLIF(prvdr_st_cd_15, '') AS prvdr_st_cd_15, NULLIF(prcdr_issuer_nm_15, '') AS prcdr_issuer_nm_15, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_15 IS NOT NULL AND prvdr_id_15 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_16, '') AS prvdr_id_16, NULLIF(prvdr_id_typ_cd_16, '') AS prvdr_id_typ_cd_16, NULLIF(prvdr_st_cd_16, '') AS prvdr_st_cd_16, NULLIF(prcdr_issuer_nm_16, '') AS prcdr_issuer_nm_16, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_16 IS NOT NULL AND prvdr_id_16 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_17, '') AS prvdr_id_17, NULLIF(prvdr_id_typ_cd_17, '') AS prvdr_id_typ_cd_17, NULLIF(prvdr_st_cd_17, '') AS prvdr_st_cd_17, NULLIF(prcdr_issuer_nm_17, '') AS prcdr_issuer_nm_17, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_17 IS NOT NULL AND prvdr_id_17 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_18, '') AS prvdr_id_18, NULLIF(prvdr_id_typ_cd_18, '') AS prvdr_id_typ_cd_18, NULLIF(prvdr_st_cd_18, '') AS prvdr_st_cd_18, NULLIF(prcdr_issuer_nm_18, '') AS prcdr_issuer_nm_18, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_18 IS NOT NULL AND prvdr_id_18 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_19, '') AS prvdr_id_19, NULLIF(prvdr_id_typ_cd_19, '') AS prvdr_id_typ_cd_19, NULLIF(prvdr_st_cd_19, '') AS prvdr_st_cd_19, NULLIF(prcdr_issuer_nm_19, '') AS prcdr_issuer_nm_19, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_19 IS NOT NULL AND prvdr_id_19 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_20, '') AS prvdr_id_20, NULLIF(prvdr_id_typ_cd_20, '') AS prvdr_id_typ_cd_20, NULLIF(prvdr_st_cd_20, '') AS prvdr_st_cd_20, NULLIF(prcdr_issuer_nm_20, '') AS prcdr_issuer_nm_20, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_20 IS NOT NULL AND prvdr_id_20 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_21, '') AS prvdr_id_21, NULLIF(prvdr_id_typ_cd_21, '') AS prvdr_id_typ_cd_21, NULLIF(prvdr_st_cd_21, '') AS prvdr_st_cd_21, NULLIF(prcdr_issuer_nm_21, '') AS prcdr_issuer_nm_21, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_21 IS NOT NULL AND prvdr_id_21 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_22, '') AS prvdr_id_22, NULLIF(prvdr_id_typ_cd_22, '') AS prvdr_id_typ_cd_22, NULLIF(prvdr_st_cd_22, '') AS prvdr_st_cd_22, NULLIF(prcdr_issuer_nm_22, '') AS prcdr_issuer_nm_22, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_22 IS NOT NULL AND prvdr_id_22 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_23, '') AS prvdr_id_23, NULLIF(prvdr_id_typ_cd_23, '') AS prvdr_id_typ_cd_23, NULLIF(prvdr_st_cd_23, '') AS prvdr_st_cd_23, NULLIF(prcdr_issuer_nm_23, '') AS prcdr_issuer_nm_23, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_23 IS NOT NULL AND prvdr_id_23 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_24, '') AS prvdr_id_24, NULLIF(prvdr_id_typ_cd_24, '') AS prvdr_id_typ_cd_24, NULLIF(prvdr_st_cd_24, '') AS prvdr_st_cd_24, NULLIF(prcdr_issuer_nm_24, '') AS prcdr_issuer_nm_24, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_24 IS NOT NULL AND prvdr_id_24 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_25, '') AS prvdr_id_25, NULLIF(prvdr_id_typ_cd_25, '') AS prvdr_id_typ_cd_25, NULLIF(prvdr_st_cd_25, '') AS prvdr_st_cd_25, NULLIF(prcdr_issuer_nm_25, '') AS prcdr_issuer_nm_25, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_25 IS NOT NULL AND prvdr_id_25 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_26, '') AS prvdr_id_26, NULLIF(prvdr_id_typ_cd_26, '') AS prvdr_id_typ_cd_26, NULLIF(prvdr_st_cd_26, '') AS prvdr_st_cd_26, NULLIF(prcdr_issuer_nm_26, '') AS prcdr_issuer_nm_26, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_26 IS NOT NULL AND prvdr_id_26 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_27, '') AS prvdr_id_27, NULLIF(prvdr_id_typ_cd_27, '') AS prvdr_id_typ_cd_27, NULLIF(prvdr_st_cd_27, '') AS prvdr_st_cd_27, NULLIF(prcdr_issuer_nm_27, '') AS prcdr_issuer_nm_27, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_27 IS NOT NULL AND prvdr_id_27 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_28, '') AS prvdr_id_28, NULLIF(prvdr_id_typ_cd_28, '') AS prvdr_id_typ_cd_28, NULLIF(prvdr_st_cd_28, '') AS prvdr_st_cd_28, NULLIF(prcdr_issuer_nm_28, '') AS prcdr_issuer_nm_28, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_28 IS NOT NULL AND prvdr_id_28 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_29, '') AS prvdr_id_29, NULLIF(prvdr_id_typ_cd_29, '') AS prvdr_id_typ_cd_29, NULLIF(prvdr_st_cd_29, '') AS prvdr_st_cd_29, NULLIF(prcdr_issuer_nm_29, '') AS prcdr_issuer_nm_29, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_29 IS NOT NULL AND prvdr_id_29 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_30, '') AS prvdr_id_30, NULLIF(prvdr_id_typ_cd_30, '') AS prvdr_id_typ_cd_30, NULLIF(prvdr_st_cd_30, '') AS prvdr_st_cd_30, NULLIF(prcdr_issuer_nm_30, '') AS prcdr_issuer_nm_30, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_30 IS NOT NULL AND prvdr_id_30 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_31, '') AS prvdr_id_31, NULLIF(prvdr_id_typ_cd_31, '') AS prvdr_id_typ_cd_31, NULLIF(prvdr_st_cd_31, '') AS prvdr_st_cd_31, NULLIF(prcdr_issuer_nm_31, '') AS prcdr_issuer_nm_31, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_31 IS NOT NULL AND prvdr_id_31 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_32, '') AS prvdr_id_32, NULLIF(prvdr_id_typ_cd_32, '') AS prvdr_id_typ_cd_32, NULLIF(prvdr_st_cd_32, '') AS prvdr_st_cd_32, NULLIF(prcdr_issuer_nm_32, '') AS prcdr_issuer_nm_32, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_32 IS NOT NULL AND prvdr_id_32 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_33, '') AS prvdr_id_33, NULLIF(prvdr_id_typ_cd_33, '') AS prvdr_id_typ_cd_33, NULLIF(prvdr_st_cd_33, '') AS prvdr_st_cd_33, NULLIF(prcdr_issuer_nm_33, '') AS prcdr_issuer_nm_33, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_33 IS NOT NULL AND prvdr_id_33 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_34, '') AS prvdr_id_34, NULLIF(prvdr_id_typ_cd_34, '') AS prvdr_id_typ_cd_34, NULLIF(prvdr_st_cd_34, '') AS prvdr_st_cd_34, NULLIF(prcdr_issuer_nm_34, '') AS prcdr_issuer_nm_34, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_34 IS NOT NULL AND prvdr_id_34 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_35, '') AS prvdr_id_35, NULLIF(prvdr_id_typ_cd_35, '') AS prvdr_id_typ_cd_35, NULLIF(prvdr_st_cd_35, '') AS prvdr_st_cd_35, NULLIF(prcdr_issuer_nm_35, '') AS prcdr_issuer_nm_35, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_35 IS NOT NULL AND prvdr_id_35 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_36, '') AS prvdr_id_36, NULLIF(prvdr_id_typ_cd_36, '') AS prvdr_id_typ_cd_36, NULLIF(prvdr_st_cd_36, '') AS prvdr_st_cd_36, NULLIF(prcdr_issuer_nm_36, '') AS prcdr_issuer_nm_36, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_36 IS NOT NULL AND prvdr_id_36 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_37, '') AS prvdr_id_37, NULLIF(prvdr_id_typ_cd_37, '') AS prvdr_id_typ_cd_37, NULLIF(prvdr_st_cd_37, '') AS prvdr_st_cd_37, NULLIF(prcdr_issuer_nm_37, '') AS prcdr_issuer_nm_37, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_37 IS NOT NULL AND prvdr_id_37 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_38, '') AS prvdr_id_38, NULLIF(prvdr_id_typ_cd_38, '') AS prvdr_id_typ_cd_38, NULLIF(prvdr_st_cd_38, '') AS prvdr_st_cd_38, NULLIF(prcdr_issuer_nm_38, '') AS prcdr_issuer_nm_38, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_38 IS NOT NULL AND prvdr_id_38 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_39, '') AS prvdr_id_39, NULLIF(prvdr_id_typ_cd_39, '') AS prvdr_id_typ_cd_39, NULLIF(prvdr_st_cd_39, '') AS prvdr_st_cd_39, NULLIF(prcdr_issuer_nm_39, '') AS prcdr_issuer_nm_39, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_39 IS NOT NULL AND prvdr_id_39 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_40, '') AS prvdr_id_40, NULLIF(prvdr_id_typ_cd_40, '') AS prvdr_id_typ_cd_40, NULLIF(prvdr_st_cd_40, '') AS prvdr_st_cd_40, NULLIF(prcdr_issuer_nm_40, '') AS prcdr_issuer_nm_40, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_40 IS NOT NULL AND prvdr_id_40 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_41, '') AS prvdr_id_41, NULLIF(prvdr_id_typ_cd_41, '') AS prvdr_id_typ_cd_41, NULLIF(prvdr_st_cd_41, '') AS prvdr_st_cd_41, NULLIF(prcdr_issuer_nm_41, '') AS prcdr_issuer_nm_41, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_41 IS NOT NULL AND prvdr_id_41 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_42, '') AS prvdr_id_42, NULLIF(prvdr_id_typ_cd_42, '') AS prvdr_id_typ_cd_42, NULLIF(prvdr_st_cd_42, '') AS prvdr_st_cd_42, NULLIF(prcdr_issuer_nm_42, '') AS prcdr_issuer_nm_42, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_42 IS NOT NULL AND prvdr_id_42 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_43, '') AS prvdr_id_43, NULLIF(prvdr_id_typ_cd_43, '') AS prvdr_id_typ_cd_43, NULLIF(prvdr_st_cd_43, '') AS prvdr_st_cd_43, NULLIF(prcdr_issuer_nm_43, '') AS prcdr_issuer_nm_43, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_43 IS NOT NULL AND prvdr_id_43 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_44, '') AS prvdr_id_44, NULLIF(prvdr_id_typ_cd_44, '') AS prvdr_id_typ_cd_44, NULLIF(prvdr_st_cd_44, '') AS prvdr_st_cd_44, NULLIF(prcdr_issuer_nm_44, '') AS prcdr_issuer_nm_44, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_44 IS NOT NULL AND prvdr_id_44 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_45, '') AS prvdr_id_45, NULLIF(prvdr_id_typ_cd_45, '') AS prvdr_id_typ_cd_45, NULLIF(prvdr_st_cd_45, '') AS prvdr_st_cd_45, NULLIF(prcdr_issuer_nm_45, '') AS prcdr_issuer_nm_45, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_45 IS NOT NULL AND prvdr_id_45 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_46, '') AS prvdr_id_46, NULLIF(prvdr_id_typ_cd_46, '') AS prvdr_id_typ_cd_46, NULLIF(prvdr_st_cd_46, '') AS prvdr_st_cd_46, NULLIF(prcdr_issuer_nm_46, '') AS prcdr_issuer_nm_46, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_46 IS NOT NULL AND prvdr_id_46 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_47, '') AS prvdr_id_47, NULLIF(prvdr_id_typ_cd_47, '') AS prvdr_id_typ_cd_47, NULLIF(prvdr_st_cd_47, '') AS prvdr_st_cd_47, NULLIF(prcdr_issuer_nm_47, '') AS prcdr_issuer_nm_47, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_47 IS NOT NULL AND prvdr_id_47 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_48, '') AS prvdr_id_48, NULLIF(prvdr_id_typ_cd_48, '') AS prvdr_id_typ_cd_48, NULLIF(prvdr_st_cd_48, '') AS prvdr_st_cd_48, NULLIF(prcdr_issuer_nm_48, '') AS prcdr_issuer_nm_48, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_48 IS NOT NULL AND prvdr_id_48 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_49, '') AS prvdr_id_49, NULLIF(prvdr_id_typ_cd_49, '') AS prvdr_id_typ_cd_49, NULLIF(prvdr_st_cd_49, '') AS prvdr_st_cd_49, NULLIF(prcdr_issuer_nm_49, '') AS prcdr_issuer_nm_49, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_49 IS NOT NULL AND prvdr_id_49 != ''
		UNION ALL
		SELECT NULLIF(npi_nbr, '') AS npi_nbr, NULLIF(prvdr_id_50, '') AS prvdr_id_50, NULLIF(prvdr_id_typ_cd_50, '') AS prvdr_id_typ_cd_50, NULLIF(prvdr_st_cd_50, '') AS prvdr_st_cd_50, NULLIF(prcdr_issuer_nm_50, '') AS prcdr_issuer_nm_50, NOW(), 'pg_admin' FROM dbo.temp_npi_othr_prvdr_info WHERE prvdr_id_50 IS NOT NULL AND prvdr_id_50 != '';

		var_count_main := 0;

		SELECT COUNT(1)
		INTO var_count_main 
		FROM dbo.npi_othr_prvdr_info;
		
		-- insert post-count to masterrunlog
		
		RAISE Notice '%', cast(var_count_main as varchar(20));
	
	END IF;
	  
END;
$BODY$;
ALTER PROCEDURE dbo.temp_npi_othr_prvdr_info_to_main()
    OWNER TO pgadmin;
