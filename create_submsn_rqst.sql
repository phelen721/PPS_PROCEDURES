-- PROCEDURE: dbo.create_submsn_rqst(character varying)

-- DROP PROCEDURE IF EXISTS dbo.create_submsn_rqst(character varying);

CREATE OR REPLACE PROCEDURE dbo.create_submsn_rqst(
	IN par_parentprocess character varying DEFAULT NULL::character varying)
LANGUAGE 'plpgsql'
AS $BODY$
/* =========================================================================================================================================================================================== */
/* Process Name:  CREATE_SUBMSN_RQST */
/* */
/* Author:  Balakrishnan Sakthivel */
/* */
/* Purpose: To create Report Submission Records based on Schedule as well as Consent Change */
/* */
/* Special Rules/Considerations: */
/* 1.When the due date calculated for a consent change is less than a scheduled submission record */
/* A new submission record is created with 'Requested' status for consent change */
/* 2.For any Report ID, one submission record is created for every extract and file configuration code combination. */
/* */
/* Change Log */
/* */
/* Change Date   Person making change       CR Number         Description of Change */
/* ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- */
/* 15-Oct-2015   Balakrishnan Sakthivel      CHG0049360        Initial Development */
/* 10-Feb-2015   Balakrishnan Sakthivel      CHG0080002        Release 1.4 Changes */
/* In both scheduled submission and consent change driven submission records, */
/* Join to RPT_EXTRACT_GENL is made to be a LEFT OUTER join to implement change in requirement as described below: */
/* If selected RPT_ID is assocated with an active record in RPT_EXTRACT_GENL, populate EXT_NM */
/* from RPT_EXTRACT_GENL table. Otherwise, leave this field NULL. */
/* JOIN conditions on EXT_NM updated to handle NULL values */
/* Mapping for LAST_UPDT_USR and RCRD_CRTD_USR are set to cia_owner. */
/* In consent change driven submission records, the logic to identify customers with consent change is corrected. */
/* 12-Jul-2016   Jeff Volz					  CHG0777222		Applying code to catch cases where a consent record has gone from permission granted */
/* to unknown.  NULL values were causing failure of the stored procedure. */
/* For these cases, we will now use the current date plus 24 hours. */
/* 30-Aug-2016	  Jeff Volz					  CHG0981634		Applying code to add one day whenever the calculated requested submission date is prior to or on the current date. */
/* 26-Sep-2016   Rahul Thakur	   			  CHG0982661		If FILE_CONFIG_TYP from the RPT_FILE_CNTRL table equals 'FORMATTED' associated with the respective FILE_CONFIG_CD_X */
/* from RPT_CNTRL table, then setting the EXT_NM as NULL */
/* 10-Jul-2017	  Jeff Volz					  CHG1117982		Correcting instances referring to RFRSH_CNTRL_CD of 'ConsentUpdate-Override' and replacing with current */
/* and correct value of 'Lock with Consent Update' */
/* =========================================================================================================================================================================================== */
DECLARE
    var_SchdldSubmnRcrdCnt INTEGER DEFAULT NULL;
    var_CnsntChngSubmnRcrdCnt INTEGER DEFAULT NULL;
    error_catch$ERROR_NUMBER TEXT;
    error_catch$ERROR_SEVERITY TEXT;
    error_catch$ERROR_STATE TEXT;
    error_catch$ERROR_LINE TEXT;
    error_catch$ERROR_PROCEDURE TEXT;
    error_catch$ERROR_MESSAGE TEXT;
