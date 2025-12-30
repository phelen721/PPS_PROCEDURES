-- PROCEDURE: dbo.dashboard_data_load(text[], date, date)

-- DROP PROCEDURE IF EXISTS dbo.dashboard_data_load(text[], date, date);

CREATE OR REPLACE PROCEDURE dbo.dashboard_data_load(
	IN var_spnd_src_sys_cd text[],
	IN var_startdate date,
	IN var_enddate date)
LANGUAGE 'plpgsql'
AS $BODY$
BEGIN

	var_spnd_src_sys_cd := ARRAY(
        SELECT CASE 
                   WHEN (elem = 'Mercury' OR elem = 'MERCURY') THEN 'MERCURYMS'
                   ELSE elem
               END
        FROM unnest(var_spnd_src_sys_cd) AS elem
    );

	DROP TABLE IF EXISTS DateRange;
	
	CREATE TEMP TABLE DateRange AS
	SELECT (var_startDate::DATE + generate_series) AS DATE
	FROM generate_series(0, 366)
	WHERE var_startDate::DATE + generate_series <= var_endDate::DATE;
	
	DROP TABLE IF EXISTS SourceSystems;
	
	CREATE TEMP TABLE SourceSystems AS
	SELECT DISTINCT SPND_SRC_SYS_CD
	FROM dbo.spnd_info
	WHERE LOWER(SPND_SRC_SYS_CD) IN (SELECT LOWER(unnest(var_SPND_SRC_SYS_CD)));

	DROP TABLE IF EXISTS DatesSourceSystems;
	
	CREATE TEMP TABLE DatesSourceSystems AS
	SELECT Dates.DATE
		,SourceSystems.SPND_SRC_SYS_CD
	FROM DateRange Dates
	CROSS JOIN SourceSystems SourceSystems;
	
	DROP TABLE IF EXISTS dashboard_data_load;
	
	CREATE TEMP TABLE dashboard_data_load AS
	SELECT CASE WHEN T1.SPND_SRC_SYS_CD = 'MERCURYMS' THEN 'MERCURY' ELSE T1.SPND_SRC_SYS_CD END
		,T1.DATE
		,TO_CHAR(T1.DATE, 'Day') AS DayOfWeek
		,T1.DailyRowCount
		,T2.LastMonthDate
		,T2.LastMonthDailyRowCount
	FROM (
		SELECT ds.DATE
			,ds.SPND_SRC_SYS_CD
			,COALESCE(COUNT(spnd.SPND_SRC_SYS_CD), 0) AS DailyRowCount
		FROM DatesSourceSystems ds
		LEFT OUTER JOIN dbo.spnd_info spnd ON DATE (spnd.ODS_LD_TMSTMP) = ds.DATE
			AND spnd.SPND_SRC_SYS_CD = ds.SPND_SRC_SYS_CD
		GROUP BY ds.DATE
			,ds.SPND_SRC_SYS_CD
		) AS T1
	LEFT JOIN (
		SELECT DATE (ds.DATE - INTERVAL '31 days') AS LastMonthDate
			,ds.SPND_SRC_SYS_CD
			,COALESCE(COUNT(spnd.SPND_SRC_SYS_CD), 0) AS LastMonthDailyRowCount
		FROM DatesSourceSystems ds
		LEFT OUTER JOIN dbo.spnd_info spnd ON DATE (spnd.ODS_LD_TMSTMP) = DATE (ds.DATE - INTERVAL '31 days')
			AND spnd.SPND_SRC_SYS_CD = ds.SPND_SRC_SYS_CD
		GROUP BY DATE (ds.DATE - INTERVAL '31 days')
			,ds.SPND_SRC_SYS_CD
		) AS T2 ON T1.SPND_SRC_SYS_CD = T2.SPND_SRC_SYS_CD
		AND T1.DATE = DATE (T2.LastMonthDate + INTERVAL '1 month')
	ORDER BY T1.SPND_SRC_SYS_CD
		,T1.DATE;

	WITH numbered_rows AS (
	    SELECT *,
	           ROW_NUMBER() OVER (PARTITION BY spnd_src_sys_cd, date ORDER BY date) AS rn
	    FROM dashboard_data_load
	)
	UPDATE dashboard_data_load
	SET date = NULL,
	    dayofweek = NULL,
	    dailyrowcount = NULL
	FROM numbered_rows
	WHERE dashboard_data_load.spnd_src_sys_cd = numbered_rows.spnd_src_sys_cd
	  AND dashboard_data_load.date = numbered_rows.date
	  AND numbered_rows.rn > 1;
	
END;
$BODY$;
ALTER PROCEDURE dbo.dashboard_data_load(text[], date, date)
    OWNER TO pgadmin;
