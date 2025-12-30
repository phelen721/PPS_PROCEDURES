-- PROCEDURE: dbo.exception_reporting_dataload(character varying)

-- DROP PROCEDURE IF EXISTS dbo.exception_reporting_dataload(character varying);

CREATE OR REPLACE PROCEDURE dbo.exception_reporting_dataload(
	IN var_rpt_id character varying)
LANGUAGE 'plpgsql'
AS $BODY$
BEGIN
Drop table if exists tempExceptionReportLoad;
CREATE TEMP TABLE tempExceptionReportLoad AS
Select re.rpt_rcrd_id,SPLIT_PART(ri.spnd_id, '-', 1) as source,re.err_desc,ri.cust_id,rc.rpt_type,
CAST(EXTRACT(YEAR FROM rc.rpt_strt_dt) AS char varying(4))  as year,ri.rpt_id,NULL as insrtflg
from dbo.rpt_errors re
inner join dbo.rpt_info ri on re.rpt_rcrd_id=ri.rpt_rcrd_id
inner join dbo.rpt_cntrl rc on ri.rpt_id = rc.rpt_id
where ri.rpt_id=var_rpt_id ;
CREATE INDEX idx_tempExceptionReportLoad_rpt_rcrd_id ON tempExceptionReportLoad (rpt_rcrd_id);
CREATE INDEX idx_tempExceptionReportLoad_rpt_id ON tempExceptionReportLoad (rpt_id);

Update tempExceptionReportLoad set insrtflg='y' 
where rpt_rcrd_id not in (select rpt_rcrd_id from dbo.exception_reporting) and rpt_id=var_rpt_id ;

UPDATE tempExceptionReportLoad tec
SET insrtflg = 'y'
FROM dbo.exception_reporting ex
WHERE tec.rpt_rcrd_id = ex.rpt_rcrd_id and tec.rpt_id=var_rpt_id 
  AND tec.err_desc != ex.err_desc;
insert into dbo.exception_reporting 
select rpt_rcrd_id,source,cust_id,err_desc,rpt_type,year,rpt_id,NULL,NULL,NULL,CURRENT_TIMESTAMP from tempExceptionReportLoad where insrtflg='y';

Delete from dbo.exception_reporting where rpt_id=var_rpt_id and  rpt_rcrd_id not in (select rpt_rcrd_id from tempExceptionReportLoad where rpt_id=var_rpt_id);

DELETE from dbo.exception_reporting ex
using tempExceptionReportLoad tec
WHERE tec.rpt_rcrd_id = ex.rpt_rcrd_id and tec.rpt_id=var_rpt_id 
  AND tec.err_desc not in (select err_desc from tempExceptionReportLoad t2 where t2.rpt_rcrd_id=ex.rpt_rcrd_id );

END;

$BODY$;
ALTER PROCEDURE dbo.exception_reporting_dataload(character varying)
    OWNER TO pgadmin;
