-- PROCEDURE: dbo.capture_chg_history(character varying, character varying, character varying)

-- DROP PROCEDURE IF EXISTS dbo.capture_chg_history(character varying, character varying, character varying);

CREATE OR REPLACE PROCEDURE dbo.capture_chg_history(
	IN tablename character varying DEFAULT NULL::character varying,
	IN tablekeycolname character varying DEFAULT NULL::character varying,
	IN parentprocess character varying DEFAULT NULL::character varying)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
   v_ColumnName                            VARCHAR (128);
   BeforeImageTableName                    VARCHAR (128);
   NewRcrdsSQLString                       VARCHAR;
   DeletedRcrdsSQLString                   VARCHAR;
   UpdatedRcrdsSQLString                   VARCHAR;
   CreateBeforeImageSQLString              VARCHAR;
   DropBeforeImageSQLString                VARCHAR;
   UpdtRcrdsSQLString                      VARCHAR;
   CreateIndexSQLString                    VARCHAR;
   v_LST_UPDT_DT                           VARCHAR (128);
   v_LAST_UPDT_USR                         VARCHAR (50);
   IndexName                               VARCHAR (128);
   NewRcrdsCount                           INT;
   DeletedRcrdsCount                       INT;
   UpdatedRcrdsCount                       INT;
   Updated_Records_Table_Rcrd_Count        INT;
   AttrList TEXT;
   SCRIPT1 TEXT;
