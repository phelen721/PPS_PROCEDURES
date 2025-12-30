-- PROCEDURE: dbo.sdm_data_update(text, text)

-- DROP PROCEDURE IF EXISTS dbo.sdm_data_update(text, text);

CREATE OR REPLACE PROCEDURE dbo.sdm_data_update(
	IN sdm_tablename text,
	IN sdm_payload text)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
	updateQuery TEXT;
	updateQuery_NULL TEXT;
	text1 TEXT;
	text2 TEXT;
	column_name1 TEXT;
	var_columns_Identity VARCHAR(4000);
	var_columns_nonIdentity VARCHAR(4000);
	var_col_data_type VARCHAR(4000);
	var_col_is_nullable VARCHAR(4000);
	
	cur_columns_nonIdentity CURSOR FOR 
	SELECT column_name as columns, data_type AS col_data_type, is_nullable as col_is_nullable
	FROM (
	SELECT
        distinct ordinal_position, c.column_name, c.data_type, c.is_nullable
        FROM information_schema.columns AS c
        INNER JOIN information_schema.tables AS t
            ON c.table_name = t.table_name
        WHERE t.table_name = sdm_tablename::VARCHAR
		and t.table_schema = 'dbo'
		and c.table_schema = 'dbo'
		and is_identity != 'YES'
        ORDER BY ordinal_position ASC NULLS FIRST) tt;
		
BEGIN

	var_columns_Identity := NULL;
	var_columns_nonIdentity := NULL;
	
	/* sdm_tablename := 'sunshine_prod_info';
	sdm_payload := '[
	{
		"rcrd_key": "6",
 		"prod_id": "5432",
		"prod_nm": "test1",
		"prim_dev_iden": "test1"
	},
	{
		"rcrd_key": "8",
 		"prod_id": "1224",
		"prod_nm": "test2",
		"ndc": "",
		"ss_prd_ind": "2",
		"prod_ctgry": "oncology",
		"prod_typ_cd": "1",
		"effctv_start_dt": null
	}
	]'; */

EXECUTE 'drop table if exists sdm_update_temp_table';

text1:= 'CREATE TABLE sdm_update_temp_table AS
select * from dbo.' || sdm_tablename || ' where 0=1';

EXECUTE text1;

text2:=
'insert into sdm_update_temp_table
SELECT *
FROM json_populate_recordset(null::sdm_update_temp_table, ''' || sdm_payload || ''')';

EXECUTE text2;

