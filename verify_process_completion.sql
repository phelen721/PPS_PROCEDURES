-- PROCEDURE: dbo.verify_process_completion(character varying, character varying)

-- DROP PROCEDURE IF EXISTS dbo.verify_process_completion(character varying, character varying);

CREATE OR REPLACE PROCEDURE dbo.verify_process_completion(
	IN par_shortdesc character varying DEFAULT NULL::character varying,
	INOUT par_completionstatus character varying DEFAULT NULL::character varying)
LANGUAGE 'plpgsql'
AS $BODY$
/* ============================================================================================================== */
/* Process Name:  VERIFY_PROCESS_STATUS */
/* */
/* Author:  Balakrishnan Sakthivel */
/* */
/* Purpose: To verify completion status of any process which logs Status to the MasterRunLog */
/* This process takes the PROCESS NAME (Usually the Stored Procedure Name) as INPUT */
/* This process returns an output variable Load Status that stores the Load Status */
/* as either "COMPLETE" or "INCOMPLETE" */
/* This tool is useful in case of a need to check completion of a process */
/* before starting another one */
/* */
/* Change Log */
/* */
/* Change Date   Person making change       CR Number         Description of Change */
/* ---------------------------------------------------------------------------------------------------------- */
/* 14-May-2015   Balakrishnan Sakthivel     CHG0033509        Initial Development */
/* 10-Nov-2015   Balakrishnan Sakthivel     CHG0049360        Modified the code to identify completion status based on */
/* Short Description. Earlier completion status was calculated */
/* based on ProcessName */
/* Bug fix to eliminate dead wait in the last iteration */
/* Changed the logic from performing CHECK - WAIT repeatedly for 5 iterations */
/* It is now CHECK first, and only when first CHECK is not successful, */
/* then 5 iterations of WAIT - CHECK is executed */
/* 13-Oct-2017	 Hanika Singh				 CHG1152080		   Changed the input parameter comparison to indicate that the process should */
/* look for log entries that contain the input parameter not necessarily equal it. */
/* 09-Aug-2019  Anand Somaiya                                 Change in condtion to compare STRT Time is less then or equal END Time ( LOG_STRT.UpdateTime <= LOG_END.UpdateTime ) */
/* ============================================================================================================== */
DECLARE
    var_WaitIteration INTEGER DEFAULT 0;
BEGIN
    par_ShortDesc := '%' || par_ShortDesc || '%';
    par_CompletionStatus := (SELECT
        'INCOMPLETE' AS spend_load_status
        FROM dbo.masterrunlog AS log_strt
        WHERE LOWER(database) = LOWER(current_database()) AND LOWER(shortdesc) LIKE LOWER(par_ShortDesc) AND LOWER(addlinfo) = LOWER('Process Started') AND NOT EXISTS (SELECT
            1
            FROM dbo.masterrunlog AS log_end
            WHERE LOWER(log_strt.shortdesc) = LOWER(log_end.shortdesc) AND LOWER(log_strt.database) = LOWER(log_end.database) AND LOWER(log_end.addlinfo) = LOWER('Process Ended') AND log_strt.updatetime <= log_end.updatetime) AND NOT EXISTS (SELECT
            1
            FROM dbo.masterrunlog AS log_old
            WHERE LOWER(log_strt.shortdesc) = LOWER(log_old.shortdesc) AND LOWER(log_strt.database) = LOWER(log_old.database) AND LOWER(log_strt.addlinfo) = LOWER(log_old.addlinfo) AND log_strt.updatetime < log_old.updatetime));

    IF par_CompletionStatus IS NULL THEN
        par_CompletionStatus := 'COMPLETE';
    ELSE
        WHILE (LOWER(par_CompletionStatus) = LOWER('INCOMPLETE') AND var_WaitIteration < 6) LOOP
            IF var_WaitIteration = 5 THEN
                par_CompletionStatus := 'INCOMPLETE';
                RETURN;
            END IF;
            PERFORM aws_sqlserver_ext.waitfor_delay('00:05:00');
            var_WaitIteration := (var_WaitIteration + 1)::INT;
            par_CompletionStatus := (SELECT
                'INCOMPLETE' AS spend_load_status
                FROM dbo.masterrunlog AS log_strt
                WHERE LOWER(database) = LOWER(current_database()) AND LOWER(shortdesc) LIKE LOWER(par_ShortDesc) AND LOWER(addlinfo) = LOWER('Process Started') AND NOT EXISTS (SELECT
                    1
                    FROM dbo.masterrunlog AS log_end
                    WHERE LOWER(log_strt.shortdesc) = LOWER(log_end.shortdesc) AND LOWER(log_strt.database) = LOWER(log_end.database) AND LOWER(log_end.addlinfo) = LOWER('Process Ended') AND log_strt.updatetime <= log_end.updatetime) AND NOT EXISTS (SELECT
                    1
                    FROM dbo.masterrunlog AS log_old
                    WHERE LOWER(log_strt.shortdesc) = LOWER(log_old.shortdesc) AND LOWER(log_strt.database) = LOWER(log_old.database) AND LOWER(log_strt.addlinfo) = LOWER(log_old.addlinfo) AND log_strt.updatetime < log_old.updatetime));
        END LOOP;

        IF par_CompletionStatus IS NULL THEN
            par_CompletionStatus := 'COMPLETE';
        END IF;
    END IF;
END;
$BODY$;
ALTER PROCEDURE dbo.verify_process_completion(character varying, character varying)
    OWNER TO pgadmin;
