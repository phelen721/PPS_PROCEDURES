-- PROCEDURE: dbo.sdm_data_delete(text, text)

-- DROP PROCEDURE IF EXISTS dbo.sdm_data_delete(text, text);

CREATE OR REPLACE PROCEDURE dbo.sdm_data_delete(
	IN sdm_tablename text,
	IN sdm_payload text)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
	deleteQuery TEXT;
	text1 TEXT;
	text2 TEXT;
	var_columns_Identity VARCHAR(4000);
BEGIN
	
	/* sdm_tablename := 'sunshine_prod_info';
	sdm_payload := '[
	{
		"rcrd_key": "10"
	},
	{
		"rcrd_key": "11"
	}
	]'; */
	
	SELECT string_agg(column_name, ', ') as columns
			INTO var_columns_Identity
		FROM (
		SELECT
        distinct ordinal_position, c.column_name
        FROM information_schema.columns AS c
        INNER JOIN information_schema.tables AS t
            ON c.table_name = t.table_name
        WHERE t.table_name = sdm_tablename::VARCHAR
		and t.table_schema = 'dbo'
		and c.table_schema = 'dbo'
		and is_identity = 'YES'
        ORDER BY ordinal_position ASC NULLS FIRST) tt;

	EXECUTE 'drop table if exists sdm_delete_temp_table';
	
	text1:= 'CREATE TABLE sdm_delete_temp_table (' || var_columns_Identity || ' int)';

	EXECUTE text1;

	text2:=
		'insert into sdm_delete_temp_table
		SELECT *
		FROM json_populate_recordset(null::sdm_delete_temp_table, ''' || sdm_payload || ''')';

	EXECUTE text2;

		deleteQuery:= 'delete from dbo.' || sdm_tablename || '
				where ' || var_columns_Identity || ' in (select ' || var_columns_Identity || ' from sdm_delete_temp_table)';

		EXECUTE deleteQuery;
  	
		EXECUTE 'drop table if exists sdm_delete_temp_table';
	
END;
$BODY$;
ALTER PROCEDURE dbo.sdm_data_delete(text, text)
    OWNER TO pgadmin;