BEGIN

   BeforeImageTableName := TableName || '_before_image';
   
   INSERT INTO dbo.MASTERRUNLOG (PARENTDESC, SHORTDESC, TABLENAME, UPDATETIME, DATABASE, ADDLINFO, PROCESSNAME, NBRROWS, METHOD)
   VALUES (parentprocess, 'Update Change History', 'PPS_CHG_HISTORY', NOW(), current_database(), 'Process Started', 'dbo.CAPTURE_CHG_HISTORY', NULL, NULL);
   
   EXECUTE 'SELECT CASE
               WHEN EXISTS (
                       SELECT 1
                       FROM information_schema.tables t
                                INNER JOIN information_schema.columns c
                                        ON t.table_name = c.table_name
                       WHERE t.table_name = ''' || TableName || '''
                             AND c.column_name = ''lst_updt_dt''
                   ) THEN
                   ''CUR.lst_updt_dt''
               WHEN EXISTS (
                       SELECT 1
                       FROM information_schema.tables t
                                INNER JOIN information_schema.columns c
                                        ON t.table_name = c.table_name
                       WHERE t.table_name = ''' || TableName || '''
                             AND c.column_name = ''last_updt_dt''
                   ) THEN
                   ''CUR.last_updt_dt''
			   WHEN EXISTS (
                       SELECT 1
                       FROM information_schema.tables t
                                INNER JOIN information_schema.columns c
                                        ON t.table_name = c.table_name
                       WHERE t.table_name = ''' || TableName || '''
                             AND c.column_name = ''rcrd_create_dt''
                   ) THEN
                   ''CUR.rcrd_create_dt''
               ELSE
                   ''CURRENT_TIMESTAMP'' -- equivalent to GETDATE() in SQL Server
           END'
    INTO v_LST_UPDT_DT;
	
	EXECUTE 'SELECT CASE
               WHEN EXISTS (
                       SELECT 1
                       FROM information_schema.tables t
                                INNER JOIN information_schema.columns c
                                        ON t.table_name = c.table_name
                       WHERE t.table_name = ''' || TableName || '''
                             AND c.column_name = ''lst_updt_usr''
                   ) THEN
                   ''CUR.lst_updt_usr''
               WHEN EXISTS (
                       SELECT 1
                       FROM information_schema.tables t
                                INNER JOIN information_schema.columns c
                                        ON t.table_name = c.table_name
                       WHERE t.table_name = ''' || TableName || '''
                             AND c.column_name = ''last_updt_usr''
                   ) THEN
                   ''CUR.last_updt_usr''
               ELSE
                   ''Not_Available''
           END'
    INTO v_LAST_UPDT_USR;
	
   --==========================================================================================================
   --   Step 1:  Verify and Create Before Image of the table if Not_Available already
   --==========================================================================================================
		 
   EXECUTE 'CREATE TABLE IF NOT EXISTS dbo.' || BeforeImageTableName || ' AS SELECT * FROM dbo.' || TableName;

   IndexName := LEFT ('IDX_BI_' || TableName || '_' || TableKeyColName, 128);

   CreateIndexSQLString :=
      'CREATE INDEX IF NOT EXISTS ' || IndexName ||
      ' ON dbo.' || BeforeImageTableName || ' (' || TableKeyColName || ')';

   EXECUTE CreateIndexSQLString;
   
   INSERT INTO dbo.MASTERRUNLOG (PARENTDESC, SHORTDESC, TABLENAME, UPDATETIME, DATABASE, ADDLINFO, PROCESSNAME, NBRROWS, METHOD)
   VALUES (parentprocess, 'Update Change History', 'PPS_CHG_HISTORY', NOW(), current_database(), 'Initial Before Image for ' || TableName || ' has been created', 'dbo.CAPTURE_CHG_HISTORY', NULL, NULL);
   
   --========================================================================================================
   --   Step 2:  Identify New Records
   --========================================================================================================
   
   IF (v_LAST_UPDT_USR = 'Not_Available')
   THEN
		 
   NewRcrdsSQLString :=
      'INSERT INTO dbo.PPS_CHG_HISTORY 
      (
      TBL_NM,
      TBL_KEY_COL_NM,
      TBL_KEY_COL_VAL,
      CHG_EVNT_TRGR_DESC,
      CHG_EVNT_DT,
      CHG_EVNT_USR,
	  RATIONALE
      )
      ( SELECT $1, $2, CUR.' || TableKeyColName || ', ''Insert'', ' || v_LST_UPDT_DT || ' , ''' || v_LAST_UPDT_USR || ''' , CUR.rationale
        FROM dbo.' || TableName || ' AS CUR WHERE NOT EXISTS 
        ( SELECT 1 FROM dbo.PPS_CHG_HISTORY AS HIST WHERE cast(CUR.' || TableKeyColName || ' as varchar(50)) = cast(HIST.TBL_KEY_COL_VAL as varchar(50)) AND HIST.TBL_NM = $1 ))';
		
   ELSE
   
   NewRcrdsSQLString :=
      'INSERT INTO dbo.PPS_CHG_HISTORY 
      (
      TBL_NM,
      TBL_KEY_COL_NM,
      TBL_KEY_COL_VAL,
      CHG_EVNT_TRGR_DESC,
      CHG_EVNT_DT,
      CHG_EVNT_USR,
	  RATIONALE
      )
      ( SELECT $1, $2, CUR.' || TableKeyColName || ', ''Insert'', ' || v_LST_UPDT_DT || ' , ' || v_LAST_UPDT_USR || ' , CUR.rationale
        FROM dbo.' || TableName || ' AS CUR WHERE NOT EXISTS 
        ( SELECT 1 FROM dbo.PPS_CHG_HISTORY AS HIST WHERE cast(CUR.' || TableKeyColName || ' as varchar(50)) = cast(HIST.TBL_KEY_COL_VAL as varchar(50)) AND HIST.TBL_NM = $1 ))';
		
   END IF;

   EXECUTE NewRcrdsSQLString USING TableName, TableKeyColName;
   
   INSERT INTO dbo.MASTERRUNLOG (PARENTDESC, SHORTDESC, TABLENAME, UPDATETIME, DATABASE, ADDLINFO, PROCESSNAME, NBRROWS, METHOD)
   VALUES (parentprocess, 'Update Change History', 'PPS_CHG_HISTORY', NOW(), current_database(), 'Capture New Records in ' || TableName, 'dbo.CAPTURE_CHG_HISTORY', NULL, NULL);

   --========================================================================================================
   --   Step 3:  Identify Deleted Records
   --========================================================================================================
		 
   DeletedRcrdsSQLString :=
      'INSERT INTO dbo.PPS_CHG_HISTORY 
        (
        TBL_NM,
        TBL_KEY_COL_NM,
        TBL_KEY_COL_VAL,
        CHG_EVNT_TRGR_DESC,
        CHG_EVNT_DT,
        CHG_EVNT_USR,
		RATIONALE
        )
        (
        SELECT DISTINCT $1, $2, HIST.TBL_KEY_COL_VAL, ''Delete'', NOW(), ''Not_Available'', HIST.rationale
        FROM dbo.PPS_CHG_HISTORY AS HIST 
        WHERE HIST.TBL_NM = $1 AND NOT EXISTS 
        ( SELECT 1 FROM dbo.' || TableName || ' AS CUR WHERE cast(CUR.' || TableKeyColName || ' as varchar(50)) = cast(HIST.TBL_KEY_COL_VAL as varchar(50)))
        AND NOT EXISTS 
        ( SELECT 1 FROM dbo.PPS_CHG_HISTORY AS HIST_DEL 
          WHERE HIST_DEL.TBL_NM = HIST.TBL_NM
          AND HIST_DEL.TBL_KEY_COL_VAL = HIST.TBL_KEY_COL_VAL
          AND HIST_DEL.CHG_EVNT_TRGR_DESC = ''Delete''))';

   EXECUTE DeletedRcrdsSQLString USING TableName, TableKeyColName;
   
   INSERT INTO dbo.MASTERRUNLOG (PARENTDESC, SHORTDESC, TABLENAME, UPDATETIME, DATABASE, ADDLINFO, PROCESSNAME, NBRROWS, METHOD)
   VALUES (parentprocess, 'Update Change History', 'PPS_CHG_HISTORY', NOW(), current_database(), 'Capture Deleted Records from ' || TableName, 'dbo.CAPTURE_CHG_HISTORY', NULL, NULL);
   
   --==========================================================================================================
   --   Step 4:  Capture changes from Updated Records
   --==========================================================================================================
   --   Step 4 (a):  Identify Common Columns that are avaiable in both original and Before Image tables
   --==========================================================================================================

   DROP TABLE IF EXISTS Common_Columns;
   
   SCRIPT1 := 'CREATE TABLE Common_Columns AS 
            SELECT COLUMN_NAME
            FROM INFORMATION_SCHEMA.COLUMNS
            WHERE TABLE_NAME = $1
            AND COLUMN_NAME != $2
            AND COLUMN_NAME NOT IN
            (SELECT TEXT_VAL FROM dbo.PPS_PARMS WHERE PARM_TYP = ''CHANGE COMPARE EXCLUSION'')
            INTERSECT
            SELECT COLUMN_NAME
            FROM INFORMATION_SCHEMA.COLUMNS
            WHERE TABLE_NAME = $3
            AND COLUMN_NAME != $2
            AND COLUMN_NAME NOT IN
            (SELECT TEXT_VAL FROM dbo.PPS_PARMS WHERE PARM_TYP = ''CHANGE COMPARE EXCLUSION'')';
   
   EXECUTE SCRIPT1 USING TableName, TableKeyColName, BeforeImageTableName;
   
   --==========================================================================================================
   --   Step 4 (b):  Identify Updated Records and load Table Key Columns into dbo.Updated_Records
   --==========================================================================================================

   EXECUTE 'DROP TABLE IF EXISTS Updated_Records';
   
   SELECT STRING_AGG(COLUMN_NAME, ', ') INTO AttrList
    FROM (
        SELECT DISTINCT COLUMN_NAME
        FROM Common_Columns
    ) AS Common_Columns_List;
   
   EXECUTE 'CREATE TABLE Updated_Records AS 
            SELECT ' || TableKeyColName || ' AS TableKeyColName
            FROM (SELECT ' || TableKeyColName || ', ' || AttrList || ' 
                  FROM dbo.' || BeforeImageTableName || ' EXCEPT 
                  SELECT ' || TableKeyColName || ', ' || AttrList || ' 
                  FROM dbo.' || TableName || ') AS UpdtRcrds'
   USING TableName, TableKeyColName, BeforeImageTableName;

   --==========================================================================================================
   --   Step 4 (c):  For every Updated Records, process every common column and log differences if any
   --==========================================================================================================
		 
   FOR v_ColumnName IN
      SELECT COLUMN_NAME FROM Common_Columns
   LOOP
   
	  --========================================================================================================
      --   Step 5:  Process Updated Records one by one in a Loop
      --=======================================================================================================
	  
	  IF (v_LAST_UPDT_USR = 'Not_Available')
	  THEN
   
		UpdatedRcrdsSQLString :=
			'INSERT INTO dbo.PPS_CHG_HISTORY 
			(
			TBL_NM,
			TBL_KEY_COL_NM,
			TBL_KEY_COL_VAL,
			CHG_EVNT_TRGR_DESC,
			CHG_ATTR_NM,
			CHG_PREV_VAL,
			CHG_NEW_VAL,
			CHG_EVNT_DT,
			CHG_EVNT_USR,
			RATIONALE
			)
			( SELECT $1, $2, CUR.' || TableKeyColName || ', 
				CASE 
					WHEN $1 = ''RPT_INFO''
						AND EXISTS (SELECT 1 FROM dbo.RPT_OVERRIDES ovr 
									WHERE cast(ovr.RPT_RCRD_ID as varchar(50)) = cast(CUR.' || TableKeyColName || ' as varchar(50))
									AND ovr.OVR_COL_NM = $3 
									AND ovr.OVR_TYPE = ''Report Record'' 
									AND ovr.OVR_STATUS_CD = ''Approved'')
						THEN ''Override''
					WHEN $1 = ''RPT_INFO''
						AND EXISTS (SELECT 1 FROM dbo.RPT_OVERRIDES ovr 
									INNER JOIN dbo.RPT_INFO ri_in
									ON ri_in.RPT_ID = ovr.RPT_ID
									AND ri_in.CUST_ID = ovr.CUST_ID
									AND cast(ri_in.RPT_RCRD_ID as varchar(50)) = cast(CUR.' || TableKeyColName || ' as varchar(50))
									WHERE ovr.OVR_TYPE = ''Report Customer'' 
									AND ovr.OVR_STATUS_CD = ''Approved''
									AND ovr.OVR_COL_NM = $3)
						THEN ''Override''
					ELSE ''Update''
				END AS CHG_EVNT_TRGR_DESC, 
				$3 AS CHG_ATTR_NM, 
				PREV.' || v_ColumnName || ' AS CHG_PREV_VAL, 
				CUR.' || v_ColumnName || ' AS CHG_NEW_VAL, 
				' || v_LST_UPDT_DT || ' AS CHG_EVNT_DT,
				''' || v_LAST_UPDT_USR || ''' AS CHG_EVNT_USR, PREV.rationale
				FROM dbo.' || TableName || ' AS CUR 
				INNER JOIN dbo.' || BeforeImageTableName || ' AS PREV 
				ON CUR.' || TableKeyColName || ' = PREV.' || TableKeyColName || ' 
				INNER JOIN Updated_Records AS UpdtRcrds
				ON CUR.' || TableKeyColName || ' = UpdtRcrds.TableKeyColName 
				WHERE COALESCE( CAST( CUR.' || v_ColumnName || ' AS VARCHAR(4000)), ''~~~'')  
				!= COALESCE( CAST( PREV.' || v_ColumnName || ' AS VARCHAR(4000)), ''~~~''))';
		ELSE
		
		UpdatedRcrdsSQLString :=
			'INSERT INTO dbo.PPS_CHG_HISTORY 
			(
			TBL_NM,
			TBL_KEY_COL_NM,
			TBL_KEY_COL_VAL,
			CHG_EVNT_TRGR_DESC,
			CHG_ATTR_NM,
			CHG_PREV_VAL,
			CHG_NEW_VAL,
			CHG_EVNT_DT,
			CHG_EVNT_USR,
			RATIONALE
			)
			( SELECT $1, $2, CUR.' || TableKeyColName || ', 
				CASE 
					WHEN $1 = ''RPT_INFO''
						AND EXISTS (SELECT 1 FROM dbo.RPT_OVERRIDES ovr 
									WHERE cast(ovr.RPT_RCRD_ID as varchar(50)) = cast(CUR.' || TableKeyColName || ' as varchar(50))
									AND ovr.OVR_COL_NM = $3 
									AND ovr.OVR_TYPE = ''Report Record'' 
									AND ovr.OVR_STATUS_CD = ''Approved'')
						THEN ''Override''
					WHEN $1 = ''RPT_INFO''
						AND EXISTS (SELECT 1 FROM dbo.RPT_OVERRIDES ovr 
									INNER JOIN dbo.RPT_INFO ri_in
									ON ri_in.RPT_ID = ovr.RPT_ID
									AND ri_in.CUST_ID = ovr.CUST_ID
									AND cast(ri_in.RPT_RCRD_ID as varchar(50)) = cast(CUR.' || TableKeyColName || ' as varchar(50))
									WHERE ovr.OVR_TYPE = ''Report Customer'' 
									AND ovr.OVR_STATUS_CD = ''Approved''
									AND ovr.OVR_COL_NM = $3)
						THEN ''Override''
					ELSE ''Update''
				END AS CHG_EVNT_TRGR_DESC, 
				$3 AS CHG_ATTR_NM, 
				PREV.' || v_ColumnName || ' AS CHG_PREV_VAL, 
				CUR.' || v_ColumnName || ' AS CHG_NEW_VAL, 
				' || v_LST_UPDT_DT || ' AS CHG_EVNT_DT,
				' || v_LAST_UPDT_USR || ' AS CHG_EVNT_USR, PREV.rationale
				FROM dbo.' || TableName || ' AS CUR 
				INNER JOIN dbo.' || BeforeImageTableName || ' AS PREV 
				ON CUR.' || TableKeyColName || ' = PREV.' || TableKeyColName || ' 
				INNER JOIN Updated_Records AS UpdtRcrds
				ON CUR.' || TableKeyColName || ' = UpdtRcrds.TableKeyColName 
				WHERE COALESCE( CAST( CUR.' || v_ColumnName || ' AS VARCHAR(4000)), ''~~~'')  
				!= COALESCE( CAST( PREV.' || v_ColumnName || ' AS VARCHAR(4000)), ''~~~''))';
		
		END IF;

      EXECUTE UpdatedRcrdsSQLString USING TableName, TableKeyColName, v_ColumnName;
   END LOOP;
   
   INSERT INTO dbo.MASTERRUNLOG (PARENTDESC, SHORTDESC, TABLENAME, UPDATETIME, DATABASE, ADDLINFO, PROCESSNAME, NBRROWS, METHOD)
   VALUES (parentprocess, 'Update Change History', 'PPS_CHG_HISTORY', NOW(), current_database(), 'Capture updates for ' || TableName, 'dbo.CAPTURE_CHG_HISTORY', NULL, NULL);

   -- Drop temporary tables
   EXECUTE 'DROP TABLE IF EXISTS Common_Columns';
   EXECUTE 'DROP TABLE IF EXISTS Updated_Records';
   
   --=======================================================================================================
   --   Step 6:  Create before image snapshot
   --========================================================================================================
	  
   EXECUTE 'DROP TABLE IF EXISTS dbo.' || BeforeImageTableName;
   
   EXECUTE 'CREATE TABLE IF NOT EXISTS dbo.' || BeforeImageTableName || ' AS SELECT * FROM dbo.' || TableName;

   IndexName := LEFT ('IDX_BI_' || TableName || '_' || TableKeyColName, 128);

   CreateIndexSQLString :=
      'CREATE INDEX IF NOT EXISTS ' || IndexName ||
      ' ON dbo.' || BeforeImageTableName || ' (' || TableKeyColName || ')';

   EXECUTE CreateIndexSQLString;
   
   INSERT INTO dbo.MASTERRUNLOG (PARENTDESC, SHORTDESC, TABLENAME, UPDATETIME, DATABASE, ADDLINFO, PROCESSNAME, NBRROWS, METHOD)
   VALUES (parentprocess, 'Update Change History', 'PPS_CHG_HISTORY', NOW(), current_database(), 'Before Image for ' || TableName || ' has been created', 'dbo.CAPTURE_CHG_HISTORY', NULL, NULL);

   -- Log process completion
   INSERT INTO dbo.MASTERRUNLOG (PARENTDESC, SHORTDESC, TABLENAME, UPDATETIME, DATABASE, ADDLINFO, PROCESSNAME, NBRROWS, METHOD)
   VALUES (ParentProcess, 'Update Change History', 'PPS_CHG_HISTORY', NOW(), current_database(), 'Process Ended', 'dbo.CAPTURE_CHG_HISTORY', NULL, NULL);

END;
$BODY$;
ALTER PROCEDURE dbo.capture_chg_history(character varying, character varying, character varying)
    OWNER TO pgadmin;
