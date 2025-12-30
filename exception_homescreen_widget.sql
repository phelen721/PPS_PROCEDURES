-- PROCEDURE: dbo.exception_homescreen_widget(text)

-- DROP PROCEDURE IF EXISTS dbo.exception_homescreen_widget(text);

CREATE OR REPLACE PROCEDURE dbo.exception_homescreen_widget(
	IN par_singlereportid text)
LANGUAGE 'plpgsql'
AS $BODY$

DECLARE
	var_ReportID VARCHAR(50) DEFAULT NULL;
	var_LowestRuleToRun char varying:= dbo.getlowestruletorun(CAST(inet_server_addr() AS VARCHAR));
	
BEGIN		 
Drop table if exists tempexceptionhomescreenload;	
		CREATE TEMP TABLE tempexceptionhomescreenload AS
		Select ex.rpt_rcrd_id,ex.source,ex.err_desc,ex.cust_id,ex.rpt_type,
		ex.year,ex.rpt_id,ri.spnd_pd_dt,ex.status,rc.rpt_cntry_cd as country,NULL as insrtflg
		from dbo.exception_reporting ex
		inner join dbo.rpt_info ri on ex.rpt_rcrd_id=ri.rpt_rcrd_id
		inner join dbo.rpt_cntrl rc on ex.rpt_type=rc.rpt_type
		left join dbo.rpt_errors er on ex.rpt_rcrd_id=er.rpt_rcrd_id and ex.err_desc=er.err_desc
		where ex.rpt_id=par_singlereportid ;
CREATE INDEX idx_tempexceptionhomescreenload_rpt_rcrd_id ON tempexceptionhomescreenload (rpt_rcrd_id);
CREATE INDEX idx_tempexceptionhomescreenload_rpt_id ON tempexceptionhomescreenload (rpt_id);

Update tempexceptionhomescreenload set insrtflg='y' 
where rpt_rcrd_id not in (select rpt_rcrd_id from dbo.exception_homescreen_widget) and rpt_id=par_singlereportid;

UPDATE tempexceptionhomescreenload tec
SET insrtflg = 'y'
FROM dbo.exception_homescreen_widget  ex
WHERE tec.rpt_rcrd_id = ex.rpt_rcrd_id and ex.rpt_id=par_singlereportid
  AND tec.err_desc != ex.err_desc;
  
insert into dbo.exception_homescreen_widget 
		select rpt_rcrd_id,source,cust_id,err_desc,rpt_type,year,rpt_id,spnd_pd_dt,status,country from tempexceptionhomescreenload where insrtflg='y';

Update dbo.exception_homescreen_widget SET status='completed'
		where rpt_rcrd_id not in (Select rpt_rcrd_id from tempexceptionhomescreenload) and rpt_id=var_ReportID;
		
UPDATE dbo.exception_homescreen_widget tec
SET status = 'completed'
FROM tempexceptionhomescreenload  ex
WHERE tec.rpt_rcrd_id = ex.rpt_rcrd_id and ex.rpt_id=var_ReportID
   AND tec.err_desc not in (select err_desc from tempexceptionhomescreenload t2 where t2.rpt_rcrd_id=ex.rpt_rcrd_id );

		

DELETE FROM dbo.exception_homescreen_widget
WHERE exception_datetime < CURRENT_DATE - INTERVAL '18 months';

END;

$BODY$;
ALTER PROCEDURE dbo.exception_homescreen_widget(text)
    OWNER TO pgadmin;
