-- PROCEDURE: dbo.build_cust_info_tbls(character varying)

-- DROP PROCEDURE IF EXISTS dbo.build_cust_info_tbls(character varying);

CREATE OR REPLACE PROCEDURE dbo.build_cust_info_tbls(
	IN par_inpt_rprtng_prd_strt character varying DEFAULT NULL::character varying)
LANGUAGE 'plpgsql'
AS $BODY$
/* ====================================================================================================================== */
/* Process Name:  BUILD_CUST_INFO_TBLS */
/* */
/* Author:        Balakrishnan Sakthivel */
/* */
/* Purpose:       Get all global HCP and HCO customer information needed for any GHTR */
/* reporting.  It includes general information for the customer AS well */
/* AS state specific information for US customers. */
/* */
/* Process Flow within this module: */
/* Step 1(a) Make data integrity clean-up updates to GCO tables */
/* 1(b) Identify customers that has at-least one spend during the reporting period. */
/* Customers who did not have any kind of spend during the given reporting period are not captured in the target tables */
/* 1(c) Identify the best active primary address for all customers. */
/* For any given customer - the address records with highest priority is chosen, */
/* When multiple address records has highest priority, the one that has maximum end date is chosen */
/* When multiple address records has highest priority and maximum end date, */
/* the one that has maximum address id is chosen */
/* 1(d) Identify customer specialty */
/* 1(e) Identify customer alternate ID */
/* Step 2)   Identify the best active primary affiliation for all non US HCPs */
/* For all non US HCPs the address of the primary HCO affiliation is listed */
/* Step 3(a) Build CUST_GENL_INFO table. */
/* Insert all HCP and HCO customers for countries specified within the */
/* parameter table to the CUST_GENL_INFO table */
/* Step 4(a) Update Missing information */
/* Update the NPPES state license number for customers where Step 1 was not able */
/* to locate an appropriate NPPES state license number to the CUST_GENL_INFO table */
/* If an SLN is not available in NPPES for the state AS same AS address state, */
/* the SLN with the LOWEST (MIN) state license number value is chosen */
/* 4(b) Update Golden Source information */
/* 4(c) Populate customer credential code from GCO_OWNER.GCO_PARTY_CRDNTL_VW (Sprint 14 GTR-423) */
/* Step 5(a) Identify Best State License Number for HCP Customers */
/* 5(b) Build CUST_GENL_INFO table. */
/* For all HCPs captured in CUST_GENL_INFO state specific information is */
/* loaded into CUST_STATE_INFO table */
/* Every HCP will have one record for every state where HCP has an active SLN or */
/* an active address Address during the reporting period */
/* */
/* Change Log */
/* */
/* Change Date   Person making change       CR Number         Description of Change */
/* ------------------------------------------------------------------------------------------------------------------ */
/* 24-Sep-2014   Balakrishnan Sakthivel     CR06738803         Initial Development */
/* 26-Dec-2014   Balakrishnan Sakthivel     CR06776536         Golden Source Information update */
/* 10-Feb-2015   Balakrishnan Sakthivel     CR06799611         Refined selection criteria for alternate id, */
/* Specialty and golden source state license number */
/* 01-Apr-2015   Balakrishnan Sakthivel     CR06822842         Applied additional special character conversion logic to address and name fields */
/* Updated transparency consent source code value FROM  ‘D023’ to ‘D022’ */
/* Log table is updated to new standard table */
/* Tables that contains intermediate calculated values are truncated in the end of the load */
/* Refined selection criteria for customer affiliation */
/* Last active customer affiliation is chosen if all affiliation records were END'ed */
/* before starting of the reporting period */
/* Golden Source Name update logic updated */
/* Included additional columns to contain "original" data, in addition to columns */
/* that contains "cleaned up" in CUST_GENL_INFO table */
/* Extended address selection */
/* To pick the last active address if all address records were END'ed before starting */
/* of the reporting period */
/* To pick best DEL FLAGGED address, when all address records are DEL FLAGGED */
/* 10-Aug-2015   Balakrishnan Sakthivel     		               Added additional customer attributes: CLSFCTN_DESC, SUB_CLSFCTN_DESC, SCND_LAST_NM, */
/* TTL_DESC, ALTRNT_ID_1, ALTRNT_ID_TYP_CD_1, ALTRNT_ID_2, ALTRNT_ID_TYP_CD_2, CNSNT_STRT_DT */
/* Removed the columns ALTRNT_ID */
/* Added Error Handling Logic which writes the error information to the MasterRunLog table */
/* 03-Feb-2016   Clark Wilson					CHG0084124       Modified Step 1(b):  Identify CUSTOMERS WITH SPEND by adding an new select statement */
/* to the existing series of UNIONed selects. This new select add customers to the */
/* DBO.CUST_WITH_SPEND table when they are found in certain Override records even though they */
/* may not have any spend transactions recorded against them. */
/* 30-Mar-2016   Balakrishnan Sakthivel       CHG0098315       Removed the DEL_FLG and Same Effective Start and End Dates restrictions FROM  all tables to allow */
/* capturing of customer information that were previously missing */
/* Changed source for FULL_NM and CUST_FULL_NM for HCOs to be the same AS HCPs */
/* 20-May-2016   Balakrishnan Sakthivel       CHG0758129       Bug fix - Customer with spend module is corrected to capture customer IDs */
/* that are supplied FROM  overrides table regardless of type of override */
/* 1-Sep-2016    Balakrishnan Sakthivel       CHG0981197       Remove the logic for State Reportability code */
/* Change the State License Effective Start Date to be the State License Issue Date. */
/* The issue date should be sourced FROM  the state board source data captured by Veeva. */
/* Added new columns ALTRNT_ID_3, ALTRNT_ID_TYP_CD_3, ALTRNT_ID_4, ALTRNT_ID_TYP_CD_4 */
/* ALTRNT_ID_5, ALTRNT_ID_TYP_CD_5 in CUST_GENL_INFO table */
/* 1-Nov-2017	   Chandresh Chauhan			CHG1170906		 Consolidated Customer Release 3.5 */
/* Added mapping for the new field AFLTD_HCO_CUST_ID */
/* Added precedence logic to confirm successful completion of ETL jobs before */
/* running this procedure */
/* 17-Nov-2017   Hanika Singh					CHG1170906		 Modified Step 2:  Added affiliated HCOs to CUST_WITH_SPEND table */
/* even though they may not have any spend transactions recorded against them. */
/* 07-Jan-2018   	Chandresh Chauhan			CHG1355726       3 additional fields: Affiliation 1,2 & 3 added to dbo.CUST_GENL_INFO table */
/* 07-OCT-2019	Nishith Raval				Sprint12(GTR-1478) GCO Technical Change for SLN/NPI feed (Impact assessment action) */
/* 16-Dec-2019	Chandresh Chauhan			CHG1527555		 Populate customer credential code from GCO_OWNER.GCO_PARTY_CRDNTL_VW */
/* (Sprint 14 GTR-423) */
/* 13-Jul-2020     Chandresh Chauhan			CHG1614812		 Add field CNTY_NM in CGI Sprint 6 2020(GTR-2724) */
/* 13-Oct-2020     Chandresh Chauhan			CHG1658100		 Modified GCO_OWNER Views from _VW to _GT_VW Sprint 9 2020 (GTR-3067) */
/* 15-01-2021		Anand Somaiya				CHG1701407		 Removed ACT_OWNER.ACT_PRF_MTG_OR_PRGRM_VAL_EVNT from Step 1(b) as it has no */
/* records for long time.(Jan21-Rel4.2.2- Off Cycle Release) */
/* 11-05-2021		Anand Somaiya				CHG1749829		 Updated USOP -RCP_PRI_TYP for given CLSFCTN_CD (GTR-2840 Sprint 4 2021) */
/* 12-07-2021		Chandresh Chauhan			CHG1776118		 Updated USOP -RCP_PRI_TYP for given CLSFCTN_CD (GTR-3632 Sprint 6 2021) */
/* 17-01-2022		Pratik Muliya				CHG1856600		 Updated RCP_SPCLTY from COALESCE(SSX.NPPES_CD, NPI.PRVDR_PRI_TXNMY_CD) */
/* to COALESCE(NPI.PRVDR_PRI_TXNMY_CD, SSX.NPPES_CD) (GTR-4017 Sprint 1 2022) */
/* ====================================================================================================================== */
DECLARE
    var_GENL_ROW_COUNT_BEFORE_LOAD NUMERIC(10, 0);
    var_GENL_ROW_COUNT_AFTER_LOAD NUMERIC(10, 0);
    var_STATE_ROW_COUNT_BEFORE_LOAD NUMERIC(10, 0);
    var_STATE_ROW_COUNT_AFTER_LOAD NUMERIC(10, 0);
    var_LOAD_STATUS VARCHAR(50);
    var_LOAD_STATUS_2 VARCHAR(50);
    var_LOAD_STATUS_3 VARCHAR(50);
    error_catch$ERROR_NUMBER TEXT;
    error_catch$ERROR_SEVERITY TEXT;
    error_catch$ERROR_STATE TEXT;
    error_catch$ERROR_LINE TEXT;
    error_catch$ERROR_PROCEDURE TEXT;
    error_catch$ERROR_MESSAGE TEXT;
