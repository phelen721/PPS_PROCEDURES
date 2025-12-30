-- PROCEDURE: dbo.rpt_cntry_map()

-- DROP PROCEDURE IF EXISTS dbo.rpt_cntry_map();

CREATE OR REPLACE PROCEDURE dbo.rpt_cntry_map(
	)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    deleteQuery TEXT;
    text1 TEXT;
    text2 TEXT;
    var_columns_Identity VARCHAR(4000);
    country_record RECORD;
BEGIN
    -- Loop through each record in dbo.cntry_map_reporting
    FOR country_record IN SELECT * FROM dbo.cntry_map_reporting
    LOOP
        -- Do something with each record, for example, print its values
        RAISE NOTICE 'report: %, sub_report: %, sub_report: %, rpt_deadline_ddmm: %', country_record.report, country_record.sub_report, country_record.sub_report, country_record.rpt_deadline_ddmm;
    END LOOP;
END;
$BODY$;
ALTER PROCEDURE dbo.rpt_cntry_map()
    OWNER TO pgadmin;
