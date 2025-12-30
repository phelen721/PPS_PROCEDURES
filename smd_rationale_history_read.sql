-- PROCEDURE: dbo.smd_rationale_history_read(text, integer)

-- DROP PROCEDURE IF EXISTS dbo.smd_rationale_history_read(text, integer);

CREATE OR REPLACE PROCEDURE dbo.smd_rationale_history_read(
	IN sdm_tablename text,
	IN table_key_value integer)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE

    var_query TEXT;
	tmp_name varchar(256);
	var_columns_Identity VARCHAR(4000);
	var_columns_Date VARCHAR(4000);
	
BEGIN

	tmp_name:= 'read_smd_rationale_history';
	
	EXECUTE 'drop table if exists ' || tmp_name;

        var_query := 'SELECT old_rationale_value, old_updated_at, old_updated_by
				FROM dbo.smd_rationale_history
				WHERE sdm_table_name = ''' || sdm_tablename::VARCHAR ||
				''' AND original_id = ' || table_key_value || '
				ORDER BY old_updated_at DESC';

    
	EXECUTE  'create temp table ' || tmp_name || ' as ' || var_query;
	
	EXECUTE 'select * from ' || tmp_name || ' ORDER BY old_updated_at DESC';
    
END;
$BODY$;
ALTER PROCEDURE dbo.smd_rationale_history_read(text, integer)
    OWNER TO pgadmin;
