-- PROCEDURE: dbo.rpt_submsn_rmvl(character varying)

-- DROP PROCEDURE IF EXISTS dbo.rpt_submsn_rmvl(character varying);

CREATE OR REPLACE PROCEDURE dbo.rpt_submsn_rmvl(
	IN par_parentprocess character varying DEFAULT NULL::character varying)
LANGUAGE 'plpgsql'
AS $BODY$
/* ============================================================================================================ */
/* Process Name:  RPT_SUBMSN_RMVL */
/* */
/* Author:  Balakrishnan Sakthivel */
/* */
/* Purpose: To delete records from Report Submission Removal Table */
/* when DELETE_SBMSN_REMOVALS_FLG is set to Y in RPT_SUBMSN */
/* */
/* Change Log */
/* */
/* Change Date   Person making change       CR Number         Description of Change */
/* ---------------------------------------------------------------------------------------------------------- */
/* 1-Nov-2015    Balakrishnan Sakthivel     CHG0049360   	    Initial Development */
/* 23-Jan-2023 Kiran RJ Postgres Migration*/
/* ============================================================================================================= */
DECLARE
    error_catch$ERROR_NUMBER TEXT;
    error_catch$ERROR_SEVERITY TEXT;
    error_catch$ERROR_STATE TEXT;
    error_catch$ERROR_LINE TEXT;
    error_catch$ERROR_PROCEDURE TEXT;
    error_catch$ERROR_MESSAGE TEXT;
BEGIN
    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES (par_ParentProcess, 'Report Submission Removal', 'RPT_SUBMSN_REMOVAL', clock_timestamp(), current_database(), 'Process Started', 'ACT_OWNER.RPT_SUBMSN_RMVL', NULL, NULL);

    BEGIN
        DELETE FROM dbo.rpt_submsn_removal
            WHERE rpt_sbmsn_id IN (SELECT
                rpt_sbmsn_id
                FROM dbo.rpt_submsn
                WHERE LOWER(delete_sbmsn_removals_flg) = LOWER('Y'));
        EXCEPTION
            WHEN OTHERS THEN
                error_catch$ERROR_NUMBER := '0';
                error_catch$ERROR_SEVERITY := '0';
                error_catch$ERROR_LINE := '0';
                error_catch$ERROR_PROCEDURE := 'RPT_SUBMSN_RMVL';
                GET STACKED DIAGNOSTICS error_catch$ERROR_STATE = RETURNED_SQLSTATE,
                    error_catch$ERROR_MESSAGE = MESSAGE_TEXT;
                INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                VALUES (par_ParentProcess, 'Report Submission Removal', 'RPT_SUBMSN_REMOVAL', clock_timestamp(), current_database(), 'ERROR: ' || ' | Error Number = ' || COALESCE(CAST (error_catch$ERROR_NUMBER AS VARCHAR(10)), '') || ' | Error Line = ' || COALESCE(CAST (error_catch$ERROR_LINE AS VARCHAR(10)), '') || ' | Error Message = ' || COALESCE(error_catch$ERROR_MESSAGE, ''), 'ACT_OWNER.RPT_SUBMSN_RMVL', NULL, NULL);
                RETURN;
    END;
    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES (par_ParentProcess, 'Report Submission Removal', 'RPT_SUBMSN_REMOVAL', clock_timestamp(), current_database(), 'Process Ended', 'ACT_OWNER.RPT_SUBMSN_RMVL', NULL, NULL);
END;
$BODY$;
ALTER PROCEDURE dbo.rpt_submsn_rmvl(character varying)
    OWNER TO pgadmin;
