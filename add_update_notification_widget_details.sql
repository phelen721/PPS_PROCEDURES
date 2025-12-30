-- PROCEDURE: dbo.add_update_notification_widget_details(text)

-- DROP PROCEDURE IF EXISTS dbo.add_update_notification_widget_details(text);

CREATE OR REPLACE PROCEDURE dbo.add_update_notification_widget_details(
	IN par_notification_payload text)
LANGUAGE 'plpgsql'
AS $BODY$
--Declare Notification_Payload text;
Declare script text;
DECLARE status char varying(30);
BEGIN
/* ============================================================================================================ */
/* Process Name:  dbo.Add_Update_Notification_Widget_Details  */
/* */
/* Author:  Kiran RJ */
/* */
/* Purpose: Add/update notification widget
 */

/* Change Log */
/* */
/* Change Date   Person making change       CR Number         Description of Change */
/* ---------------------------------------------------------------------------------------------------------- */
/* 15-May-2023  		Kiran RJ    					        Initial Development */

/* ======================================================================================================================= */

/*notification_payload:='[
{
"notification_id" :1,
"title" :"a",
"created_by":"ab",
"created_datetime":"2023-01-01 23:59:59.573",
"notification_status":"check",
"comments" :"asdf",
"impacted_objects" :"tab1,tab2"
"assigned_to":"kiran,deepthi",
"updated_by":"kiran"
}
]';*/

drop table if exists dbo.temp_notification_payload;
create table dbo.temp_notification_payload
(notification_id int,
 title text,
 created_by character varying(50),
 created_datetime character varying(50),
 notification_status character varying(20),
 comments text,
 impacted_objects text,
 assigned_to character varying(255),
 updated_by character varying(50)
);

Script:=
'insert into dbo.Temp_Notification_payload
SELECT *
FROM json_populate_recordset(null::dbo.Temp_Notification_payload, ''' || par_notification_payload || ''')';

Execute Script;

/*New records*/

INSERT INTO dbo.notification_widget_details(
	 title, created_by, created_datetime)
	 
	 Select title,created_by,cast(created_datetime as timestamp) from dbo.temp_notification_payload
	 where notification_status='new';
/*creating temptable to normalize assigned to values*/	 
drop table if exists dbo.notification_id_assigned_to_status;
Create table dbo.notification_id_assigned_to_status (Notification_id bigint,assigned_to character varying(50),Notification_status character varying(20));

insert into dbo.notification_id_assigned_to_status
Select nwd.notification_id,unnest(string_to_array(tnp.assigned_to, ',')) as assigned_to,tnp.notification_status 
from dbo.Temp_Notification_payload tnp
inner join dbo.notification_widget_details nwd 
on tnp.title=nwd.title and tnp.created_by=nwd.created_by and CAST(NULLIF(TRIM(tnp.created_datetime),'') as timestamp)=nwd.created_datetime
where tnp.notification_status='new' and tnp.notification_id=0;

insert into dbo.notification_id_assigned_to_status
Select nwd.notification_id,unnest(string_to_array(tnp.assigned_to, ',')) as assigned_to,tnp.notification_status 
from dbo.Temp_Notification_payload tnp
inner join dbo.notification_widget_details nwd 
on tnp.notification_id=nwd.notification_id 
where tnp.notification_status!='new';

/*Load notification_comments will null comments for assigned to*/
INSERT INTO dbo.notification_widget_comments(
	reference_notification_id, notification_status, comments, read_status, assigned_to, last_updated_datetime)
	
Select 
nwd.notification_id as  reference_notification_id,
'open' as notification_status,
NULL as comments,
'unread' as read_status,
NAS.assigned_to as assigned_to,
now() as last_updated_datetime
from dbo.Temp_Notification_payload tnp
inner join dbo.notification_widget_details nwd 
on tnp.title=nwd.title and tnp.created_by=nwd.created_by and CAST(NULLIF(TRIM(tnp.created_datetime),'') as timestamp)=nwd.created_datetime
and lower(tnp.notification_status)='new' and tnp.notification_id=0
inner join dbo.notification_id_assigned_to_status NAS on nwd.notification_id=nas.notification_id;
	 
/* add comments from the creator if any and delete the same,so the same will be captured in audit table*/
INSERT INTO dbo.notification_widget_comments(reference_notification_id, notification_status, comments, read_status, assigned_to, last_updated_datetime)
Select 
nwd.notification_id as  reference_notification_id,
'open' as notification_status,
tnp.comments as comments,
'unread' as read_status,
nwd.created_by as assigned_to,
nwd.created_datetime as last_updated_datetime
from dbo.Temp_Notification_payload tnp
inner join dbo.notification_widget_details nwd 
on tnp.title=nwd.title and tnp.created_by=nwd.created_by and CAST(NULLIF(TRIM(tnp.created_datetime),'') as timestamp)=nwd.created_datetime
and lower(tnp.notification_status)='new' and tnp.notification_id=0
where tnp.comments is not null;