BEGIN
    /*
    [7807 - Severity CRITICAL - PostgreSQL does not support explicit transaction management commands such as BEGIN TRAN, SAVE TRAN in functions. Convert your source code manually.]
    BEGIN TRANSACTION
    */
    var_GENL_ROW_COUNT_BEFORE_LOAD := NULL;
    var_GENL_ROW_COUNT_AFTER_LOAD := NULL;
    var_STATE_ROW_COUNT_BEFORE_LOAD := NULL;
    var_STATE_ROW_COUNT_AFTER_LOAD := NULL;
    var_LOAD_STATUS := NULL;
    var_LOAD_STATUS_2 := NULL;
    var_LOAD_STATUS_3 := NULL;
    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES (NULL, 'Customer Load', NULL, clock_timestamp(), current_database(), 'Process Started', 'dbo.build_cust_info_tbls', cast(NULL as integer), 'REPLACE');
    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES (NULL, 'Customer Load', NULL, clock_timestamp(), current_database(), 'Check Customer/Spend/Material ETL Completion', 'dbo.build_cust_info_tbls', cast(NULL as integer), 'REPLACE');
    --CALL dbo.verify_process_completion('Load Customer Datamart Tables', var_LOAD_STATUS);
    --CALL dbo.verify_process_completion('Load Spend Datamart Tables', var_LOAD_STATUS_2);
    --CALL dbo.verify_process_completion('Load Material Datamart Tables', var_LOAD_STATUS_3);
	RAISE Notice '%', 'Test-1';
    
	
	var_LOAD_STATUS := 'COMPLETE';
	var_LOAD_STATUS_2 := 'COMPLETE';
	var_LOAD_STATUS_3 := 'COMPLETE';

    IF var_LOAD_STATUS = 'COMPLETE' AND var_LOAD_STATUS_2 = 'COMPLETE' AND var_LOAD_STATUS_3 = 'COMPLETE' THEN
        /* ====================================================================================================================== */
        /* Step 1(a):  Make data integrity clean-up updates to GCO tables */
        /* In order to move past certain problems with invalid data in Customer ODS tables, this section */
        /* will perform updates to our copy of these tables to allow our select criteria below to select an */
        /* appropriate record. */
        /* ====================================================================================================================== */
        BEGIN
            /*
            [7807 - Severity CRITICAL - PostgreSQL does not support explicit transaction management commands such as BEGIN TRAN, SAVE TRAN in functions. Convert your source code manually.]
            BEGIN TRANSACTION
            */
            INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            VALUES (NULL, 'Customer Load', NULL, clock_timestamp(), current_database(), 'Customer/Spend/Material ETL Completion Confirmed', 'dbo.build_cust_info_tbls', cast(NULL as integer), 'REPLACE');
            SELECT
                COUNT(cust_id)
                INTO var_GENL_ROW_COUNT_BEFORE_LOAD
                FROM dbo.cust_genl_info;
            INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            VALUES (NULL, 'Customer Load', 'CUST_GENL_INFO', clock_timestamp(), current_database(), 'Number of records before load', 'dbo.build_cust_info_tbls', CAST (var_GENL_ROW_COUNT_BEFORE_LOAD AS INTEGER), 'REPLACE');
            SELECT
                COUNT(cust_id)
                INTO var_STATE_ROW_COUNT_BEFORE_LOAD
                FROM dbo.cust_state_info;
            INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            VALUES (NULL, 'Customer Load', 'CUST_STATE_INFO', clock_timestamp(), current_database(), 'Number of records before load', 'dbo.build_cust_info_tbls', CAST (var_STATE_ROW_COUNT_BEFORE_LOAD AS INTEGER), 'REPLACE');
            /* ====================================================================================================================== */
            /* Step 1(b):  Identify CUSTOMERS WITH SPEND */
            /* ====================================================================================================================== */
            
			RAISE Notice '%', 'Test-2';
			
			
			TRUNCATE TABLE dbo.cust_with_spend;
            INSERT INTO dbo.cust_with_spend
			SELECT
				gpxv_1.cust_id, gpxv_1.party_rcrd_typ_cd
			FROM act_owner.act_cust_othr_evnt AS coe_in
			INNER JOIN gco_owner.gco_party_xref_gt_vw AS gpxv_1
				ON gpxv_1.orgnl_cust_id = coe_in.cust_id
			UNION
			SELECT
				gpxv_2.cust_id, gpxv_2.party_rcrd_typ_cd
			FROM act_owner.act_cust_othr_val_evnt AS cove_in
			INNER JOIN gco_owner.gco_party_xref_gt_vw AS gpxv_2
				ON gpxv_2.orgnl_cust_id = cove_in.cust_id
			UNION
			SELECT
				gpxv_3.cust_id, gpxv_3.party_rcrd_typ_cd
			FROM act_owner.act_cust_cntct_evnt AS cce_in
			INNER JOIN gco_owner.gco_party_xref_gt_vw AS gpxv_3
				ON gpxv_3.orgnl_cust_id = cce_in.cust_id
			UNION
			SELECT
				gpxv_4.cust_id, gpxv_4.party_rcrd_typ_cd
			FROM act_owner.act_prfsnl_mtg_or_prgrm_evnt AS apmpe_in
			INNER JOIN gco_owner.gco_party_xref_gt_vw AS gpxv_4
				ON gpxv_4.orgnl_cust_id = apmpe_in.cust_id
			UNION
			SELECT DISTINCT
				gpxv_6.cust_id, gpxv_6.party_rcrd_typ_cd
			FROM dbo.rpt_overrides AS ro
			INNER JOIN gco_owner.gco_party_xref_gt_vw AS gpxv_6
				ON gpxv_6.orgnl_cust_id = ro.char_col_val;
			
			RAISE Notice '%', 'Test-3';
			
			
			/* ================================================ */
            /* Step 1(c):  Identify the best active primary address for all customers. */
            /* For any given customer - the address records with highest priority is chosen, */
            /* When multiple address records has highest priority, the one that has maximum end date is chosen */
            /* When multiple address records has highest priority and maximum end date, */
            /* address record that has maximum load timestamp is chosen. */
            /* When multiple address records has highest priority, maximum end date and maximum load timestamp */
            /* the one that has maximum address id is chosen */
            /* ====================================================================================================================== */
            
			TRUNCATE TABLE dbo.best_cust_adrs;
			INSERT INTO dbo.best_cust_adrs
			SELECT
				ppa4.cust_id, ppa4.party_rcrd_typ_cd, COALESCE(ppa4.priority_rank_nbr, 9999) AS frst_rnk, ppa4.efctv_end_dt AS ltst_end_dt, MAX(ppa4.adrs_id) AS max_adrs_id
			FROM (
				SELECT
					ppa2.cust_id, ppa2.party_rcrd_typ_cd, COALESCE(ppa2.priority_rank_nbr, 9999) AS frst_rnk, MAX(ppa2.efctv_end_dt) AS ltst_end_dt
				FROM (
					SELECT
						gppa.cust_id, gppa.party_rcrd_typ_cd, MIN(COALESCE(gppa.priority_rank_nbr, 9999)) AS frst_rnk
					FROM gco_owner.gco_party_physcl_adrs_gt_vw AS gppa
					WHERE (EXISTS (
						SELECT 1
						FROM dbo.cust_with_spend AS cws
						WHERE cws.cust_id = gppa.cust_id AND cws.cust_typ_cd = gppa.party_rcrd_typ_cd
					) OR gppa.adrs_cntry_cd <> 'US')
					GROUP BY gppa.cust_id, gppa.party_rcrd_typ_cd
				) AS ppa
				INNER JOIN gco_owner.gco_party_physcl_adrs_gt_vw AS ppa2
					ON ppa2.cust_id = ppa.cust_id AND COALESCE(ppa2.priority_rank_nbr, 9999) = ppa.frst_rnk
				GROUP BY ppa2.cust_id, ppa2.party_rcrd_typ_cd, ppa2.priority_rank_nbr
			) AS ppa3
			INNER JOIN gco_owner.gco_party_physcl_adrs_gt_vw AS ppa4
				ON ppa4.cust_id = ppa3.cust_id AND COALESCE(ppa4.priority_rank_nbr, 9999) = ppa3.frst_rnk AND ppa4.efctv_end_dt = ppa3.ltst_end_dt
			GROUP BY ppa4.cust_id, ppa4.party_rcrd_typ_cd, ppa4.priority_rank_nbr, ppa4.efctv_end_dt;
			
			/* ====================================================================================================================== */
			/* Step 1(d): Identify the best specialty for all customers. */
			/* For any given customer - specialty with priority '1' is chosen, */
			/* When multiple specialty records have priority '1', the one with the maximum end date is chosen */
			/* When multiple specialty records have priority '1' and the same maximum end date, */
			/* the one with the maximum ODS_LD_TMSTMP is chosen */
			/* ====================================================================================================================== */
			TRUNCATE TABLE dbo.best_cust_spclty;
			INSERT INTO dbo.best_cust_spclty
			SELECT
				ps5.cust_id, ps5.party_rcrd_typ_cd, ps5.spclty_cd, ps5.efctv_end_dt AS ltst_efctv_end_dt, ps5.ods_ld_tmstmp AS ltst_ods_ld_tmstmp
			FROM (
				SELECT
					ps3.cust_id, ps3.party_rcrd_typ_cd, ps3.efctv_end_dt AS ltst_efctv_end_dt, MAX(ps3.ods_ld_tmstmp) AS ltst_ods_ld_tmstmp
				FROM (
					SELECT
						cust_id, party_rcrd_typ_cd, MAX(efctv_end_dt) AS ltst_efctv_end_dt
					FROM gco_owner.gco_party_spclty_gt_vw AS ps
					WHERE COALESCE(priority_rank_nbr, '1') = '1' AND spclty_typ_cd = 'LILLY' AND EXISTS (
						SELECT 1
						FROM dbo.cust_with_spend AS cws
						WHERE cws.cust_id = ps.cust_id AND cws.cust_typ_cd = ps.party_rcrd_typ_cd
					)
					GROUP BY ps.cust_id, ps.party_rcrd_typ_cd
				) AS ps2
				INNER JOIN gco_owner.gco_party_spclty_gt_vw AS ps3
					ON ps3.cust_id = ps2.cust_id AND ps3.efctv_end_dt = ps2.ltst_efctv_end_dt AND COALESCE(ps3.priority_rank_nbr, '1') = '1' AND ps3.spclty_typ_cd = 'LILLY'
				GROUP BY ps3.cust_id, ps3.party_rcrd_typ_cd, ps3.efctv_end_dt
			) AS ps4
			INNER JOIN gco_owner.gco_party_spclty_gt_vw AS ps5
				ON ps5.cust_id = ps4.cust_id AND ps5.efctv_end_dt = ps4.ltst_efctv_end_dt AND ps5.ods_ld_tmstmp = ps4.ltst_ods_ld_tmstmp AND COALESCE(ps5.priority_rank_nbr, '1') = '1' AND ps5.spclty_typ_cd = 'LILLY';
			
			RAISE Notice '%', 'Test-4';
			
			
			/* ====================================================================================================================== */
			/* Step 1(e): Identify the best alternate ID for customers. */
			/* When multiple active alternate ID records are available for a customer, one that has the maximum end date is chosen */
			/* When multiple alternate ID records are available for a customer, and have the same maximum end date, */
			/* the one with the maximum ODS_LD_TMSTMP is chosen */
			/* ====================================================================================================================== */
			TRUNCATE TABLE dbo.best_cust_altrnt_id;
			INSERT INTO dbo.best_cust_altrnt_id
			SELECT
				pai5.cust_id, pai5.party_rcrd_typ_cd, pai5.altrnt_id_typ_cd, pai5.altrnt_id, pai5.efctv_end_dt AS ltst_efctv_end_dt, pai5.ods_ld_tmstmp AS ltst_ods_ld_tmstmp
			FROM (
				SELECT
					pai3.cust_id, pai3.party_rcrd_typ_cd, pai3.altrnt_id_typ_cd, pai3.efctv_end_dt AS ltst_efctv_end_dt, MAX(pai3.ods_ld_tmstmp) AS ltst_ods_ld_tmstmp
				FROM (
					SELECT
						pai.cust_id, pai.party_rcrd_typ_cd, pai.altrnt_id_typ_cd, MAX(pai.efctv_end_dt) AS ltst_efctv_end_dt
					FROM gco_owner.gco_party_altrnt_id_gt_vw AS pai
					WHERE COALESCE(pai.altrnt_id, '-') <> '-' AND COALESCE(pai.efctv_end_dt, clock_timestamp()) >= CAST (par_INPT_RPRTNG_PRD_STRT AS DATE) AND EXISTS (
						SELECT 1
						FROM dbo.cust_with_spend AS cws
						WHERE cws.cust_id = pai.cust_id AND cws.cust_typ_cd = pai.party_rcrd_typ_cd
					)
					GROUP BY pai.cust_id, pai.party_rcrd_typ_cd, pai.altrnt_id_typ_cd
				) AS pai2
				INNER JOIN gco_owner.gco_party_altrnt_id_gt_vw AS pai3
					ON pai3.cust_id = pai2.cust_id AND pai3.altrnt_id_typ_cd = pai2.altrnt_id_typ_cd AND pai3.efctv_end_dt = pai2.ltst_efctv_end_dt AND COALESCE(pai3.altrnt_id, '-') <> '-' AND COALESCE(pai3.efctv_end_dt, clock_timestamp()) >= CAST (par_INPT_RPRTNG_PRD_STRT AS DATE)
				GROUP BY pai3.cust_id, pai3.party_rcrd_typ_cd, pai3.altrnt_id_typ_cd, pai3.efctv_end_dt
			) AS pai4
			INNER JOIN gco_owner.gco_party_altrnt_id_gt_vw AS pai5
				ON pai5.cust_id = pai4.cust_id AND pai5.altrnt_id_typ_cd = pai4.altrnt_id_typ_cd AND pai5.efctv_end_dt = pai4.ltst_efctv_end_dt AND pai5.ods_ld_tmstmp = pai4.ltst_ods_ld_tmstmp AND COALESCE(pai5.altrnt_id, '-') <> '-' AND COALESCE(pai5.efctv_end_dt, clock_timestamp()) >= CAST (par_INPT_RPRTNG_PRD_STRT AS DATE);
			
			RAISE Notice '%', 'Test-5';
			
			
			/* ====================================================================================================================== */
            /* Step 2:  Identify the best active primary affiliation for all non US HCPs */
            /* For all non US HCPs the address of the primary HCO affiliation is listed */
            /* When multiple priority 1 affiliation records are present for a customer, */
            /* the one that has maximum end date is chosen */
            /* When multiple affiliation records has priority 1 and maximum end date, */
            /* the one that has maximum load timestamp among those is chosen. */
            /* When multiple affiliation records has priority 1 and maximum end date, and maximum load timestamp */
            /* the one that has maximum affiliation id is chosen */
            /* ====================================================================================================================== */
            
			TRUNCATE TABLE dbo.best_cust_afltn;
			INSERT INTO dbo.best_cust_afltn
			SELECT
				pa6.afltn_cust_id, pa6.afltn_party_rcrd_typ_cd, pa6.cust_id, pa6.party_rcrd_typ_cd, pa6.efctv_end_dt AS ltst_efctv_end_dt, pa6.ods_ld_tmstmp AS ltst_ods_ld_tmstmp, pa6.gco_party_afltn_id AS max_afltn_id
			FROM (
				SELECT
					pa4.afltn_cust_id, pa4.afltn_party_rcrd_typ_cd, COALESCE(pa4.priority_rank_nbr, 9999) AS frst_rnk, pa4.efctv_end_dt AS ltst_end_dt, MAX(pa4.gco_party_afltn_id) AS max_afltn_id
				FROM (
					SELECT
						pa2.afltn_cust_id, pa2.afltn_party_rcrd_typ_cd, COALESCE(pa2.priority_rank_nbr, 9999) AS frst_rnk, MAX(pa2.efctv_end_dt) AS ltst_end_dt
					FROM (
						SELECT
							pa.afltn_cust_id, pa.afltn_party_rcrd_typ_cd, MIN(COALESCE(pa.priority_rank_nbr, 9999)) AS frst_rnk
						FROM gco_owner.gco_party_afltn_gt_vw AS pa
						WHERE pa.rltnshp_typ_cd = 'PCAF' AND EXISTS (
							SELECT 1
							FROM dbo.cust_with_spend AS cws
							WHERE cws.cust_id = pa.afltn_cust_id AND cws.cust_typ_cd = pa.afltn_party_rcrd_typ_cd
						)
						GROUP BY pa.afltn_cust_id, pa.afltn_party_rcrd_typ_cd
					) AS pa1
					INNER JOIN gco_owner.gco_party_afltn_gt_vw AS pa2
						ON pa2.afltn_cust_id = pa1.afltn_cust_id AND pa2.afltn_party_rcrd_typ_cd = pa1.afltn_party_rcrd_typ_cd AND COALESCE(pa2.priority_rank_nbr, 9999) = pa1.frst_rnk AND pa2.rltnshp_typ_cd = 'PCAF'
					GROUP BY pa2.afltn_cust_id, pa2.afltn_party_rcrd_typ_cd, pa2.priority_rank_nbr
				) AS pa3
				INNER JOIN gco_owner.gco_party_afltn_gt_vw AS pa4
					ON pa4.afltn_cust_id = pa3.afltn_cust_id AND pa4.afltn_party_rcrd_typ_cd = pa3.afltn_party_rcrd_typ_cd AND COALESCE(pa4.priority_rank_nbr, 9999) = pa3.frst_rnk AND pa4.efctv_end_dt = pa3.ltst_end_dt AND pa4.rltnshp_typ_cd = 'PCAF'
				GROUP BY pa4.afltn_cust_id, pa4.afltn_party_rcrd_typ_cd, pa4.priority_rank_nbr, pa4.efctv_end_dt
			) AS pa5
			INNER JOIN gco_owner.gco_party_afltn_gt_vw AS pa6
				ON pa6.afltn_cust_id = pa5.afltn_cust_id AND pa6.afltn_party_rcrd_typ_cd = pa5.afltn_party_rcrd_typ_cd AND pa6.efctv_end_dt = pa5.ltst_end_dt AND pa6.gco_party_afltn_id = pa5.max_afltn_id AND pa6.rltnshp_typ_cd = 'PCAF';
			
			INSERT INTO dbo.cust_with_spend
			SELECT DISTINCT
				bca.cust_id, bca.party_rcrd_typ_cd
			FROM dbo.best_cust_afltn AS bca
			WHERE NOT EXISTS (
				SELECT 1
				FROM dbo.cust_with_spend AS cws
				WHERE cws.cust_id = bca.cust_id AND cws.cust_typ_cd = bca.party_rcrd_typ_cd
			);
			
			/* ====================================================================================================================== */
			/* Start --> Code Changes for GTR-105 */
			/* Best Table to update newly added column(AFLTD_CUST_ID_1,AFLTD_CUST_ID_2 & AFLTD_CUST_ID_3) of CUST_GENL_INFO */
			/* ====================================================================================================================== */
			TRUNCATE TABLE dbo.best_custafltn;
			INSERT INTO dbo.best_custafltn
			SELECT
				pae4.afltn_cust_id, pae4.afltn_party_rcrd_typ_cd, pae4.rltnshp_sts_cd, pae4.rltnshp_typ_cd, COALESCE(pae4.priority_rank_nbr, 9999) AS frst_rnk, pae4.efctv_start_dt AS ltst_strt_dt, MAX(pae4.gco_party_afltn_id) AS max_afltn_id
			FROM (
				SELECT
					pae2.afltn_cust_id, pae2.afltn_party_rcrd_typ_cd, pae2.rltnshp_sts_cd, pae2.rltnshp_typ_cd, COALESCE(pae2.priority_rank_nbr, 9999) AS frst_rnk, MAX(pae2.efctv_start_dt) AS ltst_strt_dt
				FROM (
					SELECT
						pae.afltn_cust_id, pae.afltn_party_rcrd_typ_cd, pae.rltnshp_sts_cd, pae.rltnshp_typ_cd, MIN(COALESCE(pae.priority_rank_nbr, 9999)) AS frst_rnk
					FROM gco_owner.gco_party_afltn_gt_vw AS pae
					WHERE pae.rltnshp_sts_cd = 'ACTV' AND pae.afltn_party_rcrd_typ_cd = 'HCP' AND (pae.rltnshp_typ_cd = '7356' OR pae.rltnshp_typ_cd = 'PCAF') AND EXISTS (
						SELECT 1
						FROM dbo.cust_with_spend AS cws
						WHERE cws.cust_id = pae.afltn_cust_id AND cws.cust_typ_cd = pae.afltn_party_rcrd_typ_cd
					)
					GROUP BY pae.afltn_cust_id, pae.afltn_party_rcrd_typ_cd, pae.rltnshp_sts_cd, pae.rltnshp_typ_cd
				) AS pae1
				INNER JOIN gco_owner.gco_party_afltn_gt_vw AS pae2
					ON pae2.afltn_cust_id = pae1.afltn_cust_id AND pae2.afltn_party_rcrd_typ_cd = pae1.afltn_party_rcrd_typ_cd AND COALESCE(pae2.priority_rank_nbr, 9999) = pae1.frst_rnk AND pae2.rltnshp_sts_cd = pae1.rltnshp_sts_cd AND pae2.rltnshp_typ_cd = pae1.rltnshp_typ_cd
				GROUP BY pae2.afltn_cust_id, pae2.afltn_party_rcrd_typ_cd, pae2.rltnshp_sts_cd, pae2.rltnshp_typ_cd, pae2.priority_rank_nbr
			) AS pae3
			INNER JOIN gco_owner.gco_party_afltn_gt_vw AS pae4
				ON pae4.afltn_cust_id = pae3.afltn_cust_id AND pae4.afltn_party_rcrd_typ_cd = pae3.afltn_party_rcrd_typ_cd AND COALESCE(pae4.priority_rank_nbr, 9999) = pae3.frst_rnk AND pae4.rltnshp_sts_cd = pae3.rltnshp_sts_cd AND pae4.rltnshp_typ_cd = pae3.rltnshp_typ_cd AND pae4.efctv_start_dt = pae3.ltst_strt_dt
			GROUP BY pae4.afltn_cust_id, pae4.afltn_party_rcrd_typ_cd, pae4.rltnshp_sts_cd, pae4.rltnshp_typ_cd, pae4.priority_rank_nbr, pae4.efctv_start_dt;
			
			RAISE Notice '%', 'Test-6';
			
			
            /* ====================================================================================================================== */
            /* End --> Code Changes for GTR-105 */
            /* ====================================================================================================================== */
            /* ====================================================================================================================== */
            /* Step 3:  Build CUST_GENL_INFO Table */
            /* */
            /* Get all the basic information for the customer FROM  Customer ODS. */
            /* NPPES fields will be pulled FROM  the NPI_CUSTOMER_INFO and NPI_PRVDR_LIC_INFO */
            /* tables which we build periodically FROM  a download file FROM  the NPPES website. */
            /* */
            /* Special Rules/Considerations: */
            /* 1)    If the NPI FROM  Cust ODS not found in NPPES, it will fail validation anyway so leave it null */
            /* 2)    If Lilly specialty code is not mapped to a NPPES specialty code then use primary taxonomy code in NPPES data */
            /* 3)    Special characters and literals are removed FROM  some fields to meet Open Payments reporting constraints. */
            /* 4)    Lilly Specialty and NPI number should be selected based on value with current or future end date */
            /* 5)    NPPES SLN whose state code is same AS the state code of the chosen address in the Customer GENL INFO table is chosen. */
            /* If an SLN is not available in NPPES for this state, the SLN with the LOWEST (MIN) state license number value is chosen */
            /* 6)    In order to permit customers with no valid address to be included in the result, an extra default entry called '99' */
            /* has been added to the CUST_CNTRY_PRFRD_IDS parameter table. This will allow the inner join to the reported country to work for */
            /* all customers, even those which do not have a valid address */
            /* 7)    Records which contain equal start and end dates will be dropped AS soft deleted records */
            /* 8)    NPPES license and Name details will be updated FROM  Golden Source Data */
            /* 9)    NPI number must be listed in ALTRNT_ID_TYP_CD_1 column in CUST_CNTRY_PRFRD_IDS table to facilitate */
            /* the population of NPI Number for US Customers */
            /* ====================================================================================================================== */
            
			TRUNCATE TABLE dbo.cust_genl_info;
			/*
			[7610 - Severity CRITICAL - AWS SCT can't convert unsupported DDL statements. Convert your source code manually.]
			ALTER INDEX ALL ON DBO.CUST_GENL_INFO DISABLE
			*/
			INSERT INTO dbo.cust_genl_info (cust_id, clsfctn_cd, clsfctn_desc, sub_clsfctn_cd, sub_clsfctn_desc, cust_full_nm, full_nm, hcp_frst_nm, first_nm, hcp_mdl_nm, mdl_nm, hcp_lst_nm, last_nm, scnd_last_nm, hcp_sfx, sfx_nm, ttl_cd, ttl_desc, adrs_ln_1, line_1_adrs_txt, adrs_ln_2, line_2_adrs_txt, adrs_city, city_nm, adrs_st_cd, st_cd, adrs_pstl_cd, pstl_cd, adrs_cntry, adrs_cntry_cd, cntry_cd, adrs_prov, adrs_intl_pstl_cd, rcp_pri_typ, rcp_npi_nbr, rcp_spclty, rcp_spclty_desc, lly_spclty_cd, lly_spclty_desc, nppes_st_lic_nbr, cms_st_lic_nbr, nppes_frst_nm, cms_first_nm, nppes_mdl_nm, cms_mdl_nm, nppes_lst_nm, cms_last_nm, rcrd_typ_cd, altrnt_id_1, altrnt_id_typ_cd_1, altrnt_id_2, altrnt_id_typ_cd_2, slf_incrp_cd, trnsp_cnsnt_sts, cnsnt_strt_dt, altrnt_id_3, altrnt_id_typ_cd_3, altrnt_id_4, altrnt_id_typ_cd_4, altrnt_id_5, altrnt_id_typ_cd_5, afltd_hco_cust_id, cnty_nm)
			SELECT DISTINCT
				p.cust_id, p.clsfctn_cd, gc.clsfctn_desc, p.sub_clsfctn_cd, gsc.sub_clsfctn_desc, p.full_nm AS cust_full_name, p.full_nm AS full_nm, p.first_nm AS hcp_frst_nm, p.first_nm,
				LEFT(LTRIM(RTRIM(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(p.mdl_nm, ';', ''), '`', ''), '*', ''), 'N/A', ''), '_', ''), '''', ' '), '-', ' '), '.', ''), ',', ''), '(', ' '), ')', ' '), '/', ' '), 'Pager #', ''))), 50) AS hcp_mdl_nm, 
				LTRIM(RTRIM(p.mdl_nm)) AS mdl_nm, p.last_nm AS hcp_lst_nm, p.last_nm, p.scnd_last_nm, 
				LEFT(LTRIM(RTRIM(REPLACE(p.sfx_nm, '.', ''))), 50) AS hcp_sfx, LTRIM(RTRIM(p.sfx_nm)) AS sfx_nm, p.title_cd AS ttl_cd, gt.title_desc AS ttl_desc, 
				LEFT(LTRIM(RTRIM(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(ppa.line_1_adrs_txt, '_', ' '), '@', ' AT '), '#', ' NBR '), '-', ''), '*', ''), '+', ' AND '), '&', ' AND '), '!', ' '), '$', ''), ';', ' '), ':', ' '), '`', ' '), ' 1/2', ' '), '/', ' '), '(', ''), ')', ''))), 50) AS adrs_ln_1, 
				LTRIM(RTRIM(ppa.line_1_adrs_txt)) AS line_1_adrs_txt, 
				LEFT(LTRIM(RTRIM(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(ppa.line_2_adrs_txt, '_', ' '), '@', ' AT '), '#', ' NBR '), '-', ''), '*', ''), '+', ' AND '), '&', ' AND '), '!', ' '), '$', ''), ';', ' '), ':', ' '), '`', ' '), ' 1/2', ' '), '/', ' '), '(', ''), ')', ''))), 50) AS adrs_ln_2, 
				LTRIM(RTRIM(ppa.line_2_adrs_txt)) AS line_2_adrs_txt, LEFT(LTRIM(RTRIM(REPLACE(REPLACE(REPLACE(REPLACE(ppa.city_nm, '''', ' '), '.', ' '), ',', ' '), '-', ' '))), 40) AS adrs_city, 
				LTRIM(RTRIM(ppa.city_nm)) AS city_nm,
				CASE
					WHEN ppa.adrs_cntry_cd = 'US' THEN ppa.st_cd
					ELSE NULL
				END AS adrs_st_cd, ppa.st_cd,
				CASE
					WHEN ppa.adrs_cntry_cd = 'US' THEN LEFT(LTRIM(RTRIM(REPLACE(ppa.pstl_cd, ' ', ''))), 32)
					ELSE NULL
				END AS adrs_pstl_cd, LTRIM(RTRIM(ppa.pstl_cd)) AS pstl_cd, ppa.adrs_cntry_cd AS adrs_cntry, ppa.adrs_cntry_cd, p.cntry_cd,
				CASE
					WHEN ppa.adrs_cntry_cd = 'US' THEN NULL
					ELSE ppa.st_cd
				END AS adrs_prov,
				CASE
					WHEN ppa.adrs_cntry_cd = 'US' THEN NULL
					ELSE LEFT(LTRIM(RTRIM(REPLACE(ppa.pstl_cd, ' ', ''))), 32)
				END AS adrs_intl_pstl_cd,
				CASE
					WHEN p.clsfctn_cd IN ('MD', 'RES') THEN '1'
					WHEN p.clsfctn_cd = 'DO' THEN '2'
					WHEN p.clsfctn_cd IN ('DDS', 'DMD', 'DEN') THEN '3'
					WHEN p.clsfctn_cd = 'DPM' THEN '4'
					WHEN p.clsfctn_cd = 'OD' THEN '5'
					WHEN p.clsfctn_cd = 'DC' THEN '6'
					WHEN p.clsfctn_cd IN ('U', 'PHA', 'OS', 'PA') THEN '101'
					WHEN p.clsfctn_cd IN ('NRP', 'FP', 'FNP', 'ARNP', 'NP') THEN '102'
					WHEN p.clsfctn_cd = 'CNS' THEN '103'
					WHEN p.clsfctn_cd IN ('CNA', 'AA') THEN '104'
					WHEN p.clsfctn_cd = 'CNM' THEN '105'
					ELSE NULL
				END AS rcp_pri_typ, npi.npi_nbr AS rcp_npi_nbr, COALESCE(npi.prvdr_pri_txnmy_cd, ssx.nppes_cd) AS rcp_spclty, NULL AS rcp_spclty_desc, ps.spclty_cd AS lly_spclty_cd, s.spclty_desc AS lly_spclty_desc, npi_sln.st_lic_nmbr AS nppes_st_lic_nbr, npi_sln.st_lic_nmbr AS cms_st_lic_nbr, npi.prvdr_frst_nm AS nppes_frst_nm, npi.prvdr_frst_nm AS cms_first_nm, LEFT(LTRIM(RTRIM(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(npi.prvdr_mdl_nm, ';', ''), '`', ''), '*', ''), 'N/A', ''), '_', ''), '''', ' '), '-', ' '), '.', ''), ',', ''), '(', ' '), ')', ' '), '/', ' '), 'Pager #', ''))), 50) AS nppes_mdl_nm, LTRIM(RTRIM(npi.prvdr_mdl_nm)) AS cms_mdl_nm, npi.prvdr_lst_nm AS nppes_lst_nm, npi.prvdr_lst_nm AS cms_last_nm, p.party_rcrd_typ_cd AS rcrd_typ_cd, best_alt_id1.altrnt_id AS altrnt_id_1, best_alt_id1.altrnt_id_typ_cd AS altrnt_id_typ_cd_1, best_alt_id2.altrnt_id AS altrnt_id_2, best_alt_id2.altrnt_id_typ_cd AS altrnt_id_typ_cd_2, NULL AS slf_incrp_cd,
				CASE
					WHEN pc.cust_id IS NULL THEN 'U'
					WHEN pc.cnsnt_sts_cd = 'PG' THEN 'Y'
					ELSE 'N'
				END AS trnsp_cnsnt_sts, pc.efctv_start_dt AS cnsnt_strt_dt, best_alt_id3.altrnt_id AS altrnt_id_3, best_alt_id3.altrnt_id_typ_cd AS altrnt_id_typ_cd_3, best_alt_id4.altrnt_id AS altrnt_id_4, best_alt_id4.altrnt_id_typ_cd AS altrnt_id_typ_cd_4, best_alt_id5.altrnt_id AS altrnt_id_5, best_alt_id5.altrnt_id_typ_cd AS altrnt_id_typ_cd_5, bst_afltn1.cust_id AS afltd_hco_cust_id, ppa.cnty_nm
				FROM gco_owner.gco_party_gt_vw AS p
				LEFT OUTER JOIN gco_owner.gco_clsfctn AS gc
					ON p.clsfctn_cd = gc.clsfctn_cd
				LEFT OUTER JOIN gco_owner.gco_sub_clsfctn AS gsc
					ON p.sub_clsfctn_cd = gsc.sub_clsfctn_cd
				LEFT OUTER JOIN gco_owner.gco_title AS gt
					ON p.title_cd = gt.title_cd
				INNER JOIN gco_owner.gco_party_xref_gt_vw AS px
					ON p.cust_id = px.orgnl_cust_id
					AND p.party_rcrd_typ_cd = px.orgnl_party_rcrd_typ_cd
					AND p.cust_id = px.cust_id
				LEFT OUTER JOIN (SELECT
                    ppa.cust_id, ppa.party_rcrd_typ_cd, ppa.line_1_adrs_txt, ppa.line_2_adrs_txt, ppa.city_nm, ppa.st_cd, ppa.pstl_cd, ppa.adrs_cntry_cd, ppa.cnty_nm
                    FROM gco_owner.gco_party_physcl_adrs_gt_vw AS ppa
                    INNER JOIN dbo.best_cust_adrs AS bst_adrs
                        ON LOWER(bst_adrs.cust_id) = LOWER(ppa.cust_id) AND LOWER(bst_adrs.party_rcrd_typ_cd) = LOWER(ppa.party_rcrd_typ_cd) AND LOWER(bst_adrs.max_adrs_id) = LOWER(ppa.adrs_id)
                    WHERE ((LOWER(ppa.adrs_cntry_cd) = LOWER('US') AND LOWER(ppa.party_rcrd_typ_cd) = LOWER('HCP')) OR LOWER(ppa.party_rcrd_typ_cd) = LOWER('HCO')) AND EXISTS (SELECT
                        1
                        FROM dbo.cust_with_spend AS cws
                        WHERE LOWER(cws.cust_id) = LOWER(ppa.cust_id) AND LOWER(cws.cust_typ_cd) = LOWER(ppa.party_rcrd_typ_cd))
                UNION
				SELECT
					bst_afltn.afltn_cust_id, bst_afltn.afltn_party_rcrd_typ_cd, ppa.line_1_adrs_txt, ppa.line_2_adrs_txt, ppa.city_nm, ppa.st_cd, ppa.pstl_cd, ppa.adrs_cntry_cd, ppa.cnty_nm
				FROM gco_owner.gco_party_physcl_adrs_gt_vw AS ppa
				INNER JOIN dbo.best_cust_afltn AS bst_afltn
					ON ppa.cust_id = bst_afltn.cust_id
					AND ppa.party_rcrd_typ_cd = bst_afltn.party_rcrd_typ_cd
				INNER JOIN dbo.best_cust_adrs AS bst_adrs
					ON bst_afltn.cust_id = bst_adrs.cust_id
					AND bst_afltn.party_rcrd_typ_cd = bst_adrs.party_rcrd_typ_cd
					AND ppa.adrs_id = bst_adrs.max_adrs_id
				WHERE ppa.adrs_cntry_cd <> 'US'
				AND ppa.party_rcrd_typ_cd = 'HCO') AS ppa
				ON p.cust_id = ppa.cust_id
				AND p.party_rcrd_typ_cd = ppa.party_rcrd_typ_cd
				LEFT OUTER JOIN dbo.best_cust_afltn AS bst_afltn1
					ON p.cust_id = bst_afltn1.afltn_cust_id
					AND bst_afltn1.party_rcrd_typ_cd = 'HCO'
				INNER JOIN dbo.cust_cntry_prfrd_ids AS ccpi
					ON p.party_rcrd_typ_cd = ccpi.cust_rcrd_typ_cd
					AND COALESCE(ppa.adrs_cntry_cd, '99') = ccpi.cntry_cd
				LEFT OUTER JOIN dbo.best_cust_altrnt_id AS best_alt_id1
					ON p.cust_id = best_alt_id1.cust_id
					AND p.party_rcrd_typ_cd = best_alt_id1.party_rcrd_typ_cd
					AND ccpi.altrnt_id_typ_cd_1 = best_alt_id1.altrnt_id_typ_cd
				LEFT OUTER JOIN dbo.best_cust_altrnt_id AS best_alt_id2
					ON p.cust_id = best_alt_id2.cust_id
					AND p.party_rcrd_typ_cd = best_alt_id2.party_rcrd_typ_cd
					AND ccpi.altrnt_id_typ_cd_2 = best_alt_id2.altrnt_id_typ_cd
				LEFT OUTER JOIN dbo.best_cust_altrnt_id AS best_alt_id3
					ON p.cust_id = best_alt_id3.cust_id
					AND p.party_rcrd_typ_cd = best_alt_id3.party_rcrd_typ_cd
					AND ccpi.altrnt_id_typ_cd_3 = best_alt_id3.altrnt_id_typ_cd
				LEFT OUTER JOIN dbo.best_cust_altrnt_id AS best_alt_id4
					ON p.cust_id = best_alt_id4.cust_id
					AND p.party_rcrd_typ_cd = best_alt_id4.party_rcrd_typ_cd
					AND ccpi.altrnt_id_typ_cd_4 = best_alt_id4.altrnt_id_typ_cd
				LEFT OUTER JOIN dbo.best_cust_altrnt_id AS best_alt_id5
					ON p.cust_id = best_alt_id5.cust_id
					AND p.party_rcrd_typ_cd = best_alt_id5.party_rcrd_typ_cd
					AND ccpi.altrnt_id_typ_cd_5 = best_alt_id5.altrnt_id_typ_cd
				LEFT OUTER JOIN dbo.best_cust_spclty AS ps
					ON p.cust_id = ps.cust_id
					AND p.party_rcrd_typ_cd = ps.party_rcrd_typ_cd
				LEFT OUTER JOIN gco_owner.gco_spclty AS s
					ON ps.spclty_cd = s.spclty_cd
				LEFT OUTER JOIN dbo.sunshine_spclty_xref AS ssx
					ON ssx.lilly_spclty = ps.spclty_cd
				LEFT OUTER JOIN dbo.npi_customer_info AS npi
                    ON npi.npi_nbr = best_alt_id1.altrnt_id
                LEFT OUTER JOIN (SELECT
                    npi_nbr, prvdr_lic_nbr_st_cd, MAX(st_lic_nbr) AS st_lic_nmbr
                    FROM dbo.npi_prvdr_lic_nbr_info
                    WHERE st_lic_nbr IS NOT NULL
                    GROUP BY npi_nbr, prvdr_lic_nbr_st_cd) AS npi_sln
                    ON npi_sln.npi_nbr = npi.npi_nbr AND npi_sln.prvdr_lic_nbr_st_cd = ppa.st_cd
                LEFT OUTER JOIN gco_owner.gco_party_cnsnt_gt_vw AS pc
                    ON pc.cust_id = p.cust_id AND pc.cmnctn_chnl_cd = 'D022' AND COALESCE(pc.efctv_end_dt, clock_timestamp()) >= CAST (par_INPT_RPRTNG_PRD_STRT AS DATE)
                WHERE COALESCE(p.efctv_end_dt, clock_timestamp()) >= CAST (par_INPT_RPRTNG_PRD_STRT AS DATE) AND EXISTS (SELECT
                    1
                    FROM dbo.cust_with_spend AS cws
                    WHERE cws.cust_id = p.cust_id AND cws.cust_typ_cd = p.party_rcrd_typ_cd);
			
			RAISE Notice '%', 'Test-7';			
			
			
			/* Enable the indexes back */
			--ALTER INDEX ALL ON DBO.CUST_GENL_INFO REBUILD;

			
            /*
            [7610 - Severity CRITICAL - AWS SCT can't convert unsupported DDL statements. Convert your source code manually.]
            ALTER INDEX ALL ON DBO.CUST_GENL_INFO REBUILD
            */
            /* ====================================================================================================================== */
            /* Start --> Code Changes for GTR-105 */
            /* Update affiliation (Holding,Hospital, Medical Unit/Service and Physician) against */
            /* each customer in CUST_GENL_INFO */
            /* ====================================================================================================================== */
            /* AFLTD_CUST_ID_1 */
            
            /*
            [7927 - Severity CRITICAL - PostgreSQL doesn't support OUTER joins for self-referenced tables without a primary key. Convert your source code manually.]
            UPDATE DBO.CUST_GENL_INFO
            		SET AFLTD_CUST_ID_1 =
            			CASE
            				WHEN BCA1.AFLTN_PARTY_RCRD_TYP_CD = 'HCP' AND BCA1.CNTRY_CD='US' AND BCA1.RLTNSHP_TYP_CD='7356'
            					THEN BCA1.CUST_ID
            				WHEN BCA2.AFLTN_PARTY_RCRD_TYP_CD = 'HCP' AND BCA2.CNTRY_CD<>'US' AND BCA2.RLTNSHP_TYP_CD='PCAF'
            					THEN BCA2.CUST_ID
            				WHEN BCA3.AFLTN_PARTY_RCRD_TYP_CD = 'HCO'
            					THEN BCA3.CUST_ID
            			ELSE
            				NULL
            			END
            		FROM DBO.CUST_GENL_INFO CGI
            		LEFT OUTER JOIN
            			(SELECT BCA.AFLTN_CUST_ID,BCA.AFLTN_PARTY_RCRD_TYP_CD,BCA.RLTNSHP_TYP_CD,BCA.MAX_AFLTN_ID,PAE.CNTRY_CD,PAE.CUST_ID
            				FROM DBO.BEST_CUSTAFLTN BCA
            				INNER JOIN GCO_OWNER.GCO_PARTY_AFLTN_GT_VW PAE
            					ON BCA.AFLTN_CUST_ID=PAE.AFLTN_CUST_ID
            					AND BCA.AFLTN_PARTY_RCRD_TYP_CD=PAE.AFLTN_PARTY_RCRD_TYP_CD
            					AND BCA.MAX_AFLTN_ID=PAE.GCO_PARTY_AFLTN_ID
            			) BCA1
            			ON CGI.CUST_ID= BCA1.AFLTN_CUST_ID AND CGI.RCRD_TYP_CD=BCA1.AFLTN_PARTY_RCRD_TYP_CD
            			AND BCA1.AFLTN_PARTY_RCRD_TYP_CD = 'HCP' AND BCA1.CNTRY_CD='US' AND BCA1.RLTNSHP_TYP_CD='7356'
            		LEFT OUTER JOIN
            			(SELECT BCA.AFLTN_CUST_ID,BCA.AFLTN_PARTY_RCRD_TYP_CD,BCA.RLTNSHP_TYP_CD,BCA.MAX_AFLTN_ID,PAE.CNTRY_CD,PAE.CUST_ID
            				FROM DBO.BEST_CUSTAFLTN BCA
            				INNER JOIN GCO_OWNER.GCO_PARTY_AFLTN_GT_VW PAE
            					ON BCA.AFLTN_CUST_ID=PAE.AFLTN_CUST_ID
            					AND BCA.AFLTN_PARTY_RCRD_TYP_CD=PAE.AFLTN_PARTY_RCRD_TYP_CD
            					AND BCA.MAX_AFLTN_ID=PAE.GCO_PARTY_AFLTN_ID
            			) BCA2
            			ON CGI.CUST_ID= BCA2.AFLTN_CUST_ID AND CGI.RCRD_TYP_CD=BCA2.AFLTN_PARTY_RCRD_TYP_CD
            			AND BCA2.AFLTN_PARTY_RCRD_TYP_CD = 'HCP' AND BCA2.CNTRY_CD<>'US' AND BCA2.RLTNSHP_TYP_CD='PCAF'
            		LEFT OUTER JOIN
            			(SELECT BCA.AFLTN_CUST_ID,BCA.AFLTN_PARTY_RCRD_TYP_CD,BCA.RLTNSHP_TYP_CD,BCA.MAX_AFLTN_ID,PAE.CNTRY_CD,PAE.CUST_ID
            				FROM DBO.BEST_CUSTAFLTN BCA
            				INNER JOIN GCO_OWNER.GCO_PARTY_AFLTN_GT_VW PAE
            					ON BCA.AFLTN_CUST_ID=PAE.AFLTN_CUST_ID
            					AND BCA.AFLTN_PARTY_RCRD_TYP_CD=PAE.AFLTN_PARTY_RCRD_TYP_CD
            					AND BCA.MAX_AFLTN_ID=PAE.GCO_PARTY_AFLTN_ID
            			) BCA3
            			ON CGI.CUST_ID= BCA3.AFLTN_CUST_ID
            			AND CGI.RCRD_TYP_CD=BCA3.AFLTN_PARTY_RCRD_TYP_CD
            			AND BCA3.AFLTN_PARTY_RCRD_TYP_CD = 'HCO'
            */
            /* AFLTD_CUST_ID_2 */
            -- UPDATE dbo.cust_genl_info AS bca
            -- SET afltd_cust_id_2 = bca.cust_id
            -- FROM dbo.cust_genl_info AS cgi
            -- INNER JOIN (SELECT
            --     bca.afltn_cust_id, bca.afltn_party_rcrd_typ_cd, bca.rltnshp_typ_cd, bca.max_afltn_id, pae.cntry_cd, pae.cust_id
            --     FROM dbo.best_custafltn AS bca
            --     INNER JOIN gco_owner.gco_party_afltn_gt_vw AS pae
            --         ON LOWER(bca.afltn_cust_id) = LOWER(pae.afltn_cust_id) AND LOWER(bca.afltn_party_rcrd_typ_cd) = LOWER(pae.afltn_party_rcrd_typ_cd) AND bca.max_afltn_id = pae.gco_party_afltn_id) AS bca
            --     ON LOWER(bca.afltn_cust_id) = LOWER(cgi.afltd_cust_id_1) AND LOWER(bca.afltn_party_rcrd_typ_cd) = LOWER('HCO') AND cgi.afltd_cust_id_1 IS NOT NULL;
            -- /* AFLTD_CUST_ID_3 */
            -- UPDATE dbo.cust_genl_info AS bca
            -- SET afltd_cust_id_3 = bca.cust_id
            -- FROM dbo.cust_genl_info AS cgi
            -- INNER JOIN (SELECT
            --     bca.afltn_cust_id, bca.afltn_party_rcrd_typ_cd, bca.rltnshp_typ_cd, bca.max_afltn_id, pae.cntry_cd, pae.cust_id
            --     FROM dbo.best_custafltn AS bca
            --     INNER JOIN gco_owner.gco_party_afltn_gt_vw AS pae
            --         ON LOWER(bca.afltn_cust_id) = LOWER(pae.afltn_cust_id) AND LOWER(bca.afltn_party_rcrd_typ_cd) = LOWER(pae.afltn_party_rcrd_typ_cd) AND bca.max_afltn_id = pae.gco_party_afltn_id) AS bca
            --     ON LOWER(bca.afltn_cust_id) = LOWER(cgi.afltd_cust_id_2) AND LOWER(bca.afltn_party_rcrd_typ_cd) = LOWER('HCO') AND cgi.afltd_cust_id_2 IS NOT NULL;
            /* ====================================================================================================================== */
            /* End --> Code Changes for GTR-105 */
            /* ====================================================================================================================== */
            SELECT
                COUNT(cust_id)
                INTO var_GENL_ROW_COUNT_AFTER_LOAD
                FROM dbo.cust_genl_info;
            INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            VALUES (NULL, 'Customer Load', 'CUST_GENL_INFO', clock_timestamp(), current_database(), 'Number of records after load', 'dbo.build_cust_info_tbls', CAST (var_GENL_ROW_COUNT_AFTER_LOAD AS INTEGER), 'REPLACE');
            /* ====================================================================================================================== */
            /* Step 4(a):   Update the NPPES state license number for customers where Step 1 was not able */
            /* to find an appropriate NPPES state license number to the CUST_GENL_INFO table */
            /* If an SLN is not available in NPPES for the state AS same AS address state, */
            /* the SLN with the LOWEST (MIN) state license number value is chosen */
            /* ====================================================================================================================== */
            
            /*
            [7927 - Severity CRITICAL - PostgreSQL doesn't support OUTER joins for self-referenced tables without a primary key. Convert your source code manually.]
            UPDATE DBO.CUST_GENL_INFO
            		SET
            		NPPES_ST_LIC_NBR = NPI_SLN.ST_LIC_NMBR,
            		CMS_ST_LIC_NBR = NPI_SLN.ST_LIC_NMBR
            		FROM    DBO.CUST_GENL_INFO CGI
            				LEFT OUTER JOIN DBO.NPI_CUSTOMER_INFO NPI
            					ON NPI.NPI_NBR = CGI.RCP_NPI_NBR
            				LEFT OUTER JOIN
            					(
            					SELECT  NPI_NBR, MIN(ST_LIC_NBR)    AS ST_LIC_NMBR
            					FROM    DBO.NPI_PRVDR_LIC_NBR_INFO
            					WHERE   ST_LIC_NBR IS NOT NULL
            					GROUP BY  NPI_NBR
            					)NPI_SLN
            					ON  NPI_SLN.NPI_NBR = NPI.NPI_NBR
            		WHERE CGI.NPPES_ST_LIC_NBR IS NULL
            */
            /* ====================================================================================================================== */
            /* Step 4(b):   Update NPPES License and Name information FROM  Golden source */
            /* ====================================================================================================================== */
            /* ====================================================================================================================== */
            /* Update Name information FROM  Golden source */
            /* Special Considerations: */
            /* 1) When NPPES First and Last Name combination matches with EITHER Golden Source First and Last Name combination */
            /* OR Golden Source Alternate First and Last Name combination */
            /* THEN the name is considered to be matching with Golden Source Data,  And no action is performed. */
            /* Otherwise, NPPES First and Last Names are updated with Golden Source First and Last Names respectively */
            /* And the middle name is updated to be NULL */
            /* ====================================================================================================================== */
            
            /*
            [7927 - Severity CRITICAL - PostgreSQL doesn't support OUTER joins for self-referenced tables without a primary key. Convert your source code manually.]
            UPDATE  CUST_GENL_INFO
            			SET NPPES_LST_NM  = NGSC.GS_LAST_NAME,
            				NPPES_FRST_NM = NGSC.GS_FIRST_NAME,
            				NPPES_MDL_NM  = NULL,
            				CMS_LAST_NM  = NGSC.GS_LAST_NAME,
            				CMS_FIRST_NM = NGSC.GS_FIRST_NAME,
            				CMS_MDL_NM  = NULL
            		FROM CUST_GENL_INFO CGI
            			LEFT OUTER JOIN DBO.BEST_CUST_ALTRNT_ID BEST_ALTID
            			ON    BEST_ALTID.CUST_ID = CGI.CUST_ID
            				AND BEST_ALTID.ALTRNT_ID_TYP_CD = 'NPI'
            			LEFT OUTER JOIN NPI_GOLD_SRC_CUSTOMER NGSC
            			ON BEST_ALTID.ALTRNT_ID = NGSC.GS_NPI_NBR
            		WHERE BEST_ALTID.ALTRNT_ID IS NOT NULL
            		AND
            			(
            			(NGSC.GS_FIRST_NAME IS NOT NULL AND NGSC.GS_LAST_NAME IS NOT NULL)
            			OR
            			(NGSC.GS_ALT_FIRST_NAME IS NOT NULL AND NGSC.GS_ALT_LAST_NAME IS NOT NULL)
            			)
            		AND
            		(
            		COALESCE(CGI.NPPES_FRST_NM, '1111') + COALESCE(CGI.NPPES_LST_NM, '2222') <>
            	COALESCE(NGSC.GS_FIRST_NAME, '3333') + COALESCE(NGSC.GS_LAST_NAME, '4444')
            		AND
            		COALESCE(CGI.NPPES_FRST_NM, '1111') + COALESCE(CGI.NPPES_LST_NM, '2222') <>
            	COALESCE(NGSC.GS_ALT_FIRST_NAME, '3333') + COALESCE(GS_ALT_LAST_NAME, '4444')
            		)
            */
            /* ====================================================================================================================== */
            /* Update NPPES License information FROM  Golden source */
            /* Special Considerations: */
            /* (1) If a State License Number exists in the CMS ‘Golden Source’ data associated with the same state code AS the */
            /* customer’s address state, then that License Number is selected AS number AS NPPES State License Number. */
            /* If not, then the CMS State License number which has the lowest value regardless of its associated state code is selected */
            /* (2) When multiple license are available in "Golden Source" with the same state code AS the */
            /* customer’s address state, then the license number that has lowest value in that state is selected. */
            /* (3) NPPES LIC NBR is updated with concatenated values of state code and license number FROM  Golden Source license table */
            /* (4) Wherever possible we will limit the State License number FROM  Golden Source to those that have less than 18 characters */
            /* ====================================================================================================================== */
            
            /*
            [7927 - Severity CRITICAL - PostgreSQL doesn't support OUTER joins for self-referenced tables without a primary key. Convert your source code manually.]
            UPDATE  CUST_GENL_INFO
            			SET NPPES_ST_LIC_NBR = COALESCE(NGSLN1.GS_STATE_CODE + '-' +  NGSLN1.MIN_GS_STATE_LIC_NBR,
            											NGSLN3.GS_STATE_CODE + '-' +  NGSLN3.GS_STATE_LIC_NBR,
            											NGSLN5.GS_STATE_CODE + '-' +  NGSLN5.GS_STATE_LIC_NBR),
            				CMS_ST_LIC_NBR = COALESCE(NGSLN1.GS_STATE_CODE + '-' +  NGSLN1.MIN_GS_STATE_LIC_NBR,
            											NGSLN3.GS_STATE_CODE + '-' +  NGSLN3.GS_STATE_LIC_NBR,
            											NGSLN5.GS_STATE_CODE + '-' +  NGSLN5.GS_STATE_LIC_NBR)
            		FROM CUST_GENL_INFO CGI
            		LEFT OUTER JOIN DBO.BEST_CUST_ALTRNT_ID BEST_ALTID
            			ON     BEST_ALTID.CUST_ID = CGI.CUST_ID
            				AND BEST_ALTID.ALTRNT_ID_TYP_CD = 'NPI'
            			LEFT OUTER JOIN
            					(
            					SELECT GS_NPI_NBR, GS_STATE_CODE,
            						MIN(GS_STATE_LIC_NBR) AS MIN_GS_STATE_LIC_NBR
            					FROM NPI_GOLD_SRC_LIC_NBR
            					WHERE LEN(GS_STATE_LIC_NBR) < 18
            					GROUP BY GS_NPI_NBR, GS_STATE_CODE
            					) NGSLN1
            			ON     BEST_ALTID.ALTRNT_ID = NGSLN1.GS_NPI_NBR
            				AND CGI.ADRS_ST_CD = NGSLN1.GS_STATE_CODE
            		LEFT OUTER JOIN
            				(SELECT GS_NPI_NBR,
            						MIN(GS_STATE_LIC_NBR) AS MIN_GS_STATE_LIC_NBR
            					FROM NPI_GOLD_SRC_LIC_NBR
            					WHERE LEN(GS_STATE_LIC_NBR) < 18
            					GROUP BY GS_NPI_NBR) NGSLN2
            			ON BEST_ALTID.ALTRNT_ID = NGSLN2.GS_NPI_NBR
            		LEFT OUTER JOIN NPI_GOLD_SRC_LIC_NBR NGSLN3
            			ON     NGSLN3.GS_NPI_NBR = NGSLN2.GS_NPI_NBR
            				AND  NGSLN3.GS_STATE_LIC_NBR =  NGSLN2.MIN_GS_STATE_LIC_NBR
            		LEFT OUTER JOIN
            				(SELECT GS_NPI_NBR,
            						MIN(GS_STATE_LIC_NBR) AS MIN_GS_STATE_LIC_NBR
            					FROM NPI_GOLD_SRC_LIC_NBR
            					GROUP BY GS_NPI_NBR) NGSLN4
            			ON BEST_ALTID.ALTRNT_ID = NGSLN4.GS_NPI_NBR
            		LEFT OUTER JOIN NPI_GOLD_SRC_LIC_NBR NGSLN5
            			ON     NGSLN5.GS_NPI_NBR = NGSLN4.GS_NPI_NBR
            				AND  NGSLN5.GS_STATE_LIC_NBR =  NGSLN4.MIN_GS_STATE_LIC_NBR
            		WHERE BEST_ALTID.ALTRNT_ID IS NOT NULL
            			AND NGSLN5.GS_STATE_LIC_NBR IS NOT NULL
            			AND COALESCE(CGI.NPPES_ST_LIC_NBR,'AAA') <>
            									COALESCE(NGSLN1.GS_STATE_CODE + '-' + NGSLN1.MIN_GS_STATE_LIC_NBR,
            																		NGSLN3.GS_STATE_CODE + '-' +  NGSLN3.GS_STATE_LIC_NBR,
            																		NGSLN5.GS_STATE_CODE + '-' +  NGSLN5.GS_STATE_LIC_NBR,
            																		'AAA')
            */
            /* ====================================================================================================================== */
            /* Step 4(c) Populate customer credential code from GCO_OWNER.GCO_PARTY_CRDNTL_VW (Sprint 14 GTR-423) */
            /* ====================================================================================================================== */
            -- UPDATE dbo.cust_genl_info AS pc1
            -- SET crdntl_cd = gpc.crdntl_cd
            -- FROM dbo.cust_genl_info AS cgi
            -- INNER JOIN (SELECT
            --     pc6.cust_id, pc6.efctv_start_dt, pc6.efctv_end_dt, pc6.priority_rank_nbr, pc6.crdntl_cd, pc6.crdntl_typ_cd, pc6.crdntl_lvl_txt
            --     FROM (SELECT
            --         pc4.cust_id, pc4.efctv_end_dt, pc4.efctv_start_dt, MIN(COALESCE(pc4.priority_rank_nbr, 9999)) AS priority_rank_nbr
            --         FROM (SELECT
            --             pc2.cust_id, pc2.efctv_end_dt, MAX(pc2.efctv_start_dt) AS efctv_start_dt
            --             FROM (SELECT
            --                 pc.cust_id, MAX(pc.efctv_end_dt) AS efctv_end_dt
            --                 FROM gco_owner.gco_party_crdntl_gt_vw AS pc
            --                 WHERE pc.efctv_end_dt > clock_timestamp()
            --                 GROUP BY pc.cust_id) AS pc1
            --             INNER JOIN gco_owner.gco_party_crdntl_gt_vw AS pc2
            --                 ON LOWER(pc1.cust_id) = LOWER(pc2.cust_id) AND pc1.efctv_end_dt = pc2.efctv_end_dt
            --             GROUP BY pc2.cust_id, pc2.efctv_end_dt) AS pc3
            --         INNER JOIN gco_owner.gco_party_crdntl_gt_vw AS pc4
            --             ON LOWER(pc3.cust_id) = LOWER(pc4.cust_id) AND pc3.efctv_end_dt = pc4.efctv_end_dt AND pc3.efctv_start_dt = pc4.efctv_start_dt
            --         GROUP BY pc4.cust_id, pc4.efctv_end_dt, pc4.efctv_start_dt) AS pc5
            --     INNER JOIN gco_owner.gco_party_crdntl_gt_vw AS pc6
            --         ON LOWER(pc5.cust_id) = LOWER(pc6.cust_id) AND pc5.efctv_end_dt = pc6.efctv_end_dt AND pc5.efctv_start_dt = pc6.efctv_start_dt AND COALESCE(pc5.priority_rank_nbr, 9999) = COALESCE(pc6.priority_rank_nbr, 9999)) AS gpc
            --     ON LOWER(cgi.cust_id) = LOWER(gpc.cust_id);
            /* ====================================================================================================================== */
            /* Step 5(a) Identify Best State License Number for HCP Customers */
            /* ====================================================================================================================== */
            TRUNCATE TABLE dbo.best_hcp_sln;
			INSERT INTO dbo.best_hcp_sln
			SELECT
				pai4.cust_id, pai4.party_rcrd_typ_cd, pai4.altrnt_id_subtyp_cd, pai4.efctv_end_dt AS ltst_end_dt, pai4.ods_ld_tmstmp AS ltst_ld_dt, MAX(pai4.altrnt_id) AS max_altrnt_id
			FROM (
				SELECT
					pai2.cust_id, pai2.party_rcrd_typ_cd, pai2.altrnt_id_subtyp_cd, pai2.efctv_end_dt, MAX(pai2.ods_ld_tmstmp) AS ltst_ld_dt
				FROM (
					SELECT
						pai.cust_id, pai.party_rcrd_typ_cd, pai.altrnt_id_subtyp_cd, MAX(pai.efctv_end_dt) AS ltst_end_dt
					FROM gco_owner.gco_party_altrnt_id_gt_vw AS pai
					WHERE pai.party_rcrd_typ_cd = 'HCP' 
					AND pai.altrnt_id_typ_cd = 'SLN' 
					AND COALESCE(pai.efctv_end_dt, clock_timestamp()) >= CAST(par_INPT_RPRTNG_PRD_STRT AS DATE) 
					AND COALESCE(pai.exprtn_dt, clock_timestamp()) >= CAST(par_INPT_RPRTNG_PRD_STRT AS DATE) 
					AND EXISTS (
						SELECT 1
						FROM dbo.cust_with_spend AS cws
						WHERE cws.cust_id = pai.cust_id 
						AND cws.cust_typ_cd = pai.party_rcrd_typ_cd
					) 
					AND EXISTS (
						SELECT 1
						FROM dbo.cust_genl_info AS cgi
						WHERE cgi.cust_id = pai.cust_id 
						AND cgi.rcrd_typ_cd = 'HCP'
					)
					GROUP BY pai.cust_id, pai.party_rcrd_typ_cd, pai.altrnt_id_subtyp_cd
				) AS pai
				INNER JOIN gco_owner.gco_party_altrnt_id_gt_vw AS pai2
					ON pai2.cust_id = pai.cust_id 
				AND pai2.altrnt_id_subtyp_cd = pai.altrnt_id_subtyp_cd 
				AND pai2.efctv_end_dt = pai.ltst_end_dt 
				AND pai2.party_rcrd_typ_cd = 'HCP' 
				AND pai2.altrnt_id_typ_cd = 'SLN' 
				AND COALESCE(pai2.efctv_end_dt, clock_timestamp()) >= CAST(par_INPT_RPRTNG_PRD_STRT AS DATE) 
				AND COALESCE(pai2.exprtn_dt, clock_timestamp()) >= CAST(par_INPT_RPRTNG_PRD_STRT AS DATE)
				GROUP BY pai2.cust_id, pai2.party_rcrd_typ_cd, pai2.altrnt_id_subtyp_cd, pai2.efctv_end_dt
			) AS pai3
			INNER JOIN gco_owner.gco_party_altrnt_id_gt_vw AS pai4
				ON pai4.cust_id = pai3.cust_id 
			AND pai4.altrnt_id_subtyp_cd = pai3.altrnt_id_subtyp_cd 
			AND pai4.efctv_end_dt = pai3.efctv_end_dt 
			AND pai4.ods_ld_tmstmp = pai3.ltst_ld_dt 
			AND pai4.party_rcrd_typ_cd = 'HCP' 
			AND pai4.altrnt_id_typ_cd = 'SLN' 
			AND COALESCE(pai4.efctv_end_dt, clock_timestamp()) >= CAST(par_INPT_RPRTNG_PRD_STRT AS DATE) 
			AND COALESCE(pai4.exprtn_dt, clock_timestamp()) >= CAST(par_INPT_RPRTNG_PRD_STRT AS DATE)
			GROUP BY pai4.cust_id, pai4.party_rcrd_typ_cd, pai4.altrnt_id_subtyp_cd, pai4.efctv_end_dt, pai4.ods_ld_tmstmp;
			
			RAISE Notice '%', 'Test-8';			
			

            /* ====================================================================================================================== */
            /* Step 5(b):  Build CUST_STATE_INFO Table */
            /* */
            /* 1)      Get basic address practice dates, license and state-provided HCP information */
            /* for all HCP customers listed in CUST_GENL_INFO table */
            /* 2)      For any given HCP, there is only one record for a given state */
            /* HCPs that has either an active address or an active license in the given state during the reporting period */
            /* will have one entry for that state */
            /* 3)    Reportable Status column is intentionally left NULL and will be populated step 5 */
            /* */
            /* Special Rules/Considerations: */
            /* 1)    Practice start and practice end dates are derived FROM  the earliest effective start date and */
            /* latest effective end date for an HCP in the given state during the reporting period */
            /* 2)    Only HCP records are populated */
            /* 3)    When choosing states to be inserted into the CUST_STATE_INFO table, the ADRS_CNTRY_CD can be used */
            /* in the criteria even when there is no address in CUST_GENL_INFO causing the ADRS_CNTRY_CD to be NULL */
            /* The other address criteria will prevent "No Address" customer FROM  being considered */
            /* ====================================================================================================================== */
            
			--TRUNCATE TABLE dbo.cust_state_info;
			--/*
			--[7610 - Severity CRITICAL - AWS SCT can't convert unsupported DDL statements. Convert your source code manually.]
			--ALTER INDEX ALL ON DBO.CUST_STATE_INFO DISABLE
			--*/
			
			
			-- Truncate the table
			TRUNCATE TABLE DBO.CUST_STATE_INFO;
			-- Insert data into the table
					
			CREATE TEMPORARY TABLE temp_pai (
				CUST_ID varchar(40),
				ALTRNT_ID_SUBTYP_CD varchar(50),
				ALTRNT_ID varchar(100),
				EFCTV_START_DT date,
				EXPRTN_DT date
			);
			
			INSERT INTO temp_pai
				SELECT
					PAI.CUST_ID,
					PAI.ALTRNT_ID_SUBTYP_CD,
					PAI.ALTRNT_ID,
					PAI.EFCTV_START_DT,
					PAI.EXPRTN_DT
				FROM GCO_OWNER.GCO_PARTY_ALTRNT_ID_GT_VW PAI
				INNER JOIN DBO.BEST_HCP_SLN BEST_SLN
					ON PAI.CUST_ID = BEST_SLN.CUST_ID
					AND PAI.PARTY_RCRD_TYP_CD = BEST_SLN.PARTY_RCRD_TYP_CD
					AND PAI.ALTRNT_ID_SUBTYP_CD = BEST_SLN.ALTRNT_ID_SUBTYP_CD
					AND PAI.EFCTV_END_DT = BEST_SLN.LTST_END_DT
					AND PAI.ODS_LD_TMSTMP = BEST_SLN.LTST_LD_DT
					AND PAI.ALTRNT_ID = BEST_SLN.MAX_ALTRNT_ID
				WHERE PAI.PARTY_RCRD_TYP_CD = 'HCP'
				AND PAI.ALTRNT_ID_TYP_CD = 'SLN'
				AND COALESCE(PAI.EFCTV_END_DT, current_date) >= CAST(par_INPT_RPRTNG_PRD_STRT AS DATE)
				AND COALESCE(PAI.EXPRTN_DT, current_date) >= CAST(par_INPT_RPRTNG_PRD_STRT AS DATE);
			
			INSERT INTO DBO.CUST_STATE_INFO 
				( CUST_ID, ST_CD, ST_LIC_NBR, ST_LIC_ISSUE_DT, ST_LIC_EXPRTN_DT, ST_ID, ST_CUST_NM, PRAC_STRT_DT, PRAC_END_DT )
			SELECT DISTINCT
				P.CUST_ID AS CUST_ID,
				COALESCE(PAI.ALTRNT_ID_SUBTYP_CD, PPA.ST_CD) AS ST_CD,
				PAI.ALTRNT_ID AS ST_LIC_NBR,
				SLN_SRC.ST_LIC_ISSUE_DT AS ST_LIC_ISSUE_DT,
				PAI.EXPRTN_DT AS ST_LIC_EXPRTN_DT,
				PAID.ALTRNT_ID AS ST_ID,
				NULL AS ST_CUST_NM,
				PPA.PRACT_START_DATE AS PRAC_STRT_DT,
				PPA.PRACT_END_DATE AS PRAC_END_DT
			FROM GCO_OWNER.GCO_PARTY_GT_VW P
			INNER JOIN (
				SELECT DISTINCT CUST_ID, ST_CD
				FROM GCO_OWNER.GCO_PARTY_PHYSCL_ADRS_GT_VW PPA
				WHERE PPA.PARTY_RCRD_TYP_CD = 'HCP'
				AND COALESCE(PPA.EFCTV_END_DT, current_date) >= CAST(par_INPT_RPRTNG_PRD_STRT AS DATE)
				AND EXISTS (
					SELECT 1 FROM dbo.CUST_GENL_INFO CGI
					WHERE CGI.CUST_ID = PPA.CUST_ID
					AND CGI.ADRS_CNTRY = 'US'
					AND CGI.RCRD_TYP_CD = 'HCP'
				)
				UNION
				SELECT CUST_ID, ALTRNT_ID_SUBTYP_CD FROM DBO.BEST_HCP_SLN
			) CUST_ST_CD ON CUST_ST_CD.CUST_ID = P.CUST_ID
			LEFT OUTER JOIN (
				SELECT CUST_ID, ST_CD, MIN(EFCTV_START_DT) AS PRACT_START_DATE, MAX(EFCTV_END_DT) AS PRACT_END_DATE
				FROM GCO_OWNER.GCO_PARTY_PHYSCL_ADRS_GT_VW
				WHERE PARTY_RCRD_TYP_CD = 'HCP'
				AND COALESCE(EFCTV_END_DT, current_date) >= CAST(par_INPT_RPRTNG_PRD_STRT AS DATE)
				GROUP BY CUST_ID, ST_CD
			) AS PPA ON PPA.CUST_ID = CUST_ST_CD.CUST_ID
			AND PPA.ST_CD = CUST_ST_CD.ST_CD
			LEFT OUTER JOIN temp_pai PAI ON PAI.CUST_ID = CUST_ST_CD.CUST_ID
			AND PAI.ALTRNT_ID_SUBTYP_CD = CUST_ST_CD.ST_CD
			LEFT OUTER JOIN GCO_OWNER.GCO_PARTY_ALTRNT_ID_GT_VW PAID
			ON PAID.CUST_ID = P.CUST_ID
			AND (PAID.ALTRNT_ID_SUBTYP_CD = PPA.ST_CD
				OR PAID.ALTRNT_ID_SUBTYP_CD = PAI.ALTRNT_ID_SUBTYP_CD)
			AND PAID.ALTRNT_ID_TYP_CD = 'STID'
			AND PAID.PARTY_RCRD_TYP_CD = 'HCP'
			LEFT OUTER JOIN DBO.CUST_ST_LIC_SRC_DATA SLN_SRC
			ON PAI.ALTRNT_ID = SLN_SRC.ST_LIC_NBR
			AND COALESCE(PAI.ALTRNT_ID_SUBTYP_CD, PPA.ST_CD) = SLN_SRC.ST_CD
			WHERE P.PARTY_RCRD_TYP_CD = 'HCP'
			AND COALESCE(P.EFCTV_END_DT, current_date) >= CAST(par_INPT_RPRTNG_PRD_STRT AS DATE);

			
            /*
            [7610 - Severity CRITICAL - AWS SCT can't convert unsupported DDL statements. Convert your source code manually.]
            ALTER INDEX ALL ON DBO.CUST_STATE_INFO REBUILD
            */
            SELECT
                COUNT(cust_id)
                INTO var_STATE_ROW_COUNT_AFTER_LOAD
                FROM dbo.cust_state_info;
            INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            VALUES (NULL, 'Customer Load', 'CUST_STATE_INFO', clock_timestamp(), current_database(), 'Number of records after load', 'dbo.build_cust_info_tbls', CAST (var_STATE_ROW_COUNT_AFTER_LOAD AS INTEGER), 'REPLACE');
            
			TRUNCATE TABLE dbo.cust_with_spend;
            TRUNCATE TABLE dbo.best_cust_adrs;
            TRUNCATE TABLE dbo.best_cust_spclty;
            TRUNCATE TABLE dbo.best_cust_altrnt_id;
            TRUNCATE TABLE dbo.best_cust_afltn;
            TRUNCATE TABLE dbo.best_hcp_sln;
            TRUNCATE TABLE dbo.best_custafltn;
			
			RAISE Notice '%', 'Test-9';	
			
            INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
            VALUES (NULL, 'Customer Load', NULL, clock_timestamp(), current_database(), 'Process Ended', 'dbo.build_cust_info_tbls', cast(NULL as integer), 'REPLACE');
            /*
            [7615 - Severity CRITICAL - Your code ends a transaction inside a block with exception handlers. Revise your code to move transaction control to the application side and try again.]
            COMMIT
            */
            EXCEPTION
                WHEN OTHERS THEN
                    error_catch$ERROR_NUMBER := '0';
                    error_catch$ERROR_SEVERITY := '0';
                    error_catch$ERROR_LINE := '0';
                    error_catch$ERROR_PROCEDURE := 'BUILD_CUST_INFO_TBLS';
                    GET STACKED DIAGNOSTICS error_catch$ERROR_STATE = RETURNED_SQLSTATE,
                        error_catch$ERROR_MESSAGE = MESSAGE_TEXT;
                    /*
                    [7811 - Severity CRITICAL - PostgreSQL doesn't support the @@TRANCOUNT function. Review the converted code to make sure that the user-defined function produces the same results as the source code.]
                    IF (@@TRANCOUNT > 0)
                    		BEGIN
                    		ROLLBACK
                    		END
                    */
                    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                    VALUES (NULL, 'Customer Load', NULL, clock_timestamp(), current_database(), 'ERROR: | Error Number = ' || COALESCE(CAST (error_catch$ERROR_NUMBER AS VARCHAR(10)), '') || ' | Error Line = ' || COALESCE(CAST (error_catch$ERROR_LINE AS VARCHAR(10)), '') || ' | Error Message = ' || COALESCE(error_catch$ERROR_MESSAGE, ''), 'dbo.build_cust_info_tbls', cast(NULL as integer), 'REPLACE');
                    RETURN;
        END;
    ELSE
        INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
        VALUES (NULL, 'Customer Load', NULL, clock_timestamp(), current_database(), 'Customer/Spend/Material ETL Completion Not Confirmed', 'dbo.build_cust_info_tbls', cast(NULL as integer), 'REPLACE');
    END IF;
END;
$BODY$;
ALTER PROCEDURE dbo.build_cust_info_tbls(character varying)
    OWNER TO pgadmin;
