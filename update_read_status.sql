-- PROCEDURE: dbo.update_read_status(bigint, character varying)

-- DROP PROCEDURE IF EXISTS dbo.update_read_status(bigint, character varying);

CREATE OR REPLACE PROCEDURE dbo.update_read_status(
	IN par_notification_id bigint,
	IN par_assigned_to character varying)
LANGUAGE 'plpgsql'
AS $BODY$
BEGIN
/* ============================================================================================================ */
/* Process Name:  dbo.Notification_Summary  */
/* */
/* Author:  Kiran RJ */
/* */
/* Purpose: This Stored procedure has 2 functionalities 
1. Display Awaiting your action 
2. Display titles for inbox 
based on assigned user.
If the Var_Summary_Type is passed with the value Short, It will display Awaiting your action (top 3 based on last updated date time). If the same is passed with Detailed, It will show all the inbox titles
 */

/* Change Log */
/* */
/* Change Date   Person making change       CR Number         Description of Change */
/* ---------------------------------------------------------------------------------------------------------- */
/* 15-May-2023  		Kiran RJ    					        Initial Development */

/* ======================================================================================================================= */

Update dbo.Notification_Widget_Comments Set Read_Status='read' where reference_notification_id=par_notification_id and Lower(Assigned_to)=Lower(par_assigned_to);

End;
$BODY$;
ALTER PROCEDURE dbo.update_read_status(bigint, character varying)
    OWNER TO pgadmin;
