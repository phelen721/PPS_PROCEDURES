-- PROCEDURE: dbo.sdm_data_read(text, text, text, integer, integer)

-- DROP PROCEDURE IF EXISTS dbo.sdm_data_read(text, text, text, integer, integer);

CREATE OR REPLACE PROCEDURE dbo.sdm_data_read(
	IN sdm_tablename text,
	IN var_whereclause text DEFAULT NULL::text,
	IN var_order text DEFAULT NULL::text,
	IN var_page integer DEFAULT NULL::integer,
	IN var_recordsperpage integer DEFAULT NULL::integer)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE

    var_columns VARCHAR(4000);
	var_pageStart INTEGER;
    var_pageEnd INTEGER;
    var_pageData VARCHAR(1000);
    var_query TEXT;
	
	tmp_name varchar(256); --temp table to store data to return to UI based on parameters and filters
	
	var_columns_Identity VARCHAR(4000);
	var_columns_Date VARCHAR(4000);
	
BEGIN

	tmp_name:= 'read_sdmoutput';
	
	EXECUTE 'drop table if exists ' || tmp_name;

    var_columns := NULL;

    IF (var_page IS NOT NULL) THEN
        var_page := var_page;
    ELSE
        var_page := 1;
    END IF;
	
	IF (var_recordsperpage IS NOT NULL) THEN
        var_recordsperpage := var_recordsperpage;
    ELSE
        var_recordsperpage := 10;
    END IF;
	
	--for pagination, currently will show max 100 records at a time on UI
    var_pageEnd := (var_recordsperpage * var_page)::INT;
    var_pageStart := (var_pageEnd - (var_recordsperpage-1))::INT;
    var_pageData := 'between ' || CAST (var_pageStart AS VARCHAR(100)) || ' and ' || CAST (var_pageEnd AS VARCHAR(100));
	
	--getting all columns comman separated
	SELECT string_agg(column_name, ', ') as columns
	INTO var_columns
	FROM (
	SELECT
        distinct ordinal_position, c.column_name
        FROM information_schema.columns AS c
        INNER JOIN information_schema.tables AS t
            ON c.table_name = t.table_name
        WHERE t.table_name = sdm_tablename::VARCHAR
		and t.table_schema = 'dbo'
		and c.table_schema = 'dbo'
        ORDER BY ordinal_position ASC NULLS FIRST) tt;
		
	SELECT string_agg(column_name, ', ') as columns
			INTO var_columns_Date
		FROM (
		SELECT
        distinct ordinal_position, c.column_name
        FROM information_schema.columns AS c
        INNER JOIN information_schema.tables AS t
            ON c.table_name = t.table_name
        WHERE t.table_name = sdm_tablename::VARCHAR
		and t.table_schema = 'dbo'
		and c.table_schema = 'dbo'
		and (c.column_name like '%last%' OR c.column_name like '%lst%')
			and c.column_name like '%updt_dt%'
        ORDER BY c.column_name DESC
		LIMIT 1) tt;
	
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
		
	IF (var_order IS NOT NULL AND LOWER(var_order) != LOWER('')) THEN
        var_order := var_order || ', ' || var_columns_Identity || ' DESC';
    ELSE
        var_order := var_columns_Date || ' DESC, ' || var_columns_Identity || ' DESC';
    END IF;

    IF (var_whereClause IS NULL OR LOWER(var_whereClause) = LOWER(''))
	THEN
        var_query := 'select ' || var_columns || ', ''' || var_columns_Identity || ''' AS Primary_Col_Name from (
			select ' || var_columns || ',
			ROW_NUMBER() OVER (
			ORDER BY ' || var_order || ') row_num
			from  dbo.' || sdm_tablename || ') tt
			where row_num ' || var_pageData || ' order by ' || var_order;
    END IF;

    IF (var_whereClause IS NOT NULL AND LOWER(var_whereClause) != LOWER('')) THEN
        var_query := 'select ' || var_columns || ', ''' || var_columns_Identity || ''' AS Primary_Col_Name from (
			select ' || var_columns || ',
			ROW_NUMBER() OVER (
			ORDER BY ' || var_order || ') row_num
			from  dbo.' || sdm_tablename || ' where ' || var_whereClause || ') tt
			where row_num ' || var_pageData || ' order by ' || var_order;
    END IF;
    
	EXECUTE  'create temp table ' || tmp_name || ' as ' || var_query;
	
	EXECUTE 'select * from ' || tmp_name;
    
END;
$BODY$;
ALTER PROCEDURE dbo.sdm_data_read(text, text, text, integer, integer)
    OWNER TO pgadmin;