BEGIN
    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES (par_ParentProcess, 'Report Submission', NULL, clock_timestamp(), current_database(), 'Process Started', 'ACT_OWNER.CREATE_SUBMSN_RQST', NULL, NULL);

    BEGIN
        INSERT INTO dbo.rpt_submsn (rpt_sbmsn_status_cd, rpt_sbmsn_typ_cd, rpt_id, ext_nm, file_config_cd, rpt_sbmsn_rsn_cd, rpt_sbmsn_rqstd_gen_dt, last_updt_dt, last_updt_usr, rcrd_crtd_dt, rcrd_crtd_usr)
        SELECT
            'Requested' AS rpt_sbmsn_status_cd, 'Full' AS rpt_sbmsn_typ_cd, rc.rpt_id AS rpt_id,
            CASE
                WHEN LOWER(rfc.file_config_typ) = LOWER('FORMATTED') THEN NULL
                ELSE reg.ext_nm
            END AS ext_nm, rc.file_config_cd_1 AS file_config_cd, 'Scheduled' AS rpt_sbmsn_rsn_cd, (COALESCE(rs.rpt_sbmsn_rqstd_gen_dt, clock_timestamp()))::TIMESTAMP + (rc.file_sbmsn_freq_days::NUMERIC || ' DAY')::INTERVAL AS rpt_sbmsn_rqstd_gen_dt, clock_timestamp() AS lst_updt_dt, 'cia_owner' AS last_updt_usr, clock_timestamp() AS rcrd_crtd_dt, 'cia_owner' AS rcrd_crtd_usr
            FROM dbo.rpt_cntrl AS rc
            LEFT OUTER JOIN dbo.rpt_extract_genl AS reg
                ON LOWER(rc.rpt_id) = LOWER(reg.rpt_id) AND LOWER(reg.ext_type) = LOWER('Report') AND LOWER(reg.ext_sts_cd) = LOWER('Active')
            LEFT OUTER JOIN dbo.rpt_submsn AS rs
                ON LOWER(rs.rpt_id) = LOWER(rc.rpt_id) AND LOWER(rs.file_config_cd) = LOWER(rc.file_config_cd_1) AND LOWER(COALESCE(rs.ext_nm, '~~~')) = LOWER(COALESCE(reg.ext_nm, '~~~')) AND LOWER(rs.rpt_sbmsn_rsn_cd) = LOWER('Scheduled')
            LEFT OUTER JOIN dbo.rpt_file_cntrl AS rfc
                ON LOWER(rfc.file_config_cd) = LOWER(rc.file_config_cd_1)
            WHERE rc.file_config_cd_1 IS NOT NULL AND rc.file_sbmsn_freq_days IS NOT NULL AND COALESCE(rs.rpt_sbmsn_rqstd_gen_dt, CAST ('1900-01-01' AS DATE)) < clock_timestamp() AND NOT EXISTS (SELECT
                1
                FROM dbo.rpt_submsn AS rs_in
                WHERE LOWER(rs_in.rpt_id) = LOWER(rs.rpt_id) AND LOWER(rs_in.file_config_cd) = LOWER(rs.file_config_cd) AND LOWER(COALESCE(rs_in.ext_nm, '~~~')) = LOWER(COALESCE(rs.ext_nm, '~~~')) AND LOWER(rs_in.rpt_sbmsn_rsn_cd) = LOWER('Scheduled') AND rs_in.rpt_sbmsn_rqstd_gen_dt > rs.rpt_sbmsn_rqstd_gen_dt)
        UNION
        SELECT
            'Requested' AS rpt_sbmsn_status_cd, 'Full' AS rpt_sbmsn_typ_cd, rc.rpt_id AS rpt_id,
            CASE
                WHEN LOWER(rfc.file_config_typ) = LOWER('FORMATTED') THEN NULL
                ELSE reg.ext_nm
            END AS ext_nm, rc.file_config_cd_2 AS file_config_cd, 'Scheduled' AS rpt_sbmsn_rsn_cd, (COALESCE(rs.rpt_sbmsn_rqstd_gen_dt, clock_timestamp()))::TIMESTAMP + (rc.file_sbmsn_freq_days::NUMERIC || ' DAY')::INTERVAL AS rpt_sbmsn_rqstd_gen_dt, clock_timestamp() AS lst_updt_dt, 'cia_owner' AS last_updt_usr, clock_timestamp() AS rcrd_crtd_dt, 'cia_owner' AS rcrd_crtd_usr
            FROM dbo.rpt_cntrl AS rc
            LEFT OUTER JOIN dbo.rpt_extract_genl AS reg
                ON LOWER(rc.rpt_id) = LOWER(reg.rpt_id) AND LOWER(reg.ext_type) = LOWER('Report') AND LOWER(reg.ext_sts_cd) = LOWER('Active')
            LEFT OUTER JOIN dbo.rpt_submsn AS rs
                ON LOWER(rs.rpt_id) = LOWER(rc.rpt_id) AND LOWER(rs.file_config_cd) = LOWER(rc.file_config_cd_2) AND LOWER(COALESCE(rs.ext_nm, '~~~')) = LOWER(COALESCE(reg.ext_nm, '~~~')) AND LOWER(rs.rpt_sbmsn_rsn_cd) = LOWER('Scheduled')
            LEFT OUTER JOIN dbo.rpt_file_cntrl AS rfc
                ON LOWER(rfc.file_config_cd) = LOWER(rc.file_config_cd_2)
            WHERE rc.file_config_cd_2 IS NOT NULL AND rc.file_sbmsn_freq_days IS NOT NULL AND COALESCE(rs.rpt_sbmsn_rqstd_gen_dt, CAST ('1900-01-01' AS DATE)) < clock_timestamp() AND NOT EXISTS (SELECT
                1
                FROM dbo.rpt_submsn AS rs_in
                WHERE LOWER(rs_in.rpt_id) = LOWER(rs.rpt_id) AND LOWER(rs_in.file_config_cd) = LOWER(rs.file_config_cd) AND LOWER(COALESCE(rs_in.ext_nm, '~~~')) = LOWER(COALESCE(rs.ext_nm, '~~~')) AND LOWER(rs_in.rpt_sbmsn_rsn_cd) = LOWER('Scheduled') AND rs_in.rpt_sbmsn_rqstd_gen_dt > rs.rpt_sbmsn_rqstd_gen_dt)
        UNION
        SELECT
            'Requested' AS rpt_sbmsn_status_cd, 'Full' AS rpt_sbmsn_typ_cd, rc.rpt_id AS rpt_id,
            CASE
                WHEN LOWER(rfc.file_config_typ) = LOWER('FORMATTED') THEN NULL
                ELSE reg.ext_nm
            END AS ext_nm, rc.file_config_cd_3 AS file_config_cd, 'Scheduled' AS rpt_sbmsn_rsn_cd, (COALESCE(rs.rpt_sbmsn_rqstd_gen_dt, clock_timestamp()))::TIMESTAMP + (rc.file_sbmsn_freq_days::NUMERIC || ' DAY')::INTERVAL AS rpt_sbmsn_rqstd_gen_dt, clock_timestamp() AS lst_updt_dt, 'cia_owner' AS last_updt_usr, clock_timestamp() AS rcrd_crtd_dt, 'cia_owner' AS rcrd_crtd_usr
            FROM dbo.rpt_cntrl AS rc
            LEFT OUTER JOIN dbo.rpt_extract_genl AS reg
                ON LOWER(rc.rpt_id) = LOWER(reg.rpt_id) AND LOWER(reg.ext_type) = LOWER('Report') AND LOWER(reg.ext_sts_cd) = LOWER('Active')
            LEFT OUTER JOIN dbo.rpt_submsn AS rs
                ON LOWER(rs.rpt_id) = LOWER(rc.rpt_id) AND LOWER(rs.file_config_cd) = LOWER(rc.file_config_cd_3) AND LOWER(COALESCE(rs.ext_nm, '~~~')) = LOWER(COALESCE(reg.ext_nm, '~~~')) AND LOWER(rs.rpt_sbmsn_rsn_cd) = LOWER('Scheduled')
            LEFT OUTER JOIN dbo.rpt_file_cntrl AS rfc
                ON LOWER(rfc.file_config_cd) = LOWER(rc.file_config_cd_3)
            WHERE rc.file_config_cd_3 IS NOT NULL AND rc.file_sbmsn_freq_days IS NOT NULL AND COALESCE(rs.rpt_sbmsn_rqstd_gen_dt, CAST ('1900-01-01' AS DATE)) < clock_timestamp() AND NOT EXISTS (SELECT
                1
                FROM dbo.rpt_submsn AS rs_in
                WHERE LOWER(rs_in.rpt_id) = LOWER(rs.rpt_id) AND LOWER(rs_in.file_config_cd) = LOWER(rs.file_config_cd) AND LOWER(COALESCE(rs_in.ext_nm, '~~~')) = LOWER(COALESCE(rs.ext_nm, '~~~')) AND LOWER(rs_in.rpt_sbmsn_rsn_cd) = LOWER('Scheduled') AND rs_in.rpt_sbmsn_rqstd_gen_dt > rs.rpt_sbmsn_rqstd_gen_dt);
        --var_SchdldSubmnRcrdCnt := (SELECT
            --"var_@ROWCOUNT");
			var_SchdldSubmnRcrdCnt := NULL;
        INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
        VALUES (par_ParentProcess, 'Report Submission', NULL, clock_timestamp(), current_database(), 'Scheduled Submission Completed', 'ACT_OWNER.CREATE_SUBMSN_RQST', var_SchdldSubmnRcrdCnt, NULL);
        INSERT INTO dbo.rpt_submsn (rpt_sbmsn_status_cd, rpt_sbmsn_typ_cd, rpt_id, ext_nm, file_config_cd, rpt_sbmsn_rsn_cd, rpt_sbmsn_rqstd_gen_dt, last_updt_dt, last_updt_usr, rcrd_crtd_dt, rcrd_crtd_usr)
        SELECT DISTINCT
            'Requested' AS rpt_sbmsn_status_cd, 'Full' AS rpt_sbmsn_typ_cd, rc.rpt_id AS rpt_id,
            CASE
                WHEN LOWER(rfc.file_config_typ) = LOWER('FORMATTED') THEN NULL
                ELSE reg.ext_nm
            END AS ext_nm, rc.file_config_cd_1 AS file_config_cd, 'Consent Change' AS rpt_sbmsn_rsn_cd,
            CASE
                WHEN cgi.cnsnt_strt_dt IS NULL THEN CAST (CAST (clock_timestamp() + (1::NUMERIC || ' days')::INTERVAL AS DATE) AS TIMESTAMP WITHOUT TIME ZONE)
                WHEN MIN(cgi.cnsnt_strt_dt + (rc.cnsnt_chng_prcsng_days::NUMERIC || ' DAY')::INTERVAL) OVER (PARTITION BY rc.rpt_id) <= clock_timestamp() THEN CAST (CAST (clock_timestamp() + (1::NUMERIC || ' days')::INTERVAL AS DATE) AS TIMESTAMP WITHOUT TIME ZONE)
                ELSE MIN(cgi.cnsnt_strt_dt + (rc.cnsnt_chng_prcsng_days::NUMERIC || ' DAY')::INTERVAL) OVER (PARTITION BY rc.rpt_id)
            END AS rpt_sbmsn_rqstd_gen_dt, clock_timestamp() AS lst_updt_dt, 'cia_owner' AS last_updt_usr, clock_timestamp() AS rcrd_crtd_dt, 'cia_owner' AS rcrd_crtd_usr
            FROM dbo.rpt_cntrl AS rc
            INNER JOIN dbo.rpt_info AS ri
                ON LOWER(ri.rpt_id) = LOWER(rc.rpt_id)
            INNER JOIN dbo.cust_genl_info AS cgi
                ON LOWER(ri.cust_id) = LOWER(cgi.cust_id)
            LEFT OUTER JOIN dbo.rpt_submsn AS rs
                ON rs.rpt_sbmsn_id = ri.rpt_sbmsn_id
            LEFT OUTER JOIN dbo.rpt_extract_genl AS reg
                ON LOWER(reg.rpt_id) = LOWER(rc.rpt_id) AND LOWER(reg.ext_type) = LOWER('Report') AND LOWER(reg.ext_sts_cd) = LOWER('Active')
            LEFT OUTER JOIN dbo.rpt_file_cntrl AS rfc
                ON LOWER(rfc.file_config_cd) = LOWER(rc.file_config_cd_1)
            WHERE LOWER(rc.rfrsh_cntl_cd) = LOWER('Lock with Consent Update') AND rc.cnsnt_chng_prcsng_days IS NOT NULL AND rc.file_config_cd_1 IS NOT NULL AND ri.rpt_sbmsn_id IS NOT NULL AND ri.agg_typ_lst_updt_dt > rs.rpt_sbmsn_actl_gen_dt AND NOT EXISTS (SELECT
                1
                FROM dbo.rpt_submsn AS rs_in
                WHERE LOWER(rs_in.rpt_id) = LOWER(rc.rpt_id) AND LOWER(rs_in.file_config_cd) = LOWER(rc.file_config_cd_1) AND LOWER(COALESCE(rs_in.ext_nm, '~~~')) = LOWER(COALESCE(reg.ext_nm, '~~~')) AND rs_in.rpt_sbmsn_rqstd_gen_dt <= (COALESCE(cgi.cnsnt_strt_dt, '9999-01-01'))::TIMESTAMP + (rc.cnsnt_chng_prcsng_days::NUMERIC || ' DAY')::INTERVAL AND LOWER(rs_in.rpt_sbmsn_status_cd) = LOWER('Requested'))
        UNION
        SELECT DISTINCT
            'Requested' AS rpt_sbmsn_status_cd, 'Full' AS rpt_sbmsn_typ_cd, rc.rpt_id AS rpt_id,
            CASE
                WHEN LOWER(rfc.file_config_typ) = LOWER('FORMATTED') THEN NULL
                ELSE reg.ext_nm
            END AS ext_nm, rc.file_config_cd_2 AS file_config_cd, 'Consent Change' AS rpt_sbmsn_rsn_cd,
            CASE
                WHEN cgi.cnsnt_strt_dt IS NULL THEN CAST (CAST (clock_timestamp() + (1::NUMERIC || ' days')::INTERVAL AS DATE) AS TIMESTAMP WITHOUT TIME ZONE)
                WHEN MIN(cgi.cnsnt_strt_dt + (rc.cnsnt_chng_prcsng_days::NUMERIC || ' DAY')::INTERVAL) OVER (PARTITION BY rc.rpt_id) <= clock_timestamp() THEN CAST (CAST (clock_timestamp() + (1::NUMERIC || ' days')::INTERVAL AS DATE) AS TIMESTAMP WITHOUT TIME ZONE)
                ELSE MIN(cgi.cnsnt_strt_dt + (rc.cnsnt_chng_prcsng_days::NUMERIC || ' DAY')::INTERVAL) OVER (PARTITION BY rc.rpt_id)
            END AS rpt_sbmsn_rqstd_gen_dt, clock_timestamp() AS lst_updt_dt, 'cia_owner' AS last_updt_usr, clock_timestamp() AS rcrd_crtd_dt, 'cia_owner' AS rcrd_crtd_usr
            FROM dbo.rpt_cntrl AS rc
            INNER JOIN dbo.rpt_info AS ri
                ON LOWER(ri.rpt_id) = LOWER(rc.rpt_id)
            INNER JOIN dbo.cust_genl_info AS cgi
                ON LOWER(ri.cust_id) = LOWER(cgi.cust_id)
            LEFT OUTER JOIN dbo.rpt_submsn AS rs
                ON rs.rpt_sbmsn_id = ri.rpt_sbmsn_id
            LEFT OUTER JOIN dbo.rpt_extract_genl AS reg
                ON LOWER(reg.rpt_id) = LOWER(rc.rpt_id) AND LOWER(reg.ext_type) = LOWER('Report') AND LOWER(reg.ext_sts_cd) = LOWER('Active')
            LEFT OUTER JOIN dbo.rpt_file_cntrl AS rfc
                ON LOWER(rfc.file_config_cd) = LOWER(rc.file_config_cd_2)
            WHERE LOWER(rc.rfrsh_cntl_cd) = LOWER('Lock with Consent Update') AND rc.cnsnt_chng_prcsng_days IS NOT NULL AND rc.file_config_cd_2 IS NOT NULL AND ri.rpt_sbmsn_id IS NOT NULL AND ri.agg_typ_lst_updt_dt > rs.rpt_sbmsn_actl_gen_dt AND NOT EXISTS (SELECT
                1
                FROM dbo.rpt_submsn AS rs_in
                WHERE LOWER(rs_in.rpt_id) = LOWER(rc.rpt_id) AND LOWER(rs_in.file_config_cd) = LOWER(rc.file_config_cd_2) AND LOWER(COALESCE(rs_in.ext_nm, '~~~')) = LOWER(COALESCE(reg.ext_nm, '~~~')) AND rs_in.rpt_sbmsn_rqstd_gen_dt <= (COALESCE(cgi.cnsnt_strt_dt, '9999-01-01'))::TIMESTAMP + (rc.cnsnt_chng_prcsng_days::NUMERIC || ' DAY')::INTERVAL AND LOWER(rs_in.rpt_sbmsn_status_cd) = LOWER('Requested'))
        UNION
        SELECT DISTINCT
            'Requested' AS rpt_sbmsn_status_cd, 'Full' AS rpt_sbmsn_typ_cd, rc.rpt_id AS rpt_id,
            CASE
                WHEN LOWER(rfc.file_config_typ) = LOWER('FORMATTED') THEN NULL
                ELSE reg.ext_nm
            END AS ext_nm, rc.file_config_cd_3 AS file_config_cd, 'Consent Change' AS rpt_sbmsn_rsn_cd,
            CASE
                WHEN cgi.cnsnt_strt_dt IS NULL THEN CAST (CAST (clock_timestamp() + (1::NUMERIC || ' days')::INTERVAL AS DATE) AS TIMESTAMP WITHOUT TIME ZONE)
                WHEN MIN(cgi.cnsnt_strt_dt + (rc.cnsnt_chng_prcsng_days::NUMERIC || ' DAY')::INTERVAL) OVER (PARTITION BY rc.rpt_id) <= clock_timestamp() THEN CAST (CAST (clock_timestamp() + (1::NUMERIC || ' days')::INTERVAL AS DATE) AS TIMESTAMP WITHOUT TIME ZONE)
                ELSE MIN(cgi.cnsnt_strt_dt + (rc.cnsnt_chng_prcsng_days::NUMERIC || ' DAY')::INTERVAL) OVER (PARTITION BY rc.rpt_id)
            END AS rpt_sbmsn_rqstd_gen_dt, clock_timestamp() AS lst_updt_dt, 'cia_owner' AS last_updt_usr, clock_timestamp() AS rcrd_crtd_dt, 'cia_owner' AS rcrd_crtd_usr
            FROM dbo.rpt_cntrl AS rc
            INNER JOIN dbo.rpt_info AS ri
                ON LOWER(ri.rpt_id) = LOWER(rc.rpt_id)
            INNER JOIN dbo.cust_genl_info AS cgi
                ON LOWER(ri.cust_id) = LOWER(cgi.cust_id)
            LEFT OUTER JOIN dbo.rpt_submsn AS rs
                ON rs.rpt_sbmsn_id = ri.rpt_sbmsn_id
            LEFT OUTER JOIN dbo.rpt_extract_genl AS reg
                ON LOWER(reg.rpt_id) = LOWER(rc.rpt_id) AND LOWER(reg.ext_type) = LOWER('Report') AND LOWER(reg.ext_sts_cd) = LOWER('Active')
            LEFT OUTER JOIN dbo.rpt_file_cntrl AS rfc
                ON LOWER(rfc.file_config_cd) = LOWER(rc.file_config_cd_3)
            WHERE LOWER(rc.rfrsh_cntl_cd) = LOWER('Lock with Consent Update') AND rc.cnsnt_chng_prcsng_days IS NOT NULL AND rc.file_config_cd_3 IS NOT NULL AND ri.rpt_sbmsn_id IS NOT NULL AND ri.agg_typ_lst_updt_dt > rs.rpt_sbmsn_actl_gen_dt AND NOT EXISTS (SELECT
                1
                FROM dbo.rpt_submsn AS rs_in
                WHERE LOWER(rs_in.rpt_id) = LOWER(rc.rpt_id) AND LOWER(rs_in.file_config_cd) = LOWER(rc.file_config_cd_3) AND LOWER(COALESCE(rs_in.ext_nm, '~~~')) = LOWER(COALESCE(reg.ext_nm, '~~~')) AND rs_in.rpt_sbmsn_rqstd_gen_dt <= (COALESCE(cgi.cnsnt_strt_dt, '9999-01-01'))::TIMESTAMP + (rc.cnsnt_chng_prcsng_days::NUMERIC || ' DAY')::INTERVAL AND LOWER(rs_in.rpt_sbmsn_status_cd) = LOWER('Requested'));
        --var_CnsntChngSubmnRcrdCnt := (SELECT
            --"var_@ROWCOUNT");
			var_CnsntChngSubmnRcrdCnt := NULL;
        INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
        VALUES (par_ParentProcess, 'Report Submission', NULL, clock_timestamp(), current_database(), 'Consent Change Submission Completed', 'ACT_OWNER.CREATE_SUBMSN_RQST', var_CnsntChngSubmnRcrdCnt, NULL);
        EXCEPTION
            WHEN OTHERS THEN
                error_catch$ERROR_NUMBER := '0';
                error_catch$ERROR_SEVERITY := '0';
                error_catch$ERROR_LINE := '0';
                error_catch$ERROR_PROCEDURE := 'CREATE_SUBMSN_RQST';
                GET STACKED DIAGNOSTICS error_catch$ERROR_STATE = RETURNED_SQLSTATE,
                    error_catch$ERROR_MESSAGE = MESSAGE_TEXT;
                INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                VALUES (par_ParentProcess, 'Report Submission', NULL, clock_timestamp(), current_database(), 'ERROR: ' || ' | Error Number = ' || COALESCE(CAST (error_catch$ERROR_NUMBER AS VARCHAR(10)), '') || ' | Error Line = ' || COALESCE(CAST (error_catch$ERROR_LINE AS VARCHAR(10)), '') || ' | Error Message = ' || COALESCE(error_catch$ERROR_MESSAGE, ''), 'ACT_OWNER.CREATE_SUBMSN_RQST', NULL, NULL);
                RETURN;
    END;
    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES (par_ParentProcess, 'Report Submission', NULL, clock_timestamp(), current_database(), 'Process Ended', 'ACT_OWNER.CREATE_SUBMSN_RQST', NULL, NULL);
END;
$BODY$;
ALTER PROCEDURE dbo.create_submsn_rqst(character varying)
    OWNER TO pgadmin;
