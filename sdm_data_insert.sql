-- PROCEDURE: dbo.sdm_data_insert(text, text)

-- DROP PROCEDURE IF EXISTS dbo.sdm_data_insert(text, text);

CREATE OR REPLACE PROCEDURE dbo.sdm_data_insert(
	IN sdm_tablename text,
	IN sdm_payload text)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
	text1 TEXT;
	text2 TEXT;
	column_name1 TEXT;
	var_columns_withoutIdentity VARCHAR(4000);
BEGIN

	var_columns_withoutIdentity := NULL;
	
	/* sdm_tablename := 'sunshine_prod_info';
	sdm_payload := '[
	{
 		"prod_id": "5432",
		"prod_nm": "test1",
		"ndc": "null",
		"ss_prd_ind": "2",
		"prod_ctgry": "oncology",
		"prod_typ_cd": "1",
		"effctv_start_dt": "2019-06-01",
		"effctv_end_dt": "9999-12-31",
		"last_updt_dt": "2023-04-21 11:59:02.903",
		"last_updt_usr": "l238266",
		"rationale": "test1",
		"prim_dev_iden": "test1"
	},
	{
 		"prod_id": "1224",
		"prod_nm": "test2",
		"ndc": "null",
		"ss_prd_ind": "2",
		"prod_ctgry": "oncology",
		"prod_typ_cd": "1",
		"effctv_start_dt": "2019-06-01",
		"effctv_end_dt": "9999-12-31",
		"last_updt_dt": "2023-04-21 11:59:02.903",
		"last_updt_usr": "l238266",
		"rationale": "test2",
		"prim_dev_iden": "test2"
	}
	]'; */

EXECUTE 'drop table if exists sdm_insert_temp_table';

text1:= 'CREATE TABLE sdm_insert_temp_table AS
select * from dbo.' || sdm_tablename || ' where 0=1';

EXECUTE text1;

text2:=
'insert into sdm_insert_temp_table
SELECT *
FROM json_populate_recordset(null::sdm_insert_temp_table, ''' || sdm_payload || ''')';

EXECUTE text2;

/* eliminate hadcoaded null values to null data
FOR column_name1 IN 
        SELECT column_name
        FROM information_schema.columns
        WHERE table_name = 'sdm_insert_temp_table'
        AND data_type = 'character varying'
    LOOP
        EXECUTE format('UPDATE sdm_insert_temp_table SET %I = NULL WHERE %I = ''null''', column_name1, column_name1);
    	--RAISE Notice '%', 'UPDATE sdm_insert_temp_table SET %I = NULL WHERE %I = ''NULL''';
	END LOOP; */
	
SELECT string_agg(column_name, ', ') as columns
	INTO var_columns_withoutIdentity
	FROM (
	SELECT
        distinct ordinal_position, c.column_name
        FROM information_schema.columns AS c
        INNER JOIN information_schema.tables AS t
            ON c.table_name = t.table_name
        WHERE t.table_name = sdm_tablename::VARCHAR
		and t.table_schema = 'dbo'
		and c.table_schema = 'dbo'
		and is_identity != 'YES'
        ORDER BY ordinal_position ASC NULLS FIRST) tt;
		
		EXECUTE 'insert into dbo.' || sdm_tablename || ' (
			' || var_columns_withoutIdentity || '
		)
		select ' || var_columns_withoutIdentity || '
		from sdm_insert_temp_table';
		
		EXECUTE 'drop table if exists sdm_insert_temp_table';
	
END;
$BODY$;
ALTER PROCEDURE dbo.sdm_data_insert(text, text)
    OWNER TO pgadmin;