Delete from dbo.notification_widget_comments
Where rcrd_key in (
Select RCRD_Key
from dbo.Temp_Notification_payload tnp
inner join dbo.notification_widget_details nwd 
on tnp.title=nwd.title and tnp.created_by=nwd.created_by and CAST(NULLIF(TRIM(tnp.created_datetime),'') as timestamp)=nwd.created_datetime
and lower(tnp.notification_status)='new' and tnp.notification_id=0
inner join dbo.notification_widget_comments nwc on nwc.reference_notification_id=nwd.notification_id 
where nwc.comments is not null and lower(nwc.assigned_to)=Lower(tnp.created_by));

/*Updates to existing notification*/
Update dbo.notification_widget_details nwd 
SET title=Coalesce(NULLIF(TRIM(tnp.title),''),nwd.title)
from
dbo.Temp_Notification_payload tnp
where
 tnp.notification_id=nwd.notification_id and lower(tnp.notification_status)!='new';

Update dbo.notification_widget_comments nwc
SET notification_status=Coalesce(NULLIF(TRIM(tnp.notification_status),''),nwc.notification_status),comments=tnp.comments,
last_updated_datetime=current_timestamp
from
dbo.Temp_Notification_payload tnp
inner join dbo.notification_widget_details nwd 
on tnp.notification_id=nwd.notification_id and lower(tnp.notification_status)!='new'
where nwc.reference_notification_id=nwd.notification_id
and lower(tnp.updated_by)=lower(nwc.assigned_to) and lower(tnp.notification_status)!='reassign';

Update dbo.notification_widget_comments nwc
Set read_status='unread'
from
dbo.Temp_Notification_payload tnp
inner join dbo.notification_widget_details nwd 
on tnp.notification_id=nwd.notification_id and lower(tnp.notification_status)!='new'
where nwc.reference_notification_id=nwd.notification_id
and lower(tnp.updated_by)!=lower(nwc.assigned_to) and lower(tnp.notification_status) not in ('reassign','closed');

/*reassigning/adding new assignees to an existing notification*/

INSERT INTO dbo.notification_widget_comments(reference_notification_id, notification_status, comments, read_status, assigned_to, last_updated_datetime)
Select 
nwd.notification_id as  reference_notification_id,
 coalesce(tnp.notification_status,nwc.notification_status) as notification_status,
NULL as comments,
CASE WHEN tnp.updated_by=nas.assigned_to THEN 'read'
ELSE
'unread' END as read_status,
nas.assigned_to as assigned_to,
now() as last_updated_datetime
from dbo.Temp_Notification_payload tnp
inner join dbo.notification_widget_details nwd 
on tnp.notification_id=nwd.notification_id --and lower(tnp.notification_status)='reassign'
inner join dbo.notification_id_assigned_to_status nas on nwd.notification_id=nas.notification_id
inner join dbo.notification_widget_comments nwc on nwd.notification_id=nwc.reference_notification_id 
and nwc.last_updated_datetime=
(select max(last_updated_datetime) from dbo.notification_widget_comments 
		 where reference_notification_id =nwc.reference_notification_id) 
where Lower(nas.assigned_to) not in 
(select Lower(assigned_to) from dbo.notification_widget_comments nwc1 where nwc1.reference_notification_id=nwd.notification_id);

/*Update dbo.notification_widget_comments nwc
Set comments=CONCAT ('The notification has be reassigned to ',tnp.assigned_to,' by ',tnp.updated_by),last_updated_datetime=now()
from dbo.Temp_Notification_payload tnp
inner join dbo.notification_widget_details nwd 
on tnp.notification_id=nwd.notification_id and lower(tnp.notification_status)='reassign'
where nwd.notification_id=NWC.reference_notification_id and lower(nwc.assigned_to)=Lower(tnp.updated_by);
*/

				   
/*Update status for all users of the same notification as per the latest status*/
Update dbo.notification_widget_comments nwc 
set notification_status=Coalesce(tnp.notification_status,nwc.notification_status),
comments = CASE WHEN nwc.notification_status='closed' and tnp.notification_status!='closed' then NULL
else nwc.comments END
From dbo.Temp_Notification_payload tnp 
							   where tnp.notification_id=nwc.reference_notification_id and nwc.notification_status!=tnp.notification_status
							   and Lower(tnp.notification_status) != 'reassign' and lower(nwc.assigned_to)!=Lower(tnp.updated_by);

/*Mark ticket as read when one of the assignees has closed the ticket so to that ticket is not displayed in unread count*/
Update dbo.notification_widget_comments nwc set read_status='read' 
From dbo.Temp_Notification_payload tnp 
							   Where tnp.notification_id=nwc.reference_notification_id