/* FOR column_name1 IN 
        SELECT column_name
        FROM information_schema.columns
        WHERE table_name = 'sdm_update_temp_table'
        AND data_type = 'character varying'
    LOOP
        EXECUTE format('UPDATE sdm_update_temp_table SET %I = NULL WHERE %I = ''null''', column_name1, column_name1);
    	--RAISE Notice '%', 'UPDATE sdm_update_temp_table SET %I = NULL WHERE %I = ''NULL''';
	END LOOP; */
	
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
		
		
		OPEN cur_columns_nonIdentity;
  
		  -- Fetch the rows and return them
		  LOOP
			FETCH cur_columns_nonIdentity INTO var_columns_nonIdentity, var_col_data_type, var_col_is_nullable;
			EXIT WHEN NOT FOUND;
			
			IF (var_col_data_type = 'date' and var_col_is_nullable = 'YES')
			THEN
	
				updateQuery := 'update dbo.' || sdm_tablename || ' sdm
				set ' || var_columns_nonIdentity || ' = stt.' || var_columns_nonIdentity || '
				from sdm_update_temp_table stt
				where sdm.' || var_columns_Identity || ' = stt.' || var_columns_Identity || '
				and stt.' || var_columns_nonIdentity || ' is not null';
				
				updateQuery_NULL := 'update dbo.' || sdm_tablename || ' sdm
				set ' || var_columns_nonIdentity || ' = NULL' || '
				from sdm_update_temp_table stt
				where sdm.' || var_columns_Identity || ' = stt.' || var_columns_Identity || '
				and stt.' || var_columns_nonIdentity || ' = ''9998-12-31''';
				
				--RAISE Notice '%', updateQuery;
				--RAISE Notice '%', updateQuery_NULL;
				
				EXECUTE updateQuery;
				EXECUTE updateQuery_NULL;
				
			ELSIF (var_col_data_type like '%imestamp%' and var_col_is_nullable = 'YES')
			THEN
	
				updateQuery := 'update dbo.' || sdm_tablename || ' sdm
				set ' || var_columns_nonIdentity || ' = stt.' || var_columns_nonIdentity || '
				from sdm_update_temp_table stt
				where sdm.' || var_columns_Identity || ' = stt.' || var_columns_Identity || '
				and stt.' || var_columns_nonIdentity || ' is not null';
				
				updateQuery_NULL := 'update dbo.' || sdm_tablename || ' sdm
				set ' || var_columns_nonIdentity || ' = NULL' || '
				from sdm_update_temp_table stt
				where sdm.' || var_columns_Identity || ' = stt.' || var_columns_Identity || '
				and stt.' || var_columns_nonIdentity || ' = ''9998-12-31 00:00:00.000''';
				
				--RAISE Notice '%', updateQuery;
				--RAISE Notice '%', updateQuery_NULL;
				
				EXECUTE updateQuery;
				EXECUTE updateQuery_NULL;
				
			ELSIF (var_col_data_type = 'integer' and var_col_is_nullable = 'YES')
			THEN
	
				updateQuery := 'update dbo.' || sdm_tablename || ' sdm
				set ' || var_columns_nonIdentity || ' = stt.' || var_columns_nonIdentity || '
				from sdm_update_temp_table stt
				where sdm.' || var_columns_Identity || ' = stt.' || var_columns_Identity || '
				and stt.' || var_columns_nonIdentity || ' is not null';
				
				updateQuery_NULL := 'update dbo.' || sdm_tablename || ' sdm
				set ' || var_columns_nonIdentity || ' = NULL' || '
				from sdm_update_temp_table stt
				where sdm.' || var_columns_Identity || ' = stt.' || var_columns_Identity || '
				and stt.' || var_columns_nonIdentity || ' = -1';
				
				EXECUTE updateQuery;
				EXECUTE updateQuery_NULL;
				
			ELSIF (var_col_data_type = 'numeric' and var_col_is_nullable = 'YES')
			THEN
	
				updateQuery := 'update dbo.' || sdm_tablename || ' sdm
				set ' || var_columns_nonIdentity || ' = stt.' || var_columns_nonIdentity || '
				from sdm_update_temp_table stt
				where sdm.' || var_columns_Identity || ' = stt.' || var_columns_Identity || '
				and stt.' || var_columns_nonIdentity || ' is not null';
				
				updateQuery_NULL := 'update dbo.' || sdm_tablename || ' sdm
				set ' || var_columns_nonIdentity || ' = NULL' || '
				from sdm_update_temp_table stt
				where sdm.' || var_columns_Identity || ' = stt.' || var_columns_Identity || '
				and stt.' || var_columns_nonIdentity || ' = -1.00';
				
				EXECUTE updateQuery;
				EXECUTE updateQuery_NULL;
				
			ELSE
			
				updateQuery := 'update dbo.' || sdm_tablename || ' sdm
				set ' || var_columns_nonIdentity || ' = stt.' || var_columns_nonIdentity || '
				from sdm_update_temp_table stt
				where sdm.' || var_columns_Identity || ' = stt.' || var_columns_Identity || '
				and stt.' || var_columns_nonIdentity || ' is not null';
				
				EXECUTE updateQuery;
				
			END IF;
	
  		  END LOOP;
  
  		-- Close the cursor
  		CLOSE cur_columns_nonIdentity;
  	
		EXECUTE 'drop table if exists sdm_update_temp_table';
	
END;
$BODY$;
ALTER PROCEDURE dbo.sdm_data_update(text, text)
    OWNER TO pgadmin;
