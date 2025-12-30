-- PROCEDURE: dbo.exception_reporting_update(text)

-- DROP PROCEDURE IF EXISTS dbo.exception_reporting_update(text);

CREATE OR REPLACE PROCEDURE dbo.exception_reporting_update(
	IN par_exception_payload text)
LANGUAGE 'plpgsql'
AS $BODY$
Declare script text;
BEGIN
drop table if exists dbo.temp_exception_payload;
create table dbo.temp_exception_payload
(
rpt_rcrd_id char VARYING(256),
err_desc text,
status char varying(50),
 comments text,
 assigned_to text
);

Script:=
'insert into dbo.temp_exception_payload
SELECT *
FROM json_populate_recordset(null::dbo.temp_exception_payload, ''' || par_exception_payload || ''')';

Execute Script;

Update dbo.exception_reporting  er 
set status=ex.status,comments=ex.comments,assigned_to=ex.assigned_to,lst_updt_datetime=CURRENT_TIMESTAMP
FROM dbo.temp_exception_payload ex where er.rpt_rcrd_id=ex.rpt_rcrd_id and er.err_desc=ex.err_desc  ;

END;
$BODY$;
ALTER PROCEDURE dbo.exception_reporting_update(text)
    OWNER TO pgadmin;