and tnp.notification_status='closed' and nwc.read_status='unread';							   
/* Add impacted items for closed tickets*/

DELETE FROM dbo.notification_widget_impacted_objects 
where reference_notification_id in (Select 
tnp.notification_id as  reference_notification_id
from dbo.Temp_Notification_payload tnp
inner join dbo.notification_widget_details nwd on tnp.notification_id=nwd.notification_id 
where tnp.notification_status='review requested');

INSERT INTO dbo.notification_widget_impacted_objects
Select 
tnp.notification_id as  reference_notification_id,tnp.impacted_objects
from dbo.Temp_Notification_payload tnp
inner join dbo.notification_widget_details nwd on tnp.notification_id=nwd.notification_id 
where tnp.notification_status='review requested' ;

  DELETE from dbo.notification_widget_comments
  where rcrd_key in ( Select nwc.rcrd_key
  from dbo.Temp_Notification_payload tnp
  inner join dbo.notification_widget_details nwd on tnp.notification_id=nwd.notification_id 
  inner join dbo.notification_widget_comments nwc on  nwc.reference_notification_id=nwd.notification_id 
  				   and  Lower(nwc.assigned_to) not in 
  				   (select Lower(assigned_to) from dbo.notification_id_assigned_to_status nas 
  					where nas.notification_id=nwd.notification_id));

/*Enable comments for Publication Leads,superusers,mngmt; Title can be updated by update existing notification code*/

Drop table if exists publicationleadcomment;

CREATE TEMP TABLE publicationleadcomment as  Select distinct nas.notification_id,assigned_to from dbo.notification_id_assigned_to_status nas 
inner join dbo.persona_management per on nas.assigned_to=per.user_name and notification_status not like 'Review%' and lower(per.persona)in ('publication_lead','management_leadership','super_user')
 where assigned_to not in (Select Assigned_to from dbo.notification_widget_comments nwc 
						   where nas.notification_id=nwc.reference_notification_id);

INSERT INTO dbo.notification_widget_comments(reference_notification_id, notification_status, comments, read_status, assigned_to, last_updated_datetime)

Select 
tnp.notification_id as  reference_notification_id,
coalesce(tnp.notification_status,nwc.notification_status) as notification_status,
tnp.comments as comments,
'read' as read_status,
 tnp.updated_by as assigned_to,
now() as last_updated_datetime
from dbo.Temp_Notification_payload tnp
inner join dbo.persona_management per on tnp.updated_by=per.user_name and lower(per.persona) in ('publication_lead','management_leadership','super_user')
inner join dbo.notification_widget_comments nwc on tnp.notification_id=nwc.reference_notification_id and nwc.assigned_to!=tnp.updated_by
where tnp.comments is not null;

  DELETE FROM dbo.notification_widget_comments NC
  USING publicationleadcomment PC
  WHERE NC.reference_notification_id = PC.notification_id
    AND NC.assigned_to = PC.assigned_to and NC.notification_status!='closed' and NC.notification_status not like 'review%';
  
DROP table publicationleadcomment;

/*Send for review to the creator of the ticket when the ticket is closed*/

-- INSERT INTO dbo.notification_widget_comments(reference_notification_id, notification_status, comments, read_status, assigned_to, last_updated_datetime)

-- Select 
-- tnp.notification_id as  reference_notification_id,
-- 'review requested' as notification_status,
-- NULL as comments,
-- 'unread' as read_status,
-- nwd.created_by as assigned_to,
-- now() as last_updated_datetime
-- from dbo.Temp_Notification_payload tnp
-- inner join dbo.notification_widget_details nwd on tnp.notification_id=nwd.notification_id 
-- where tnp.notification_status='closed' ;

-- Delete from dbo.notification_widget_comments where lower(notification_status)='closed';

Delete
from dbo.notification_widget_comments NWC
using dbo.Temp_Notification_payload tnp where tnp.notification_id=NWC.reference_notification_id  --and  nwc.notification_status='review requested' and tnp.notification_status='review requested'
  and rcrd_key in ( Select nwc.rcrd_key
  from dbo.Temp_Notification_payload tnp
  inner join dbo.notification_widget_details nwd on tnp.notification_id=nwd.notification_id 
  inner join dbo.notification_widget_comments nwc on  nwc.reference_notification_id=nwd.notification_id 
  				   and  Lower(nwc.assigned_to) not in 
  				   (select Lower(assigned_to) from dbo.notification_id_assigned_to_status nas 
  					where nas.notification_id=nwd.notification_id));

END;
$BODY$;
ALTER PROCEDURE dbo.add_update_notification_widget_details(text)
    OWNER TO pgadmin;
