-- PROCEDURE: dbo.add_update_persona(character varying, json)

-- DROP PROCEDURE IF EXISTS dbo.add_update_persona(character varying, json);

CREATE OR REPLACE PROCEDURE dbo.add_update_persona(
	IN par_username character varying,
	IN par_json_details json)
LANGUAGE 'plpgsql'
AS $BODY$
/* ======================================================================================================================= */
	/* Process Name:  dbo.add_update_persona  */
	/* */
	/* Author:  Rheena Blas */
	/* */
	/* Purpose: Add/update persona management table */
	/* */
	/* Change Log */
	/* */
	/* Change Date	Person making change	CR Number		Description of Change */
	/* ---------------------------------------------------------------------------------------------------------- */
	/* 23-May-2023	Rheena Blas								Initial Development */
	/* 25-May-2023	Rheena Blas								Add an error checking*/
/* ======================================================================================================================= */

DECLARE 
	current_tmstmp TEXT;
	key_val TEXT; --for insert
	update_query TEXT; --for update
	set_val TEXT; --for update and insert
	
BEGIN		
	--if username doesn't exist, insert in the database
	IF NOT EXISTS (SELECT * FROM dbo.persona_management WHERE username = par_Username) THEN	
		IF (SELECT COUNT(*) FROM json_each(par_Json_Details)) < 7 THEN
			RAISE EXCEPTION 'Insufficient column numbers';
			Return;
		ELSE
			--inserting single quotes on variables
			SELECT string_agg('''' || CURRENT_TIMESTAMP || '''', '') INTO current_tmstmp;
			SELECT string_agg('''' || par_Username || '''', '') INTO par_Username;
		
			--gets the value from json in order
			SELECT string_agg('''' || value || '''', ', ') INTO set_val
			FROM json_each_text(par_Json_Details) AS obj(key, value);
					
			--gets the keys from json in order
			SELECT array_to_string(array_agg(key), ',') INTO key_val
			FROM json_object_keys(par_Json_Details) AS key;
		
			--executes the insert function assuming that created_datetime and updated_datetime is not included in the json
			EXECUTE format('INSERT into dbo.persona_management (%s, username, created_datetime, updated_datetime) 
					   VALUES (%s, %s, %s, %s)', key_val, set_val, par_Username, current_tmstmp, current_tmstmp);
		
		END IF;
	--if username exists, update database
	ELSE 
		--create the key = 'value' pair for updating values
		SELECT string_agg(key || ' =  ' || '''' || value || '''', ', ') INTO set_val
		FROM json_each_text(par_Json_Details) AS obj(key, value);		
		
		SELECT string_agg('''' || par_username || '''', '') INTO par_Username;
		update_query := format('UPDATE dbo.persona_management SET %s, updated_datetime = CURRENT_TIMESTAMP WHERE username = %s', set_val, par_Username);
		
		EXECUTE update_query;
		
	END IF;
END;
$BODY$;
ALTER PROCEDURE dbo.add_update_persona(character varying, json)
    OWNER TO pgadmin;
