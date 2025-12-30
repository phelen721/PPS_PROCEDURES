-- PROCEDURE: dbo.notification_read_status_update(bigint, character varying)

-- DROP PROCEDURE IF EXISTS dbo.notification_read_status_update(bigint, character varying);

CREATE OR REPLACE PROCEDURE dbo.notification_read_status_update(
	IN par_notification_id bigint,
	IN par_assigned_to character varying)
LANGUAGE 'plpgsql'
AS $BODY$
BEGIN
/* ============================================================================================================ */
/* Process Name:  dbo.notification_read_status_update  */
/* */
/* Author:  Kiran RJ */
/* */
/* Purpose: Update read status
 */

/* Change Log */
/* */
/* Change Date   Person making change       CR Number         Description of Change */
/* ---------------------------------------------------------------------------------------------------------- */
/* 15-May-2023  		Kiran RJ    					        Initial Development */

/* ======================================================================================================================= */

 Update dbo.notification_widget_comments set read_status='read' 
 where rcrd_key in 
 (select rcrd_key 
  from dbo.notification_widget_comments where reference_notification_id=par_notification_id and assigned_to=Par_assigned_to );
 
 
END;
$BODY$;
ALTER PROCEDURE dbo.notification_read_status_update(bigint, character varying)
    OWNER TO pgadmin;
