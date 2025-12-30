-- PROCEDURE: dbo.update_destid_to_rptinfo()

-- DROP PROCEDURE IF EXISTS dbo.update_destid_to_rptinfo();

CREATE OR REPLACE PROCEDURE dbo.update_destid_to_rptinfo(
	)
LANGUAGE 'plpgsql'
AS $BODY$
/* =========================================================================================================================================================================================== */
/* Process Name:  update_destid_to_rptinfo */
/* */
/* Author: Kiran RJ */
/* */
/* Purpose: Update dest_id values to rpt _info,triggered from support table glue job cms_dest_rcrd_ids_load */
/* =========================================================================================================================================================================================== */

BEGIN

DROP TABLE IF EXISTS dbo.TEMP_DEST_ID_RPT_INFO_MAPPING;

CREATE TEMPORARY TABLE TEMP_DEST_ID_RPT_INFO_MAPPING
(rin_home_id CHAR VARYING (50),
cms_rcrd_id CHAR VARYING (50) );

INSERT INTO TEMP_DEST_ID_RPT_INFO_MAPPING
SELECT     ri.home_id,cdri.cms_rcrd_id
FROM
    dbo.RPT_INFO ri
INNER JOIN
    dbo.CMS_DEST_RCRD_IDS cdri
ON 
    ri.HOME_ID = cdri.HOME_ID
WHERE COALESCE(DEST_RCRD_ID,'')<>cdri.CMS_RCRD_ID;

UPDATE dbo.RPT_INFO as ri
SET dest_rcrd_id=tmp.cms_rcrd_id,
    lst_updt_dt=now()
from TEMP_DEST_ID_RPT_INFO_MAPPING as tmp
where ri.home_id=tmp.rin_home_id;

DROP TABLE TEMP_DEST_ID_RPT_INFO_MAPPING;

END;
$BODY$;
ALTER PROCEDURE dbo.update_destid_to_rptinfo()
    OWNER TO pgadmin;
