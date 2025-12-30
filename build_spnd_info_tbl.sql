-- PROCEDURE: dbo.build_spnd_info_tbl(character varying)

-- DROP PROCEDURE IF EXISTS dbo.build_spnd_info_tbl(character varying);

CREATE OR REPLACE PROCEDURE dbo.build_spnd_info_tbl(
	IN par_inpt_rprtng_prd_strt character varying DEFAULT NULL::character varying)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    var_ROW_COUNT_BEFORE_LOAD NUMERIC(10, 0);
    var_ROW_COUNT_AFTER_LOAD NUMERIC(10, 0);
    var_LOAD_STATUS character varying(50);
    var_LOAD_STATUS_2 character varying(50);
    var_LOAD_STATUS_3 character varying(50);
	error_catch$ERROR_NUMBER TEXT;
    error_catch$ERROR_SEVERITY TEXT;
    error_catch$ERROR_STATE TEXT;
    error_catch$ERROR_LINE TEXT;
    error_catch$ERROR_PROCEDURE TEXT;
    error_catch$ERROR_MESSAGE TEXT;
BEGIN
    -- Initialize variables
    var_ROW_COUNT_BEFORE_LOAD := NULL;
    var_ROW_COUNT_AFTER_LOAD := NULL;
    var_LOAD_STATUS := NULL;
    var_LOAD_STATUS_2 := NULL;
    var_LOAD_STATUS_3 := NULL;
	
	--=================================================================================================================
	--   Process Name:  BUILD_SPND_INFO_TBL
	--
	--   Author:        Clark D Wilson
	--
	--   Purpose:       Gather all Spend and ToV transactions required for any Global Transparency Reporting.
	--
	--   Process Flow within this module:
	--          Step 1    Load base spend information into SPND_INFO table. It includes:
	--                    a) Spend assigned directly to customer
	--                    b) Spend assigned at the event level
	--                    c) ToV assigned directly to customer
	--                    d) Reportable items via contact events -
	--                          This captures all EPRI items which is sourced from
	--                          the sales call activity tables from OneLilly (USOL).  The table DBO.SS_RPTBL_ITEMS
	--                          contains the a cross reference of the item number vs. the reportable value per item.
	--                          If an entry exists in that table then it is assumed that it is a reportable item.
	--                    e) Reportable items via spend events
	--
	--          Step 2    Update SPND_INFO table for details about products discussed in a meeting
	--
	--
	--   Special Rules/Considerations:
	--   1)    Spend ID derivation
	--
	--   Change Log
	--
	--   Change Date   Person making change       CR Number         Description of Change
	--   ------------------------------------------------------------------------------------------------------------------
	--   16-Feb-2015   Clark D Wilson,            CR06787150         Initial Development
	--                 Balakrishnan Sakthivel
	--   17-Aug-2015   Balakrishnan Sakthivel     CHG0033507         Added additional spend attributes: CUST_EVNT_SEC_ROLE_TYP_CD,
    --                                                            	 PRNT_CUST_EVNT_SEC_ROLE_TYP_CD, ORIG_SPND_ID, SPND_PRE_CLNCL_IND
	--                                                               If the value chosen for CUST_TAX_ID is 11 characters long and has a 
	--                                                               hyphen in positions 4 and 7 of that value, then the value is set to NULL.
	--                                                               While identifying PRNT_TRIAL_ALIAS If the 4th and 7th positions of
    --                                                             	 'ACT_OTHR_EVNT_HRCHY(OTHR_EVNT_P_ID)' has a hyphen, use this field as  
	--                                                               the source value, Otherwise use  TRIAL_INFO.TRIAL_ALIAS
	--                                                               Added Error Handling Logic which writes the error information to 
	--                                                               the MasterRunLog table
	--    5-May-2016   Jeff Volz			      CHG0058433		 Removed CNTRY_CD as join condition between OEH and MPE table
	--																 Removed PROD_DTL_PRCNT as a criterion from product section updates
	--															     Changed logic in PRNT_EVNT_ID to use parent ID from the MPE table first, and if
	--																 that is null, then check OTHR_EVNT_P_ID from the OEH table and if does not match
	--																 a clinical trial alias format (XXX-XX-XXXX), then use OTHR_EVNT_P_ID.
	--																 Changed join logic when joining to PMPE table to use GCO_PARTY_XREF_VW instead
	--																 of COE/COVE/CCE.CUST_ID to avoid cases where customer ID is different
	--																 between spend and meeting records
	--																 Adjusted code to exclude records with multiple OTHR_EVNT_ID values to match on all 4
	--																 components of primary key
	--																 Added an additional term to COALESCE statement for LTS spend so that if 
	--																 neither PRNT_EVNT_STRT_DT nor SPND_TRVL_DPRT_DT is present, use SPND_PD_DT
	--																 so that transactions are not excluded due to NULL result in COALESCE statement.
	--	 18-Jul-2016   Jeff Volz				  CHG0773231		 Removing CNTRY_CD as join condition between meeting tables
	--															     Adding new field PRNT_EVNT_FNCTNL_OWNRSP to the output
	--	 10-Aug-2016   Jeff Volz				  CHG0782698		 Consolidated Spend Release 1.4
	--																 Adding new fields SPND_SRC_SEC_SYS_CD, SPND_SRC_VRSN_CD
	--   21-Nov-2016   Jeff Volz				  CHG0992263		 Consolidated Spend Release 1.5
	--																 Remove section for Reportable items via spend events
	--                                                               Correct mappings of event attendee counts to match design documentation
	--	 24-Mar-2017   Hanika Singh				  CHG1059642 		 Consolidated Spend Release 1.6
	--																 Correct system bug detected in source to target values defined for the 
	--																 SPND_GLBL_ID field for 3 of the four spend classification codes 
	--	 01-NOV-2017   Chandresh Chauhan		  CHG1153400		 Consolidated Spend R1.7
	--                                                               Added mapping for the new field SAP_INV_DOC_NBR
	--																 Added precedence logic to confirm successful completion of ETL jobs before 
	--																 running this procedure					 
	--	 10-Dec-2019	Nishith Raval			   CHG1527555		 GTR-1593 (Loxo Trial Format - Build Spend Info Stored Proc modification)
    --   13-Oct-2020    Chandresh Chauhan          CHG1658100        Modified GCO_OWNER Views from _VW to _GT_VW Sprint 9 2020 (GTR-3072)   
	--   05-Mar-2021    Anand Somaiya	           CHG1723747        Apply the same logic to source system 'AMX' as 'LTS in Step -1
	--																 Sprint 2 2021 (GTR-3339)    
	--   15-Jun-2021    Chandresh Chauhan          CHG1764289        Adjust Partial Refunds for AMEX: Transportation Update
	--																 Sprint 5 2021 (GTR-3551)
	--   20-Sep-2021    Chandresh Chauhan          CHG1802050        Adjust SPND_AMT for CVENT transaction for SPND_PRPS_CD like 'Food & Beverage%' 
	--																 Sprint 8 2021 (GTR-3730)
	--	 28-Jan-2022	Pratik Muliya			   CHG1863880		 There is data coming from SAP that has an incorrect: CUST_EVNT_ROLE_TYP_CD. 
	--	 															(GTR-4098 OffCycle Change Sprint 1 2021)
    --	 18-Nov-2022    Kiran RJ                   CHG1992923        Add in: EVNT_MTHD_CD and EVNT_DRTN_MNTS columns into spend_info
	--	 16-Jun-2023	Rahul Thakur			   CHG2094010		 Add in: ODS_LD_TMSTMP column into spend_info
	
	--=================================================================================================================

	--=================================================================================================================
	--   Step 1:  Load base spend information into SPND_INFO table
	--
	--   Special Rules/Considerations:
	--   1)    For LTS OR AMX (travel spend) records are selected based on the associated meeting
	--         start date if available, else the first depart date from the travel itinerary,
	--         else LTS event spend date
	--   2)    For spend assigned at the event level (Query number 2) spend amount is calculated in order to
	--         equally distribute the total spend among all participants in the meeting
	--         Note the calculation in the select statement
	--   3)    BEST_NON_PROD, BEST_NON_PROD_NM, BEST_EVNT_LOC, BEST_PRNT_EVNT_LOC were created to prevent 
	--         duplicates in the output table by selecting specific rows when unexpected multiples exist in source
	--   4)    When determining correct value for CUST_TAX_ID, the ID will not be populated 
	--         if all conditions below are met:
	--         a) Length of the Chosen value is 11
    --         b) There is a hyphen in positions 4 and 7
	--==================================================================================================================
	
    -- Insert initial logs
    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES (NULL, 'Spend Load', 'SPND_INFO', NOW(), current_database(), 'Process Started', 'dbo.BUILD_SPND_INFO_TBL', NULL, 'REPLACE');

    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
    VALUES (NULL, 'Spend Load', 'SPND_INFO', NOW(), current_database(), 'Check Customer/Spend/Material ETL Completion', 'dbo.BUILD_SPND_INFO_TBL', NULL, 'REPLACE');

    -- Verify process completion
    -- CALL dbo.verify_process_completion('Load Customer Datamart Tables', var_LOAD_STATUS);
    -- CALL dbo.verify_process_completion('Load Spend Datamart Tables', var_LOAD_STATUS_2);
    -- CALL dbo.verify_process_completion('Load Material Datamart Tables', var_LOAD_STATUS_3);

    -- Commit transaction
    COMMIT;
	
	var_LOAD_STATUS := 'COMPLETE';
	var_LOAD_STATUS_2 := 'COMPLETE';
	var_LOAD_STATUS_3 := 'COMPLETE';

    IF var_LOAD_STATUS = 'COMPLETE' AND var_LOAD_STATUS_2 = 'COMPLETE' AND var_LOAD_STATUS_3 = 'COMPLETE' THEN
        BEGIN
            -- Start transaction
            BEGIN
                -- Insert log
                INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                VALUES (NULL, 'Spend Load', 'SPND_INFO', NOW(), current_database(), 'Customer/Spend/Material ETL Completion Confirmed', 'dbo.BUILD_SPND_INFO_TBL', NULL, 'REPLACE');

                -- Get row count before load
                SELECT COUNT(spnd_id) INTO var_ROW_COUNT_BEFORE_LOAD FROM dbo.spnd_info;

                -- Insert log
                INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                VALUES (NULL, 'Spend Load', 'SPND_INFO', NOW(), current_database(), 'Number of records in SPND_INFO before load', 'dbo.BUILD_SPND_INFO_TBL', var_ROW_COUNT_BEFORE_LOAD::INTEGER, 'REPLACE');
				
				TRUNCATE TABLE dbo.BEST_NON_PROD;

				INSERT INTO dbo.BEST_NON_PROD (
					CNTCT_EVNT_ID,
					CNTRY_CD,
					SRC_SYS_CD,
					SRC_CMPNY_CD,
					PROD_ID,
					SRC_PROD_ID,
					PROD_TYP_CD,
					PROD_QTY
				)
				SELECT DISTINCT
					CNTCT_EVNT_ID,
					CNTRY_CD,
					SRC_SYS_CD,
					SRC_CMPNY_CD,
					COALESCE(PROD_ID, 'DUMMY_PROD_ID') AS PROD_ID,
					COALESCE(SRC_PROD_ID, 'DUMMY_SRC_PROD_ID') AS SRC_PROD_ID,
					PROD_TYP_CD,
					PROD_QTY
				FROM ACT_OWNER.ACT_CNTCT_EVNT_NON_PROD;
				
				TRUNCATE TABLE dbo.BEST_NON_PROD_NM;
				
				INSERT INTO dbo.BEST_NON_PROD_NM (
					PROD_ID,
					SRC_PROD_ID,
					PROD_NM
				)
				SELECT DISTINCT
					COALESCE(PROD_ID, 'DUMMY_PROD_ID') AS PROD_ID,
					COALESCE(SRC_PROD_ID, 'DUMMY_SRC_PROD_ID') AS SRC_PROD_ID,
					MAX(SRC_PROD_NM) AS PROD_NM
				FROM ACT_OWNER.ACT_CNTCT_EVNT_NON_PROD
				GROUP BY PROD_ID, SRC_PROD_ID;
				
				TRUNCATE TABLE dbo.BEST_EVNT_LOC;
				
				INSERT INTO dbo.BEST_EVNT_LOC (
					OTHR_EVNT_ID,
					SRC_SYS_CD,
					CNTRY_CD,
					SRC_CMPNY_CD,
					MIN_EVNT_LOC_ID
				)
				SELECT DISTINCT
					OTHR_EVNT_ID,
					SRC_SYS_CD,
					CNTRY_CD,
					SRC_CMPNY_CD,
					MIN(EVNT_LOC_ID) AS MIN_EVNT_LOC_ID
				FROM ACT_OWNER.ACT_OTHR_EVNT_LOC
				GROUP BY OTHR_EVNT_ID, SRC_SYS_CD, CNTRY_CD, SRC_CMPNY_CD;
				
				TRUNCATE TABLE dbo.BEST_PRNT_EVNT_LOC;
				
				INSERT INTO dbo.BEST_PRNT_EVNT_LOC (
					MTG_OR_PRGRM_EVNT_ID,
					CNTRY_CD,
					SRC_SYS_CD,
					SRC_CMPNY_CD,
					MIN_EVNT_LOC_ID
				)
				SELECT DISTINCT
					MTG_OR_PRGRM_EVNT_ID,
					CNTRY_CD,
					SRC_SYS_CD,
					SRC_CMPNY_CD,
					MIN(EVNT_LOC_ID) AS MIN_EVNT_LOC_ID
				FROM ACT_OWNER.ACT_MTG_OR_PRGRM_EVNT_LOC
				GROUP BY MTG_OR_PRGRM_EVNT_ID, CNTRY_CD, SRC_SYS_CD, SRC_CMPNY_CD;
				
				TRUNCATE TABLE dbo.SPND_INFO;
				
				-- ALTER INDEX CUST_IDX ON SPND_INFO DISABLE;
				-- ALTER INDEX SPND_ID_IDX ON SPND_INFO DISABLE;

				CREATE TEMPORARY TABLE temp_pmpe_parent (
				winner_cust_id VARCHAR(40)
				,mtg_or_prgrm_evnt_id VARCHAR(60)
				,src_sys_cd VARCHAR(20)
				,src_cmpny_cd VARCHAR(20)
				,cust_id VARCHAR(60)
				,cust_typ_cd VARCHAR(20)
				,cust_evnt_role_typ_cd VARCHAR(60)
				,cust_evnt_sec_role_typ_cd VARCHAR(265)
				,ods_ld_tmstmp DATE
				);

				INSERT INTO temp_pmpe_parent
				SELECT px.cust_id AS winner_cust_id
					,pmpe.mtg_or_prgrm_evnt_id
					,pmpe.src_sys_cd
					,pmpe.src_cmpny_cd
					,pmpe.cust_id
					,pmpe.cust_typ_cd
					,pmpe.cust_evnt_role_typ_cd
					,pmpe.cust_evnt_sec_role_typ_cd
					,pmpe.ods_ld_tmstmp
				FROM act_owner.act_prfsnl_mtg_or_prgrm_evnt AS pmpe
				LEFT OUTER JOIN gco_owner.gco_party_xref_gt_vw AS px ON px.orgnl_cust_id = pmpe.cust_id
					AND px.orgnl_party_rcrd_typ_cd = pmpe.cust_typ_cd;

				INSERT INTO dbo.spnd_info
				SELECT DISTINCT GPXV.CUST_ID AS CUST_ID
					,COALESCE(GPXV.PARTY_RCRD_TYP_CD, COE.CUST_TYP_CD) AS CUST_RCRD_TYP_CD
					,COE.CUST_ID AS ORIG_CUST_ID
					,CASE 
						WHEN CDOE.ALTRNT_ID_TYP_CD_1 IN (
								'Tax'
								,'Tax ID'
								)
							AND (
								SUBSTRING(CDOE.ALTRNT_ID_1, 4, 1) != '-'
								OR SUBSTRING(CDOE.ALTRNT_ID_1, 7, 1) != '-'
								OR LENGTH(CDOE.ALTRNT_ID_1) != 11
								)
							THEN CDOE.ALTRNT_ID_1
						WHEN CDOE.VIA_ALTRNT_ID_TYP_CD_1 IN (
								'Tax ID'
								,'TAX'
								,'VAT'
								)
							AND (
								SUBSTRING(CDOE.VIA_ALTRNT_ID_1, 4, 1) != '-'
								OR SUBSTRING(CDOE.VIA_ALTRNT_ID_1, 7, 1) != '-'
								OR LENGTH(CDOE.VIA_ALTRNT_ID_1) != 11
								)
							THEN CDOE.VIA_ALTRNT_ID_1
						WHEN CDOE.VIA_ALTRNT_ID_TYP_CD_2 IN (
								'Tax ID'
								,'TAX'
								,'VAT'
								)
							AND (
								SUBSTRING(CDOE.VIA_ALTRNT_ID_2, 4, 1) != '-'
								OR SUBSTRING(CDOE.VIA_ALTRNT_ID_2, 7, 1) != '-'
								OR LENGTH(CDOE.VIA_ALTRNT_ID_2) != 11
								)
							THEN CDOE.VIA_ALTRNT_ID_2
						WHEN CDOE.VIA_ALTRNT_ID_TYP_CD_3 IN (
								'Tax ID'
								,'TAX'
								,'VAT'
								)
							AND (
								SUBSTRING(CDOE.VIA_ALTRNT_ID_3, 4, 1) != '-'
								OR SUBSTRING(CDOE.VIA_ALTRNT_ID_3, 7, 1) != '-'
								OR LENGTH(CDOE.VIA_ALTRNT_ID_3) != 11
								)
							THEN CDOE.VIA_ALTRNT_ID_3
						WHEN CDOE.VIA_ALTRNT_ID_TYP_CD_4 IN (
								'Tax ID'
								,'TAX'
								,'VAT'
								)
							AND (
								SUBSTRING(CDOE.VIA_ALTRNT_ID_4, 4, 1) != '-'
								OR SUBSTRING(CDOE.VIA_ALTRNT_ID_4, 7, 1) != '-'
								OR LENGTH(CDOE.VIA_ALTRNT_ID_4) != 11
								)
							THEN CDOE.VIA_ALTRNT_ID_4
						WHEN CDOE.VIA_ALTRNT_ID_TYP_CD_5 IN (
								'Tax ID'
								,'TAX'
								,'VAT'
								)
							AND (
								SUBSTRING(CDOE.VIA_ALTRNT_ID_5, 4, 1) != '-'
								OR SUBSTRING(CDOE.VIA_ALTRNT_ID_5, 7, 1) != '-'
								OR LENGTH(CDOE.VIA_ALTRNT_ID_5) != 11
								)
							THEN CDOE.VIA_ALTRNT_ID_5
						ELSE NULL
						END AS CUST_TAX_ID
					,COE.CUST_OTHR_EVNT_ID AS CUST_EVNT_ID
					,COE.CUST_EVNT_ROLE_TYP_CD AS CUST_EVNT_ROLE_TYP_CD
					,COE.CUST_EVNT_SEC_ROLE_TYP_CD AS CUST_EVNT_SEC_ROLE_TYP_CD
					,OE.OTHR_EVNT_ID AS EVNT_ID
					,OE.ALT_EVNT_ID AS ALT_EVNT_ID
					,OE.EVENT_NM AS EVNT_NM
					,OE.EVENT_STS_CD AS EVNT_STS_CD
					,OE.EVNT_STRT_DT AS EVNT_STRT_DT
					,OE.EVNT_END_DT AS EVNT_END_DT
					,OE.EVENT_TYP_CD AS EVNT_TYP_CD
					,OE.EVENT_SUB_TYP_CD AS EVNT_SUB_TYP_CD
					,OEL.LOC_NM AS EVNT_LOC_NAME
					,OEL.LOC_ADRS_CITY AS EVNT_LOC_CITY
					,OEL.LOC_ADRS_RGN AS EVNT_LOC_RGN
					,OEL.LOC_ADRS_CNTRY AS EVNT_LOC_CNTRY_CD
					,CASE 
						WHEN CASE 
								WHEN (
										(
											SUBSTRING(OEH.OTHR_EVNT_P_ID, 4, 1) = '-'
											AND SUBSTRING(OEH.OTHR_EVNT_P_ID, 7, 1) = '-'
											)
										OR SUBSTRING(OEH.OTHR_EVNT_P_ID, 1, 4) = 'LOXO'
										)
									THEN OEH.OTHR_EVNT_P_ID
								ELSE TI.TRIAL_ALIAS
								END IS NOT NULL
							THEN OE.ALT_EVNT_ID
						ELSE NULL
						END AS EVNT_TRIAL_SITE_ID
					,NULL AS EVNT_PROD_ID_1
					,NULL AS EVNT_PROD_ID_2
					,NULL AS EVNT_PROD_ID_3
					,NULL AS EVNT_PROD_ID_4
					,NULL AS EVNT_PROD_ID_5
					,OEA.EVENT_NUM_LLY_ATT AS EVNT_LLY_ATT_CNT
					,OEA.EVENT_NUM_HCP_ATT AS EVNT_HCP_ATT_CNT
					,OEA.EVENT_NUM_NON_HCP_ATT AS EVNT_NON_HCP_ATT_CNT
					,OEA.EVENT_NUM_TTL_ATT AS EVNT_TOT_ATT_CNT
					,MPE_PARENT.PRGRM_DISPLAY_ID AS PRNT_PGM_DSPLY_ID
					,CASE 
						WHEN (
								(
									SUBSTRING(OEH.OTHR_EVNT_P_ID, 4, 1) = '-'
									AND SUBSTRING(OEH.OTHR_EVNT_P_ID, 7, 1) = '-'
									)
								OR SUBSTRING(OEH.OTHR_EVNT_P_ID, 1, 4) = 'LOXO'
								)
							THEN OEH.OTHR_EVNT_P_ID
						ELSE TI.TRIAL_ALIAS
						END AS PRNT_TRIAL_ALIAS
					,CASE 
						WHEN (
								SUBSTRING(OEH.OTHR_EVNT_P_ID, 4, 1) = '-'
								AND SUBSTRING(OEH.OTHR_EVNT_P_ID, 7, 1) = '-'
								)
							THEN NULL
						ELSE COALESCE(MPE_PARENT.MTG_OR_PRGRM_EVNT_ID, OEH.OTHR_EVNT_P_ID)
						END AS PRNT_EVNT_ID
					,MPE_PARENT.EVENT_NM AS PRNT_EVNT_NM
					,MPE_PARENT.EVNT_STRT_DT AS PRNT_EVNT_STRT_DT
					,MPE_PARENT.EVNT_END_DT AS PRNT_EVNT_END_DT
					,MPE_PARENT.EVENT_TYP_CD AS PRNT_EVNT_TYP_CD
					,MPE_PARENT.EVENT_SUB_TYP_CD AS PRNT_EVNT_SUB_TYP_CD
					,PMPE_PARENT.CUST_EVNT_ROLE_TYP_CD AS PRNT_CUST_EVNT_ROLE_TYP_CD
					,PMPE_PARENT.CUST_EVNT_SEC_ROLE_TYP_CD AS PRNT_CUST_EVNT_SEC_ROLE_TYP_CD
					,MPEL_PARENT.LOC_NM AS PRNT_EVNT_LOC_NAME
					,MPEL_PARENT.LOC_ADRS_CITY AS PRNT_EVNT_LOC_CITY
					,MPEL_PARENT.LOC_ADRS_RGN AS PRNT_EVNT_LOC_RGN
					,MPEL_PARENT.LOC_ADRS_CNTRY AS PRNT_EVNT_LOC_CNTRY_CD
					,MPE_PARENT.BRAND_DESC_TXT AS PRNT_EVNT_BRND
					,NULL AS PRNT_EVNT_PROD_ID_1
					,NULL AS PRNT_EVNT_PROD_ID_2
					,NULL AS PRNT_EVNT_PROD_ID_3
					,NULL AS PRNT_EVNT_PROD_ID_4
					,NULL AS PRNT_EVNT_PROD_ID_5
					,MPE_PARENT.SRC_SYS_CD AS PRNT_SRC_SYS_CD
					,OE.GLBL_ID AS SPND_GLBL_ID
					,COES.SRC_SYS_CD || '-' || COES.CNTRY_CD || '-' || COES.CUST_OTHR_EVNT_SPND_ID AS SPND_ID
					,COES.CUST_OTHR_EVNT_SPND_ID AS ORIG_SPND_ID
					,COES.SPND_ALT_ID AS SPND_ALT_ID
					,COES.SPND_PURPOSE_CD AS SPND_PRPS_CD
					,COES.SPND_SCNDRY_PURPOSE_CD AS SPND_SCND_PRPS_CD
					,COES.SPND_TYP_CD AS SPND_TYP_CD
					,COES.SPND_AMT AS SPND_AMT
					,COES.SPND_PD_DT AS SPND_PD_DT
					,CASE 
						WHEN COALESCE(OEA.EVENT_NUM_HCP_ATT, 1) >= 1
							THEN ((COES.SPND_AMT * COALESCE(OEA.EVENT_NUM_TTL_ATT, 1)) - (COES.SPND_AMT * COALESCE(OEA.EVENT_NUM_LLY_ATT, 0))) / COALESCE(OEA.EVENT_NUM_HCP_ATT, 1)
						WHEN OEA.EVENT_NUM_HCP_ATT = 0
							THEN 0
						END AS SPND_REALOC_AMT
					,COES.SPND_CRNCY AS SPND_CRNCY_CD
					,COES.SPND_COST_CENTER AS SPND_COST_CTR
					,COES.SPND_COST_ELEMENT AS SPND_COST_ELMNT
					,COES.SRC_SYS_CD AS SPND_SRC_SYS_CD
					,'Spend assigned directly to customer' AS SPND_CTGRY_DESC
					,CASE 
						WHEN PCCC.COST_CENTER IS NOT NULL
							THEN 'Y'
						ELSE NULL
						END AS SPND_PRE_CLNCL_IND
					,NULL AS SPND_LOC_NAME
					,COSTD.SPND_TRVL_DTL_CITY AS SPND_LOC_CITY
					,COSTD.SPND_TRVL_DTL_RGN AS SPND_LOC_RGN
					,COSTD.SPND_TRVL_DTL_CNTRY AS SPND_LOC_CNTRY_CD
					,COSTD.SPND_TRVL_DPRT_DT AS SPND_TRVL_DPRT_DT
					,NULL AS NON_PROD_ID
					,NULL AS SRC_PROD_ID
					,CAST(NULL AS INTEGER) AS NON_PROD_QTY
					,NULL AS NON_PROD_NM
					,NULL AS NON_PROD_TYP_CD
					,MPE_PARENT.EVENT_FNCTNL_OWNRSP AS PRNT_EVNT_FNCTNL_OWNRSP
					,COES.SEC_SRC_SYS_CD AS SPND_SRC_SEC_SYS_CD
					,OE.SRC_VRSN_CD AS SPND_SRC_VRSN_CD
					,CASE 
						WHEN COES.SRC_SYS_CD = 'SAP'
							AND COES.CUST_OTHR_EVNT_SPND_ID LIKE '%-%'
							THEN TRIM(SUBSTRING(COES.CUST_OTHR_EVNT_SPND_ID FROM 1 FOR POSITION('-' IN COES.CUST_OTHR_EVNT_SPND_ID) - 1))
						ELSE NULL
						END AS SAP_INV_DOC_NBR
					,NULL AS EVNT_MTHD_CD
					,NULL AS EVNT_DRTN_MNTS
					,(
						SELECT MAX(LastUpdateDate)
						FROM (
							VALUES (OE.ODS_LD_TMSTMP)
								,(COE.ODS_LD_TMSTMP)
								,(COES.ODS_LD_TMSTMP)
								,(OEA.ODS_LD_TMSTMP)
								,(CDOE.ODS_LD_TMSTMP)
								,(OEL.ODS_LD_TMSTMP)
								,(OEH.ODS_LD_TMSTMP)
								,(MPE_PARENT.ODS_LD_TMSTMP)
								,(PMPE_PARENT.ODS_LD_TMSTMP)
								,(MPEL_PARENT.ODS_LD_TMSTMP)
								,(COSTD.ODS_LD_TMSTMP)
							) AS UpdateDate(LastUpdateDate)
						) AS ODS_LD_TMSTMP
				FROM ACT_OWNER.ACT_OTHR_EVNT OE
				INNER JOIN ACT_OWNER.ACT_CUST_OTHR_EVNT COE ON COE.OTHR_EVNT_ID = OE.OTHR_EVNT_ID
					AND COE.SRC_SYS_CD = OE.SRC_SYS_CD
					AND COE.SRC_CMPNY_CD = OE.SRC_CMPNY_CD
					AND COE.CNTRY_CD = OE.CNTRY_CD
				LEFT OUTER JOIN GCO_OWNER.GCO_PARTY_XREF_GT_VW GPXV ON GPXV.ORGNL_CUST_ID = COE.CUST_ID
					AND GPXV.PARTY_RCRD_TYP_CD = COE.CUST_TYP_CD
				INNER JOIN ACT_OWNER.ACT_CUST_OTHR_EVNT_SPND COES ON COES.CUST_OTHR_EVNT_ID = COE.CUST_OTHR_EVNT_ID
					AND COES.SRC_SYS_CD = COE.SRC_SYS_CD
					AND COES.SRC_CMPNY_CD = COE.SRC_CMPNY_CD
					AND COES.CNTRY_CD = COE.CNTRY_CD
				LEFT OUTER JOIN ACT_OWNER.ACT_OTHR_EVNT_ATT OEA ON OEA.OTHR_EVNT_ID = OE.OTHR_EVNT_ID
					AND OEA.SRC_SYS_CD = OE.SRC_SYS_CD
					AND OEA.CNTRY_CD = OE.CNTRY_CD
					AND OEA.SRC_CMPNY_CD = OE.SRC_CMPNY_CD
				LEFT OUTER JOIN ACT_OWNER.ACT_CUST_DTL_OTHR_EVNT CDOE ON COE.CUST_OTHR_EVNT_ID = CDOE.CUST_OTHR_EVNT_ID
					AND COE.SRC_SYS_CD = CDOE.SRC_SYS_CD
					AND COE.SRC_CMPNY_CD = CDOE.SRC_CMPNY_CD
					AND COE.CNTRY_CD = CDOE.CNTRY_CD
				LEFT OUTER JOIN DBO.BEST_EVNT_LOC BEL ON BEL.OTHR_EVNT_ID = OE.OTHR_EVNT_ID
					AND BEL.SRC_SYS_CD = OE.SRC_SYS_CD
					AND BEL.CNTRY_CD = OE.CNTRY_CD
					AND BEL.SRC_CMPNY_CD = OE.SRC_CMPNY_CD
				LEFT OUTER JOIN ACT_OWNER.ACT_OTHR_EVNT_LOC OEL ON OEL.EVNT_LOC_ID = BEL.MIN_EVNT_LOC_ID
					AND OEL.OTHR_EVNT_ID = BEL.OTHR_EVNT_ID
					AND OEL.SRC_SYS_CD = BEL.SRC_SYS_CD
					AND OEL.SRC_CMPNY_CD = BEL.SRC_CMPNY_CD
					AND OEL.CNTRY_CD = BEL.CNTRY_CD
				LEFT OUTER JOIN ACT_OWNER.ACT_OTHR_EVNT_HRCHY OEH ON OE.OTHR_EVNT_ID = OEH.OTHR_EVNT_C_ID
					AND OE.CNTRY_CD = OEH.CNTRY_CD
					AND OE.SRC_SYS_CD = OEH.SRC_SYS_CD
					AND OE.SRC_CMPNY_CD = OEH.SRC_CMPNY_CD
				LEFT OUTER JOIN ACT_OWNER.ACT_MTG_OR_PRGRM_EVNT MPE_PARENT ON OEH.OTHR_EVNT_P_ID = MPE_PARENT.MTG_OR_PRGRM_EVNT_ID
					AND OEH.PRNT_SRC_SYS_CD = MPE_PARENT.SRC_SYS_CD
					AND OEH.PRNT_SRC_CMPNY_CD = MPE_PARENT.SRC_CMPNY_CD
				LEFT OUTER JOIN temp_pmpe_parent AS PMPE_PARENT ON MPE_PARENT.MTG_OR_PRGRM_EVNT_ID = PMPE_PARENT.MTG_OR_PRGRM_EVNT_ID
					AND MPE_PARENT.SRC_SYS_CD = PMPE_PARENT.SRC_SYS_CD
					AND MPE_PARENT.SRC_CMPNY_CD = PMPE_PARENT.SRC_CMPNY_CD
					AND GPXV.CUST_ID = PMPE_PARENT.WINNER_CUST_ID
				LEFT OUTER JOIN DBO.BEST_PRNT_EVNT_LOC BPEL ON MPE_PARENT.MTG_OR_PRGRM_EVNT_ID = BPEL.MTG_OR_PRGRM_EVNT_ID
					AND MPE_PARENT.SRC_SYS_CD = BPEL.SRC_SYS_CD
					AND MPE_PARENT.SRC_CMPNY_CD = BPEL.SRC_CMPNY_CD
				LEFT OUTER JOIN ACT_OWNER.ACT_MTG_OR_PRGRM_EVNT_LOC MPEL_PARENT ON MPEL_PARENT.EVNT_LOC_ID = BPEL.MIN_EVNT_LOC_ID
					AND MPEL_PARENT.MTG_OR_PRGRM_EVNT_ID = BPEL.MTG_OR_PRGRM_EVNT_ID
					AND MPEL_PARENT.SRC_SYS_CD = BPEL.SRC_SYS_CD
					AND MPEL_PARENT.SRC_CMPNY_CD = BPEL.SRC_CMPNY_CD
				LEFT OUTER JOIN ACT_OWNER.ACT_CUST_OTHR_SPND_TRVL_DTL COSTD ON COES.CUST_OTHR_EVNT_SPND_ID = COSTD.CUST_OTHR_EVNT_SPND_ID
					AND COES.CNTRY_CD = COSTD.CNTRY_CD
					AND COES.SRC_SYS_CD = COSTD.SRC_SYS_CD
					AND COES.SRC_CMPNY_CD = COSTD.SRC_CMPNY_CD
				LEFT OUTER JOIN DBO.TRIAL_INFO TI ON OEH.OTHR_EVNT_P_ID = TI.TRIAL_ALIAS
				LEFT OUTER JOIN dbo.PRE_CLIN_COST_CTRS PCCC ON PCCC.COST_CENTER = COES.SPND_COST_CENTER
				WHERE CAST(CASE 
							WHEN (
									COES.SRC_SYS_CD = 'LTS'
									OR COES.SRC_SYS_CD = 'AMX'
									)
								THEN COALESCE(MPE_PARENT.EVNT_STRT_DT, COSTD.SPND_TRVL_DPRT_DT, COES.SPND_PD_DT)
							ELSE COES.SPND_PD_DT
							END AS DATE) >= CAST(par_INPT_RPRTNG_PRD_STRT AS DATE)
					AND NOT EXISTS (
						SELECT 1
						FROM ACT_OWNER.ACT_CUST_OTHR_SPND_TRVL_DTL TRVL_IN
						WHERE TRVL_IN.CUST_OTHR_EVNT_SPND_ID = COES.CUST_OTHR_EVNT_SPND_ID
							AND TRVL_IN.CUST_OTHR_SPND_TRVL_DTL_ID < COSTD.CUST_OTHR_SPND_TRVL_DTL_ID
						)
					AND NOT EXISTS (
						SELECT 1
						FROM ACT_OWNER.ACT_OTHR_EVNT OE2
						WHERE OE.OTHR_EVNT_ID = OE2.OTHR_EVNT_ID
							AND OE.SRC_SYS_CD = OE2.SRC_SYS_CD
							AND OE.SRC_CMPNY_CD = OE2.SRC_CMPNY_CD
							AND OE.CNTRY_CD = OE2.CNTRY_CD
							AND OE.EVNT_STRT_DT < OE2.EVNT_STRT_DT
						);
	
				INSERT INTO dbo.spnd_info
				SELECT GPXV.CUST_ID AS CUST_ID
					,COALESCE(GPXV.PARTY_RCRD_TYP_CD, COE.CUST_TYP_CD) AS CUST_RCRD_TYP_CD
					,COE.CUST_ID AS ORIG_CUST_ID
					,NULL AS CUST_TAX_ID
					,COE.CUST_OTHR_EVNT_ID AS CUST_EVNT_ID
					,COE.CUST_EVNT_ROLE_TYP_CD AS CUST_EVNT_ROLE_TYP_CD
					,COE.CUST_EVNT_SEC_ROLE_TYP_CD AS CUST_EVNT_SEC_ROLE_TYP_CD
					,OE.OTHR_EVNT_ID AS EVNT_ID
					,OE.ALT_EVNT_ID AS ALT_EVNT_ID
					,OE.EVENT_NM AS EVNT_NM
					,OE.EVENT_STS_CD AS EVNT_STS_CD
					,OE.EVNT_STRT_DT AS EVNT_STRT_DT
					,OE.EVNT_END_DT AS EVNT_END_DT
					,OE.EVENT_TYP_CD AS EVNT_TYP_CD
					,OE.EVENT_SUB_TYP_CD AS EVNT_SUB_TYP_CD
					,OEL.LOC_NM AS EVNT_LOC_NAME
					,OEL.LOC_ADRS_CITY AS EVNT_LOC_CITY
					,OEL.LOC_ADRS_RGN AS EVNT_LOC_RGN
					,OEL.LOC_ADRS_CNTRY AS EVNT_LOC_CNTRY_CD
					,NULL AS EVNT_TRIAL_SITE_ID
					,NULL AS EVNT_PROD_ID_1
					,NULL AS EVNT_PROD_ID_2
					,NULL AS EVNT_PROD_ID_3
					,NULL AS EVNT_PROD_ID_4
					,NULL AS EVNT_PROD_ID_5
					,OEA.EVENT_NUM_LLY_ATT AS EVNT_LLY_ATT_CNT
					,OEA.EVENT_NUM_HCP_ATT AS EVNT_HCP_ATT_CNT
					,OEA.EVENT_NUM_NON_HCP_ATT AS EVNT_NON_HCP_ATT_CNT
					,OEA.EVENT_NUM_TTL_ATT AS EVNT_TOT_ATT_CNT
					,NULL AS PRNT_PGM_DSPLY_ID
					,NULL AS PRNT_TRIAL_ALIAS
					,MPE_PARENT.MTG_OR_PRGRM_EVNT_ID AS PRNT_EVNT_ID
					,MPE_PARENT.EVENT_NM AS PRNT_EVNT_NM
					,MPE_PARENT.EVNT_STRT_DT AS PRNT_EVNT_STRT_DT
					,MPE_PARENT.EVNT_END_DT AS PRNT_EVNT_END_DT
					,MPE_PARENT.EVENT_TYP_CD AS PRNT_EVNT_TYP_CD
					,MPE_PARENT.EVENT_SUB_TYP_CD AS PRNT_EVNT_SUB_TYP_CD
					,PMPE_PARENT.CUST_EVNT_ROLE_TYP_CD AS PRNT_CUST_EVNT_ROLE_TYP_CD
					,PMPE_PARENT.CUST_EVNT_SEC_ROLE_TYP_CD AS PRNT_CUST_EVNT_SEC_ROLE_TYP_CD
					,MPEL_PARENT.LOC_NM AS PRNT_EVNT_LOC_NAME
					,MPEL_PARENT.LOC_ADRS_CITY AS PRNT_EVNT_LOC_CITY
					,MPEL_PARENT.LOC_ADRS_RGN AS PRNT_EVNT_LOC_RGN
					,MPEL_PARENT.LOC_ADRS_CNTRY AS PRNT_EVNT_LOC_CNTRY_CD
					,MPE_PARENT.BRAND_DESC_TXT AS PRNT_EVNT_BRND
					,NULL AS PRNT_EVNT_PROD_ID_1
					,NULL AS PRNT_EVNT_PROD_ID_2
					,NULL AS PRNT_EVNT_PROD_ID_3
					,NULL AS PRNT_EVNT_PROD_ID_4
					,NULL AS PRNT_EVNT_PROD_ID_5
					,MPE_PARENT.SRC_SYS_CD AS PRNT_SRC_SYS_CD
					,OE.GLBL_ID AS SPND_GLBL_ID
					,CONCAT (
						OES.SRC_SYS_CD
						,'-'
						,OES.CNTRY_CD
						,'-'
						,OES.OTHR_EVNT_SPND_ID
						,'-'
						,COE.CUST_OTHR_EVNT_ID
						) AS SPND_ID
					,OES.OTHR_EVNT_SPND_ID AS ORIG_SPND_ID
					,OES.SPND_ALT_ID AS SPND_ALT_ID
					,OES.SPND_PURPOSE_CD AS SPND_PRPS_CD
					,OES.SPND_SCNDRY_PURPOSE_CD AS SPND_SCND_PRPS_CD
					,OES.SPND_TYP_CD AS SPND_TYP_CD
					,CASE 
						WHEN COALESCE(OEA.EVENT_NUM_TTL_ATT, 0) > 0
							THEN OES.SPND_AMT / OEA.EVENT_NUM_TTL_ATT
						END AS SPND_AMT
					,OES.SPND_PD_DT AS SPND_PD_DT
					,CASE 
						WHEN COALESCE(OEA.EVENT_NUM_HCP_ATT, 1) >= 1
							THEN (OES.SPND_AMT - ((OES.SPND_AMT / COALESCE(OEA.EVENT_NUM_TTL_ATT, 1)) * COALESCE(OEA.EVENT_NUM_LLY_ATT, 0))) / COALESCE(OEA.EVENT_NUM_HCP_ATT, 1)
						WHEN OEA.EVENT_NUM_HCP_ATT = 0
							THEN 0
						END AS SPND_REALOC_AMT
					,OES.SPND_CRNCY AS SPND_CRNCY_CD
					,OES.SPND_COST_CENTER AS SPND_COST_CTR
					,OES.SPND_COST_ELEMENT AS SPND_COST_ELMNT
					,OES.SRC_SYS_CD AS SPND_SRC_SYS_CD
					,'Spend assigned at the event level' AS SPND_CTGRY_DESC
					,CASE 
						WHEN PCCC.COST_CENTER IS NOT NULL
							THEN 'Y'
						ELSE NULL
						END AS SPND_PRE_CLNCL_IND
					,NULL AS SPND_LOC_NAME
					,NULL AS SPND_LOC_CITY
					,NULL AS SPND_LOC_RGN
					,NULL AS SPND_LOC_CNTRY_CD
					,NULL AS SPND_TRVL_DPRT_DT
					,NULL AS NON_PROD_ID
					,NULL AS SRC_PROD_ID
					,NULL AS NON_PROD_QTY
					,NULL AS NON_PROD_NM
					,NULL AS NON_PROD_TYP_CD
					,MPE_PARENT.EVENT_FNCTNL_OWNRSP AS PRNT_EVNT_FNCTNL_OWNRSP
					,OES.SEC_SRC_SYS_CD AS SPND_SRC_SEC_SYS_CD
					,OE.SRC_VRSN_CD AS SPND_SRC_VRSN_CD
					,NULL AS SAP_INV_DOC_NBR
					,NULL AS EVNT_MTHD_CD
					,NULL AS EVNT_DRTN_MNTS
					,(
						SELECT MAX(LastUpdateDate)
						FROM (
							VALUES (OE.ODS_LD_TMSTMP)
								,(COE.ODS_LD_TMSTMP)
								,(OES.ODS_LD_TMSTMP)
								,(OEA.ODS_LD_TMSTMP)
								,(OEL.ODS_LD_TMSTMP)
								,(MPE_PARENT.ODS_LD_TMSTMP)
								,(PMPE_PARENT.ODS_LD_TMSTMP)
								,(MPEL_PARENT.ODS_LD_TMSTMP)
							) AS UpdateDate(LastUpdateDate)
						) AS ODS_LD_TMSTMP
				FROM ACT_OWNER.ACT_OTHR_EVNT OE
				INNER JOIN ACT_OWNER.ACT_CUST_OTHR_EVNT COE ON COE.OTHR_EVNT_ID = OE.OTHR_EVNT_ID
					AND COE.SRC_SYS_CD = OE.SRC_SYS_CD
					AND COE.CNTRY_CD = OE.CNTRY_CD
					AND COE.SRC_CMPNY_CD = OE.SRC_CMPNY_CD
				LEFT OUTER JOIN GCO_OWNER.GCO_PARTY_XREF_GT_VW GPXV ON GPXV.ORGNL_CUST_ID = COE.CUST_ID
					AND GPXV.PARTY_RCRD_TYP_CD = COE.CUST_TYP_CD
				INNER JOIN ACT_OWNER.ACT_OTHR_EVNT_SPND OES ON OES.OTHR_EVNT_ID = OE.OTHR_EVNT_ID
					AND OES.SRC_SYS_CD = OE.SRC_SYS_CD
					AND OES.CNTRY_CD = OE.CNTRY_CD
					AND OES.SRC_CMPNY_CD = OE.SRC_CMPNY_CD
				LEFT OUTER JOIN ACT_OWNER.ACT_OTHR_EVNT_ATT OEA ON OEA.OTHR_EVNT_ID = OE.OTHR_EVNT_ID
					AND OEA.SRC_SYS_CD = OE.SRC_SYS_CD
					AND OEA.CNTRY_CD = OE.CNTRY_CD
					AND OEA.SRC_CMPNY_CD = OE.SRC_CMPNY_CD
				LEFT OUTER JOIN DBO.BEST_EVNT_LOC BEL ON BEL.OTHR_EVNT_ID = OE.OTHR_EVNT_ID
					AND BEL.SRC_SYS_CD = OE.SRC_SYS_CD
					AND BEL.CNTRY_CD = OE.CNTRY_CD
					AND BEL.SRC_CMPNY_CD = OE.SRC_CMPNY_CD
				LEFT OUTER JOIN ACT_OWNER.ACT_OTHR_EVNT_LOC OEL ON OEL.EVNT_LOC_ID = BEL.MIN_EVNT_LOC_ID
					AND OEL.OTHR_EVNT_ID = BEL.OTHR_EVNT_ID
					AND OEL.SRC_SYS_CD = BEL.SRC_SYS_CD
					AND OEL.SRC_CMPNY_CD = BEL.SRC_CMPNY_CD
					AND OEL.CNTRY_CD = BEL.CNTRY_CD
				LEFT OUTER JOIN ACT_OWNER.ACT_MTG_OR_PRGRM_EVNT MPE_PARENT ON MPE_PARENT.PRGRM_DISPLAY_ID = OE.ALT_EVNT_ID
					AND MPE_PARENT.PRGRM_DISPLAY_ID IS NOT NULL
				LEFT OUTER JOIN temp_pmpe_parent AS PMPE_PARENT ON MPE_PARENT.MTG_OR_PRGRM_EVNT_ID = PMPE_PARENT.MTG_OR_PRGRM_EVNT_ID
					AND MPE_PARENT.SRC_SYS_CD = PMPE_PARENT.SRC_SYS_CD
					AND MPE_PARENT.SRC_CMPNY_CD = PMPE_PARENT.SRC_CMPNY_CD
					AND GPXV.CUST_ID = PMPE_PARENT.WINNER_CUST_ID
				LEFT OUTER JOIN DBO.BEST_PRNT_EVNT_LOC BPEL ON MPE_PARENT.MTG_OR_PRGRM_EVNT_ID = BPEL.MTG_OR_PRGRM_EVNT_ID
					AND MPE_PARENT.SRC_SYS_CD = BPEL.SRC_SYS_CD
					AND MPE_PARENT.SRC_CMPNY_CD = BPEL.SRC_CMPNY_CD
				LEFT OUTER JOIN ACT_OWNER.ACT_MTG_OR_PRGRM_EVNT_LOC MPEL_PARENT ON MPEL_PARENT.EVNT_LOC_ID = BPEL.MIN_EVNT_LOC_ID
					AND MPEL_PARENT.MTG_OR_PRGRM_EVNT_ID = BPEL.MTG_OR_PRGRM_EVNT_ID
					AND MPEL_PARENT.SRC_SYS_CD = BPEL.SRC_SYS_CD
					AND MPEL_PARENT.SRC_CMPNY_CD = BPEL.SRC_CMPNY_CD
				LEFT OUTER JOIN dbo.PRE_CLIN_COST_CTRS PCCC ON PCCC.COST_CENTER = OES.SPND_COST_CENTER
				WHERE CAST(OES.SPND_PD_DT AS DATE) >= CAST(par_INPT_RPRTNG_PRD_STRT AS DATE)
					AND OES.SRC_SYS_CD = 'ERS';
	
				INSERT INTO dbo.spnd_info
				SELECT GPXV.CUST_ID AS CUST_ID
					,COALESCE(GPXV.PARTY_RCRD_TYP_CD, COVE.CUST_TYP_CD) AS CUST_RCRD_TYP_CD
					,COVE.CUST_ID AS ORIG_CUST_ID
					,NULL AS CUST_TAX_ID
					,COVE.CUST_OTHR_VAL_EVNT_ID AS CUST_EVNT_ID
					,COVE.CUST_VALUE_EVNT_ROLE_TYP_CD AS CUST_EVNT_ROLE_TYP_CD
					,COVE.CUST_VAL_EVNT_SEC_ROLE_TYP_CD AS CUST_EVNT_SEC_ROLE_TYP_CD
					,OE.OTHR_EVNT_ID AS EVNT_ID
					,OE.ALT_EVNT_ID AS ALT_EVNT_ID
					,OE.EVENT_NM AS EVNT_NM
					,OE.EVENT_STS_CD AS EVNT_STS_CD
					,OE.EVNT_STRT_DT AS EVNT_STRT_DT
					,OE.EVNT_END_DT AS EVNT_END_DT
					,OE.EVENT_TYP_CD AS EVNT_TYP_CD
					,OE.EVENT_SUB_TYP_CD AS EVNT_SUB_TYP_CD
					,OEL.LOC_NM AS EVNT_LOC_NAME
					,OEL.LOC_ADRS_CITY AS EVNT_LOC_CITY
					,OEL.LOC_ADRS_RGN AS EVNT_LOC_RGN
					,OEL.LOC_ADRS_CNTRY AS EVNT_LOC_CNTRY_CD
					,NULL AS EVNT_TRIAL_SITE_ID
					,NULL AS EVNT_PROD_ID_1
					,NULL AS EVNT_PROD_ID_2
					,NULL AS EVNT_PROD_ID_3
					,NULL AS EVNT_PROD_ID_4
					,NULL AS EVNT_PROD_ID_5
					,OEA.EVENT_NUM_LLY_ATT AS EVNT_LLY_ATT_CNT
					,OEA.EVENT_NUM_HCP_ATT AS EVNT_HCP_ATT_CNT
					,OEA.EVENT_NUM_NON_HCP_ATT AS EVNT_NON_HCP_ATT_CNT
					,OEA.EVENT_NUM_TTL_ATT AS EVNT_TOT_ATT_CNT
					,NULL AS PRNT_PGM_DSPLY_ID
					,NULL AS PRNT_TRIAL_ALIAS
					,MPE_PARENT.MTG_OR_PRGRM_EVNT_ID AS PRNT_EVNT_ID
					,MPE_PARENT.EVENT_NM AS PRNT_EVNT_NM
					,MPE_PARENT.EVNT_STRT_DT AS PRNT_EVNT_STRT_DT
					,MPE_PARENT.EVNT_END_DT AS PRNT_EVNT_END_DT
					,MPE_PARENT.EVENT_TYP_CD AS PRNT_EVNT_TYP_CD
					,MPE_PARENT.EVENT_SUB_TYP_CD AS PRNT_EVNT_SUB_TYP_CD
					,PMPE_PARENT.CUST_EVNT_ROLE_TYP_CD AS PRNT_CUST_EVNT_ROLE_TYP_CD
					,PMPE_PARENT.CUST_EVNT_SEC_ROLE_TYP_CD AS PRNT_CUST_EVNT_SEC_ROLE_TYP_CD
					,MPEL_PARENT.LOC_NM AS PRNT_EVNT_LOC_NAME
					,MPEL_PARENT.LOC_ADRS_CITY AS PRNT_EVNT_LOC_CITY
					,MPEL_PARENT.LOC_ADRS_RGN AS PRNT_EVNT_LOC_RGN
					,MPEL_PARENT.LOC_ADRS_CNTRY AS PRNT_EVNT_LOC_CNTRY_CD
					,MPE_PARENT.BRAND_DESC_TXT AS PRNT_EVNT_BRND
					,NULL AS PRNT_EVNT_PROD_ID_1
					,NULL AS PRNT_EVNT_PROD_ID_2
					,NULL AS PRNT_EVNT_PROD_ID_3
					,NULL AS PRNT_EVNT_PROD_ID_4
					,NULL AS PRNT_EVNT_PROD_ID_5
					,MPE_PARENT.SRC_SYS_CD AS PRNT_SRC_SYS_CD
					,OE.GLBL_ID AS SPND_GLBL_ID
					,COEV.SRC_SYS_CD || '-' || COEV.CNTRY_CD || '-' || COEV.CUST_OTHR_EVNT_VAL_ID AS SPND_ID
					,COEV.CUST_OTHR_EVNT_VAL_ID AS ORIG_SPND_ID
					,COEV.VALUE_ALT_ID AS SPND_ALT_ID
					,COEV.VALUE_PURPOSE_CD AS SPND_PRPS_CD
					,COEV.VALUE_PURPOSE_SECONDARY_CD AS SPND_SCND_PRPS_CD
					,COEV.VALUE_TYP_CD AS SPND_TYP_CD
					,COEV.VALUE_AMT AS SPND_AMT
					,CAST(COEV.VALUE_DT_PD AS DATE) AS SPND_PD_DT
					,CASE 
						WHEN COALESCE(OEA.EVENT_NUM_HCP_ATT, 1) >= 1
							THEN ((COEV.VALUE_AMT * COALESCE(OEA.EVENT_NUM_TTL_ATT, 1)) - (COEV.VALUE_AMT * COALESCE(OEA.EVENT_NUM_LLY_ATT, 0))) / COALESCE(OEA.EVENT_NUM_HCP_ATT, 1)
						WHEN OEA.EVENT_NUM_HCP_ATT = 0
							THEN 0
						END AS SPND_REALOC_AMT
					,COEV.VALUE_CRNCY AS SPND_CRNCY_CD
					,COEV.VALUE_COST_CENTER AS SPND_COST_CTR
					,COEV.VALUE_COST_ELEMENT AS SPND_COST_ELMNT
					,COEV.SRC_SYS_CD AS SPND_SRC_SYS_CD
					,'ToV assigned directly to customer' AS SPND_CTGRY_DESC
					,CASE 
						WHEN PCCC.COST_CENTER IS NOT NULL
							THEN 'Y'
						ELSE NULL
						END AS SPND_PRE_CLNCL_IND
					,NULL AS SPND_LOC_NAME
					,NULL AS SPND_LOC_CITY
					,NULL AS SPND_LOC_RGN
					,NULL AS SPND_LOC_CNTRY_CD
					,NULL AS SPND_TRVL_DPRT_DT
					,NULL AS NON_PROD_ID
					,NULL AS SRC_PROD_ID
					,NULL AS NON_PROD_QTY
					,NULL AS NON_PROD_NM
					,NULL AS NON_PROD_TYP_CD
					,MPE_PARENT.EVENT_FNCTNL_OWNRSP AS PRNT_EVNT_FNCTNL_OWNRSP
					,NULL AS SPND_SRC_SEC_SYS_CD
					,OE.SRC_VRSN_CD AS SPND_SRC_VRSN_CD
					,NULL AS SAP_INV_DOC_NBR
					,NULL AS EVNT_MTHD_CD
					,NULL AS EVNT_DRTN_MNTS
					,(
						SELECT MAX(LastUpdateDate)
						FROM (
							VALUES (OE.ODS_LD_TMSTMP)
								,(COVE.ODS_LD_TMSTMP)
								,(COEV.ODS_LD_TMSTMP)
								,(OEA.ODS_LD_TMSTMP)
								,(OEL.ODS_LD_TMSTMP)
								,(OEH.ODS_LD_TMSTMP)
								,(MPE_PARENT.ODS_LD_TMSTMP)
								,(PMPE_PARENT.ODS_LD_TMSTMP)
								,(MPEL_PARENT.ODS_LD_TMSTMP)
							) AS UpdateDate(LastUpdateDate)
						) AS ODS_LD_TMSTMP
				FROM ACT_OWNER.ACT_OTHR_EVNT OE
				INNER JOIN ACT_OWNER.ACT_CUST_OTHR_VAL_EVNT COVE ON OE.OTHR_EVNT_ID = COVE.OTHR_EVNT_ID
					AND OE.SRC_SYS_CD = COVE.SRC_SYS_CD
					AND OE.CNTRY_CD = COVE.CNTRY_CD
				LEFT OUTER JOIN GCO_OWNER.GCO_PARTY_XREF_GT_VW GPXV ON COVE.CUST_ID = GPXV.ORGNL_CUST_ID
					AND COVE.CUST_ID IS NOT NULL
				INNER JOIN ACT_OWNER.ACT_CUST_OTHR_EVNT_VAL COEV ON COEV.CUST_OTHR_VAL_EVNT_ID = COVE.CUST_OTHR_VAL_EVNT_ID
					AND COEV.SRC_SYS_CD = COVE.SRC_SYS_CD
					AND COEV.CNTRY_CD = COVE.CNTRY_CD
				LEFT OUTER JOIN ACT_OWNER.ACT_OTHR_EVNT_ATT OEA ON OEA.OTHR_EVNT_ID = OE.OTHR_EVNT_ID
					AND OEA.SRC_SYS_CD = OE.SRC_SYS_CD
					AND OEA.CNTRY_CD = OE.CNTRY_CD
					AND OEA.SRC_CMPNY_CD = OE.SRC_CMPNY_CD
				LEFT OUTER JOIN DBO.BEST_EVNT_LOC BEL ON BEL.OTHR_EVNT_ID = OE.OTHR_EVNT_ID
					AND BEL.SRC_SYS_CD = OE.SRC_SYS_CD
					AND BEL.CNTRY_CD = OE.CNTRY_CD
					AND BEL.SRC_CMPNY_CD = OE.SRC_CMPNY_CD
				LEFT OUTER JOIN ACT_OWNER.ACT_OTHR_EVNT_LOC OEL ON OEL.EVNT_LOC_ID = BEL.MIN_EVNT_LOC_ID
					AND OEL.OTHR_EVNT_ID = BEL.OTHR_EVNT_ID
					AND OEL.SRC_SYS_CD = BEL.SRC_SYS_CD
					AND OEL.SRC_CMPNY_CD = BEL.SRC_CMPNY_CD
					AND OEL.CNTRY_CD = BEL.CNTRY_CD
				LEFT OUTER JOIN ACT_OWNER.ACT_OTHR_EVNT_HRCHY OEH ON OE.OTHR_EVNT_ID = OEH.OTHR_EVNT_C_ID
					AND OE.CNTRY_CD = OEH.CNTRY_CD
					AND OE.SRC_SYS_CD = OEH.SRC_SYS_CD
					AND OE.SRC_CMPNY_CD = OEH.SRC_CMPNY_CD
				LEFT OUTER JOIN ACT_OWNER.ACT_MTG_OR_PRGRM_EVNT MPE_PARENT ON OEH.OTHR_EVNT_P_ID = MPE_PARENT.MTG_OR_PRGRM_EVNT_ID
					AND OEH.PRNT_SRC_SYS_CD = MPE_PARENT.SRC_SYS_CD
					AND OEH.PRNT_SRC_CMPNY_CD = MPE_PARENT.SRC_CMPNY_CD
				LEFT OUTER JOIN temp_pmpe_parent AS PMPE_PARENT ON MPE_PARENT.MTG_OR_PRGRM_EVNT_ID = PMPE_PARENT.MTG_OR_PRGRM_EVNT_ID
					AND MPE_PARENT.SRC_SYS_CD = PMPE_PARENT.SRC_SYS_CD
					AND MPE_PARENT.SRC_CMPNY_CD = PMPE_PARENT.SRC_CMPNY_CD
					AND GPXV.CUST_ID = PMPE_PARENT.WINNER_CUST_ID
				LEFT OUTER JOIN DBO.BEST_PRNT_EVNT_LOC BPEL ON MPE_PARENT.MTG_OR_PRGRM_EVNT_ID = BPEL.MTG_OR_PRGRM_EVNT_ID
					AND MPE_PARENT.SRC_SYS_CD = BPEL.SRC_SYS_CD
					AND MPE_PARENT.SRC_CMPNY_CD = BPEL.SRC_CMPNY_CD
				LEFT OUTER JOIN ACT_OWNER.ACT_MTG_OR_PRGRM_EVNT_LOC MPEL_PARENT ON MPEL_PARENT.EVNT_LOC_ID = BPEL.MIN_EVNT_LOC_ID
					AND MPEL_PARENT.MTG_OR_PRGRM_EVNT_ID = BPEL.MTG_OR_PRGRM_EVNT_ID
					AND MPEL_PARENT.SRC_SYS_CD = BPEL.SRC_SYS_CD
					AND MPEL_PARENT.SRC_CMPNY_CD = BPEL.SRC_CMPNY_CD
				LEFT OUTER JOIN dbo.PRE_CLIN_COST_CTRS PCCC ON PCCC.COST_CENTER = COEV.VALUE_COST_CENTER
				WHERE CAST(COEV.VALUE_DT_PD AS DATE) >= CAST(par_INPT_RPRTNG_PRD_STRT AS DATE);
	
				INSERT INTO dbo.spnd_info
				SELECT GPXV.CUST_ID AS CUST_ID
					,COALESCE(GPXV.PARTY_RCRD_TYP_CD, CCE.CUST_TYP_CD) AS CUST_RCRD_TYP_CD
					,CCE.CUST_ID AS ORIG_CUST_ID
					,NULL AS CUST_TAX_ID
					,CCE.CUST_CNTCT_EVNT_ID AS CUST_EVNT_ID
					,CCE.CUST_EVNT_ROLE_TYP_CD AS CUST_EVNT_ROLE_TYP_CD
					,CCE.CUST_EVNT_SEC_ROLE_TYP_CD AS CUST_EVNT_SEC_ROLE_TYP_CD
					,CE.CNTCT_EVNT_ID AS EVNT_ID
					,NULL AS ALT_EVNT_ID
					,CE.CNTCT_EVNT_DESC_TXT AS EVNT_NM
					,CE.CNTCT_EVNT_STATUS AS EVNT_STS_CD
					,CE.EVNT_STRT_DT AS EVNT_STRT_DT
					,CE.EVNT_END_DT AS EVNT_END_DT
					,CE.CNTCT_TYP_CD AS EVNT_TYP_CD
					,CE.CNTCT_EVNT_CTGRY_CD AS EVNT_SUB_TYP_CD
					,NULL AS EVNT_LOC_NAME
					,NULL AS EVNT_LOC_CITY
					,NULL AS EVNT_LOC_RGN
					,NULL AS EVNT_LOC_CNTRY_CD
					,NULL AS EVNT_TRIAL_SITE_ID
					,NULL AS EVNT_PROD_ID_1
					,NULL AS EVNT_PROD_ID_2
					,NULL AS EVNT_PROD_ID_3
					,NULL AS EVNT_PROD_ID_4
					,NULL AS EVNT_PROD_ID_5
					,NULL AS EVNT_LLY_ATT_CNT
					,NULL AS EVNT_HCP_ATT_CNT
					,NULL AS EVNT_NON_HCP_ATT_CNT
					,NULL AS EVNT_TOT_ATT_CNT
					,NULL AS PRNT_PGM_DSPLY_ID
					,NULL AS PRNT_TRIAL_ALIAS
					,MPE_PARENT.MTG_OR_PRGRM_EVNT_ID AS PRNT_EVNT_ID
					,MPE_PARENT.EVENT_NM AS PRNT_EVNT_NM
					,MPE_PARENT.EVNT_STRT_DT AS PRNT_EVNT_STRT_DT
					,MPE_PARENT.EVNT_END_DT AS PRNT_EVNT_END_DT
					,MPE_PARENT.EVENT_TYP_CD AS PRNT_EVNT_TYP_CD
					,MPE_PARENT.EVENT_SUB_TYP_CD AS PRNT_EVNT_SUB_TYP_CD
					,PMPE_PARENT.CUST_EVNT_ROLE_TYP_CD AS PRNT_CUST_EVNT_ROLE_TYP_CD
					,PMPE_PARENT.CUST_EVNT_SEC_ROLE_TYP_CD AS PRNT_CUST_EVNT_SEC_ROLE_TYP_CD
					,NULL AS PRNT_EVNT_LOC_NAME
					,NULL AS PRNT_EVNT_LOC_CITY
					,NULL AS PRNT_EVNT_LOC_RGN
					,NULL AS PRNT_EVNT_LOC_CNTRY_CD
					,MPE_PARENT.BRAND_DESC_TXT AS PRNT_EVNT_BRND
					,NULL AS PRNT_EVNT_PROD_ID_1
					,NULL AS PRNT_EVNT_PROD_ID_2
					,NULL AS PRNT_EVNT_PROD_ID_3
					,NULL AS PRNT_EVNT_PROD_ID_4
					,NULL AS PRNT_EVNT_PROD_ID_5
					,NULL AS PRNT_SRC_SYS_CD
					,CE.GLBL_ID AS SPND_GLBL_ID
					,BNP.SRC_SYS_CD || '-' || BNP.CNTRY_CD || '-' || CCE.CUST_CNTCT_EVNT_ID || COALESCE('-' || (
							CASE 
								WHEN BNP.PROD_ID = 'DUMMY_PROD_ID'
									THEN BNP.SRC_PROD_ID
								ELSE BNP.PROD_ID
								END
							), '') AS SPND_ID
					,CCE.CUST_CNTCT_EVNT_ID || COALESCE('-' || (
							CASE 
								WHEN BNP.PROD_ID != 'DUMMY_PROD_ID'
									THEN BNP.PROD_ID
								ELSE NULL
								END
							), '') AS ORIG_SPND_ID
					,NULL AS SPND_ALT_ID
					,'Educational Item' AS SPND_PRPS_CD
					,NULL AS SPND_SCND_PRPS_CD
					,NULL AS SPND_TYP_CD
					,(BNP.PROD_QTY * RPI.ITEM_VAL_AMT) AS SPND_AMT
					,CE.EVNT_STRT_DT AS SPND_PD_DT
					,NULL AS SPND_REALOC_AMT
					,'USD' AS SPND_CRNCY_CD
					,NULL AS SPND_COST_CTR
					,NULL AS SPND_COST_ELMNT
					,BNP.SRC_SYS_CD AS SPND_SRC_SYS_CD
					,'Reportable items via contact events' AS SPND_CTGRY_DESC
					,NULL AS SPND_PRE_CLNCL_IND
					,NULL AS SPND_LOC_NAME
					,NULL AS SPND_LOC_CITY
					,NULL AS SPND_LOC_RGN
					,NULL AS SPND_LOC_CNTRY_CD
					,NULL AS SPND_TRVL_DPRT_DT
					,CASE 
						WHEN BNP.PROD_ID = 'DUMMY_PROD_ID'
							THEN NULL
						ELSE BNP.PROD_ID
						END AS NON_PROD_ID
					,BNP.SRC_PROD_ID AS SRC_PROD_ID
					,CAST(BNP.PROD_QTY AS INTEGER) AS NON_PROD_QTY
					,BNPN.PROD_NM AS NON_PROD_NM
					,BNP.PROD_TYP_CD AS NON_PROD_TYP_CD
					,MPE_PARENT.EVENT_FNCTNL_OWNRSP AS PRNT_EVNT_FNCTNL_OWNRSP
					,NULL AS SPND_SRC_SEC_SYS_CD
					,NULL AS SPND_SRC_VRSN_CD
					,NULL AS SAP_INV_DOC_NBR
					,CE.CNTCT_EVNT_MTHD_CD AS EVNT_MTHD_CD
					,CE.INTRCTN_DRTN_MNTS AS EVNT_DRTN_MNTS
					,(
						SELECT MAX(LastUpdateDate)
						FROM (
							VALUES (CE.ODS_LD_TMSTMP)
								,(CCE.ODS_LD_TMSTMP)
								,(MPE_PARENT.ODS_LD_TMSTMP)
								,(PMPE_PARENT.ODS_LD_TMSTMP)
							) AS UpdateDate(LastUpdateDate)
						) AS ODS_LD_TMSTMP
				FROM ACT_OWNER.ACT_CNTCT_EVNT CE
				INNER JOIN DBO.BEST_NON_PROD BNP ON CE.CNTCT_EVNT_ID = BNP.CNTCT_EVNT_ID
					AND CE.CNTRY_CD = BNP.CNTRY_CD
					AND CE.SRC_SYS_CD = BNP.SRC_SYS_CD
					AND CE.SRC_CMPNY_CD = BNP.SRC_CMPNY_CD
				INNER JOIN DBO.BEST_NON_PROD_NM BNPN ON BNP.PROD_ID = BNPN.PROD_ID
					AND BNP.SRC_PROD_ID = BNPN.SRC_PROD_ID
				LEFT OUTER JOIN dbo.RPTBL_ITEMS RPI ON (
						RPI.PROD_ID = BNP.PROD_ID
						OR RPI.SRC_PROD_ID = BNP.SRC_PROD_ID
						)
				INNER JOIN ACT_OWNER.ACT_CUST_CNTCT_EVNT CCE ON CCE.CNTCT_EVNT_ID = BNP.CNTCT_EVNT_ID
					AND CCE.CNTRY_CD = BNP.CNTRY_CD
					AND CCE.SRC_SYS_CD = BNP.SRC_SYS_CD
					AND CCE.SRC_CMPNY_CD = BNP.SRC_CMPNY_CD
					AND CCE.SRC_CMPNY_CD IN (
						'LLY'
						,'NQT'
						)
				LEFT OUTER JOIN GCO_OWNER.GCO_PARTY_XREF_GT_VW GPXV ON CCE.CUST_ID = GPXV.ORGNL_CUST_ID
					AND CCE.CUST_ID IS NOT NULL
				LEFT OUTER JOIN ACT_OWNER.ACT_MTG_OR_PRGRM_EVNT MPE_PARENT ON CE.MTG_OR_PRGRM_EVNT_ID = MPE_PARENT.MTG_OR_PRGRM_EVNT_ID
				LEFT OUTER JOIN temp_pmpe_parent AS PMPE_PARENT ON MPE_PARENT.MTG_OR_PRGRM_EVNT_ID = PMPE_PARENT.MTG_OR_PRGRM_EVNT_ID
					AND MPE_PARENT.SRC_SYS_CD = PMPE_PARENT.SRC_SYS_CD
					AND MPE_PARENT.SRC_CMPNY_CD = PMPE_PARENT.SRC_CMPNY_CD
					AND GPXV.CUST_ID = PMPE_PARENT.WINNER_CUST_ID
				WHERE CAST(CE.EVNT_STRT_DT AS DATE) >= CAST('2013-01-01' AS DATE)
					AND (
						EXISTS (
							SELECT 1
							FROM DBO.RPTBL_ITEMS RPI
							WHERE RPI.PROD_ID = BNP.PROD_ID
								OR RPI.SRC_PROD_ID = BNP.SRC_PROD_ID
							)
						);
					
					
				WITH CTE AS (
				SELECT 
					CUST_ID, 
					CUST_RCRD_TYP_CD, 
					ORIG_CUST_ID, 
					SPND_ID, 
					ORIG_SPND_ID, 
					ODS_LD_TMSTMP,
					ROW_NUMBER() OVER (
						PARTITION BY 
							CUST_ID, 
							CUST_RCRD_TYP_CD, 
							ORIG_CUST_ID, 
							CUST_TAX_ID, 
							CUST_EVNT_ID, 
							CUST_EVNT_ROLE_TYP_CD,
							CUST_EVNT_SEC_ROLE_TYP_CD, 
							EVNT_ID, 
							ALT_EVNT_ID, 
							EVNT_NM, 
							EVNT_STS_CD, 
							EVNT_STRT_DT, 
							EVNT_END_DT, 
							EVNT_TYP_CD, 
							EVNT_SUB_TYP_CD,
							EVNT_LOC_NAME, 
							EVNT_LOC_CITY, 
							EVNT_LOC_RGN, 
							EVNT_LOC_CNTRY_CD, 
							EVNT_TRIAL_SITE_ID, 
							EVNT_PROD_ID_1, 
							EVNT_PROD_ID_2, 
							EVNT_PROD_ID_3,
							EVNT_PROD_ID_4, 
							EVNT_PROD_ID_5, 
							EVNT_LLY_ATT_CNT, 
							EVNT_HCP_ATT_CNT, 
							EVNT_NON_HCP_ATT_CNT, 
							EVNT_TOT_ATT_CNT, 
							PRNT_PGM_DSPLY_ID,
							PRNT_TRIAL_ALIAS, 
							PRNT_EVNT_ID, 
							PRNT_EVNT_NM, 
							PRNT_EVNT_STRT_DT, 
							PRNT_EVNT_END_DT, 
							PRNT_EVNT_TYP_CD, 
							PRNT_EVNT_SUB_TYP_CD,
							PRNT_CUST_EVNT_ROLE_TYP_CD, 
							PRNT_CUST_EVNT_SEC_ROLE_TYP_CD, 
							PRNT_EVNT_LOC_NAME, 
							PRNT_EVNT_LOC_CITY, 
							PRNT_EVNT_LOC_RGN,
							PRNT_EVNT_LOC_CNTRY_CD, 
							PRNT_EVNT_BRND, 
							PRNT_EVNT_PROD_ID_1, 
							PRNT_EVNT_PROD_ID_2, 
							PRNT_EVNT_PROD_ID_3, 
							PRNT_EVNT_PROD_ID_4,
							PRNT_EVNT_PROD_ID_5, 
							PRNT_SRC_SYS_CD, 
							SPND_GLBL_ID, 
							SPND_ID, 
							ORIG_SPND_ID, 
							SPND_ALT_ID, 
							SPND_PRPS_CD, 
							SPND_SCND_PRPS_CD,
							SPND_TYP_CD, 
							SPND_AMT, 
							SPND_PD_DT, 
							SPND_REALOC_AMT, 
							SPND_CRNCY_CD, 
							SPND_COST_CTR, 
							SPND_COST_ELMNT, 
							SPND_SRC_SYS_CD,
							SPND_CTGRY_DESC, 
							SPND_PRE_CLNCL_IND, 
							SPND_LOC_NAME, 
							SPND_LOC_CITY, 
							SPND_LOC_RGN, 
							SPND_LOC_CNTRY_CD, 
							SPND_TRVL_DPRT_DT,
							NON_PROD_ID, 
							SRC_PROD_ID, 
							NON_PROD_QTY, 
							NON_PROD_NM, 
							NON_PROD_TYP_CD, 
							PRNT_EVNT_FNCTNL_OWNRSP, 
							SPND_SRC_SEC_SYS_CD,
							SPND_SRC_VRSN_CD, 
							SAP_INV_DOC_NBR, 
							EVNT_MTHD_CD, 
							EVNT_DRTN_MNTS
					) AS DuplicateCount
				FROM 
					dbo.SPND_INFO
				)
				DELETE FROM dbo.SPND_INFO
				WHERE (CUST_ID, CUST_RCRD_TYP_CD, ORIG_CUST_ID, SPND_ID, ORIG_SPND_ID, ODS_LD_TMSTMP) IN (
					SELECT CUST_ID, CUST_RCRD_TYP_CD, ORIG_CUST_ID, SPND_ID, ORIG_SPND_ID, ODS_LD_TMSTMP
					FROM CTE
					WHERE DuplicateCount > 1
				);
				

				-- Get row count after load
                SELECT COUNT(spnd_id) INTO var_ROW_COUNT_AFTER_LOAD FROM dbo.spnd_info;

                -- Insert log
                INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                VALUES (NULL, 'Spend Load', 'SPND_INFO', NOW(), current_database(), 'Number of records in SPND_INFO after load', 'dbo.BUILD_SPND_INFO_TBL', var_ROW_COUNT_AFTER_LOAD::INTEGER, 'REPLACE');
					
				--==================================================================================================================
				--   step 2(a):  Product information associated with Child Events are updated
				--
				--   Special Rules/Considerations:
				--   1)    In case if multiple products are discussed in a meeting, up to a maximum of five products,
				--         each product is populated in product 1, product 2... product 5 fields.
				--
				--=================================================================================================================
		
				UPDATE dbo.SPND_INFO
				SET EVNT_PROD_ID_1 = CONSOLIDATED_PRODUCTS.PROD_LLY_ID_1,
					EVNT_PROD_ID_2 = CONSOLIDATED_PRODUCTS.PROD_LLY_ID_2,
					EVNT_PROD_ID_3 = CONSOLIDATED_PRODUCTS.PROD_LLY_ID_3,
					EVNT_PROD_ID_4 = CONSOLIDATED_PRODUCTS.PROD_LLY_ID_4,
					EVNT_PROD_ID_5 = CONSOLIDATED_PRODUCTS.PROD_LLY_ID_5
				FROM (
					SELECT PROD_PIVOT.OTHR_EVNT_ID AS EVENT_ID,
						PROD_PIVOT.SRC_SYS_CD AS SRC_SYS_CD,
						MAX(PROD_PIVOT.PROD_LLY_ID_1) AS PROD_LLY_ID_1,
						MAX(PROD_PIVOT.PROD_LLY_ID_2) AS PROD_LLY_ID_2,
						MAX(PROD_PIVOT.PROD_LLY_ID_3) AS PROD_LLY_ID_3,
						MAX(PROD_PIVOT.PROD_LLY_ID_4) AS PROD_LLY_ID_4,
						MAX(PROD_PIVOT.PROD_LLY_ID_5) AS PROD_LLY_ID_5
					FROM (
						SELECT OTHR_EVENT_PROD_NO_DUPS.OTHR_EVNT_ID,
							OTHR_EVENT_PROD_NO_DUPS.SRC_SYS_CD,
							CASE
								WHEN OTHR_EVENT_PROD_NO_DUPS.ROWNO = 1 THEN OTHR_EVENT_PROD_NO_DUPS.PROD_LLY_ID
								ELSE NULL
							END AS PROD_LLY_ID_1,
							CASE
								WHEN OTHR_EVENT_PROD_NO_DUPS.ROWNO = 2 THEN OTHR_EVENT_PROD_NO_DUPS.PROD_LLY_ID
								ELSE NULL
							END AS PROD_LLY_ID_2,
							CASE
								WHEN OTHR_EVENT_PROD_NO_DUPS.ROWNO = 3 THEN OTHR_EVENT_PROD_NO_DUPS.PROD_LLY_ID
								ELSE NULL
							END AS PROD_LLY_ID_3,
							CASE
								WHEN OTHR_EVENT_PROD_NO_DUPS.ROWNO = 4 THEN OTHR_EVENT_PROD_NO_DUPS.PROD_LLY_ID
								ELSE NULL
							END AS PROD_LLY_ID_4,
							CASE
								WHEN OTHR_EVENT_PROD_NO_DUPS.ROWNO = 5 THEN OTHR_EVENT_PROD_NO_DUPS.PROD_LLY_ID
								ELSE NULL
							END AS PROD_LLY_ID_5
						FROM (
							SELECT ROW_NUMBER() OVER (PARTITION BY OTHR_EVENT_PRODS.OTHR_EVNT_ID, OTHR_EVENT_PRODS.SRC_SYS_CD ORDER BY OTHR_EVENT_PRODS.SS_PRD_IND, OTHR_EVENT_PRODS.PROD_LLY_ID) AS ROWNO,
								OTHR_EVENT_PRODS.OTHR_EVNT_ID AS OTHR_EVNT_ID,
								OTHR_EVENT_PRODS.SRC_SYS_CD AS SRC_SYS_CD,
								OTHR_EVENT_PRODS.PROD_LLY_ID AS PROD_LLY_ID
							FROM (
								SELECT DISTINCT OEP.OTHR_EVNT_ID AS OTHR_EVNT_ID,
												OEP.SRC_SYS_CD AS SRC_SYS_CD,
												OEP.PROD_LLY_ID AS PROD_LLY_ID,
												COALESCE(SUNSHINE_PRDINFO.SS_PRD_IND, '100') AS SS_PRD_IND
								FROM ACT_OWNER.ACT_OTHR_EVNT_PROD OEP
								LEFT OUTER JOIN DBO.SUNSHINE_PROD_INFO SUNSHINE_PRDINFO ON OEP.PROD_LLY_ID = SUNSHINE_PRDINFO.PROD_ID
								WHERE OEP.OTHR_EVNT_ID IN (SELECT DISTINCT EVNT_ID FROM DBO.SPND_INFO)
							) OTHR_EVENT_PRODS
							WHERE OTHR_EVENT_PRODS.PROD_LLY_ID IS NOT NULL
						) OTHR_EVENT_PROD_NO_DUPS
					) PROD_PIVOT
					GROUP BY OTHR_EVNT_ID, SRC_SYS_CD
				) CONSOLIDATED_PRODUCTS
				INNER JOIN dbo.SPND_INFO SI ON CONSOLIDATED_PRODUCTS.EVENT_ID = SI.EVNT_ID AND CONSOLIDATED_PRODUCTS.SRC_SYS_CD = SI.SPND_SRC_SYS_CD;
				
				--=================================================================================================================
				--   step 2(b):  Product information associated with Parent Events are updated
				--
				--   Special Rules/Considerations:
				--   1)    Since parent events most likely are from a different source
				--         we have to join via the hierarchy to the parent event and parent source
				--
				--=================================================================================================================
				
				UPDATE dbo.SPND_INFO
				SET PRNT_EVNT_PROD_ID_1 = CONSOLIDATED_PRODUCTS.PROD_LLY_ID_1,
					PRNT_EVNT_PROD_ID_2 = CONSOLIDATED_PRODUCTS.PROD_LLY_ID_2,
					PRNT_EVNT_PROD_ID_3 = CONSOLIDATED_PRODUCTS.PROD_LLY_ID_3,
					PRNT_EVNT_PROD_ID_4 = CONSOLIDATED_PRODUCTS.PROD_LLY_ID_4,
					PRNT_EVNT_PROD_ID_5 = CONSOLIDATED_PRODUCTS.PROD_LLY_ID_5
				FROM dbo.SPND_INFO SI
				INNER JOIN ACT_OWNER.ACT_OTHR_EVNT_HRCHY OEH
					ON OEH.OTHR_EVNT_C_ID = SI.EVNT_ID
					AND OEH.SRC_SYS_CD = SI.SPND_SRC_SYS_CD
				INNER JOIN (
					SELECT PROD_PIVOT.OTHR_EVNT_ID AS EVENT_ID,
						PROD_PIVOT.SRC_SYS_CD AS SRC_SYS_CD,
						MAX(PROD_PIVOT.PROD_LLY_ID_1) AS PROD_LLY_ID_1,
						MAX(PROD_PIVOT.PROD_LLY_ID_2) AS PROD_LLY_ID_2,
						MAX(PROD_PIVOT.PROD_LLY_ID_3) AS PROD_LLY_ID_3,
						MAX(PROD_PIVOT.PROD_LLY_ID_4) AS PROD_LLY_ID_4,
						MAX(PROD_PIVOT.PROD_LLY_ID_5) AS PROD_LLY_ID_5
					FROM (
						SELECT MPEP_EVENT_PROD_NO_DUPS.OTHR_EVNT_ID,
							MPEP_EVENT_PROD_NO_DUPS.SRC_SYS_CD,
							CASE
								WHEN MPEP_EVENT_PROD_NO_DUPS.ROWNO = 1 THEN MPEP_EVENT_PROD_NO_DUPS.PROD_LLY_ID
								ELSE NULL
							END AS PROD_LLY_ID_1,
							CASE
								WHEN MPEP_EVENT_PROD_NO_DUPS.ROWNO = 2 THEN MPEP_EVENT_PROD_NO_DUPS.PROD_LLY_ID
								ELSE NULL
							END AS PROD_LLY_ID_2,
							CASE
								WHEN MPEP_EVENT_PROD_NO_DUPS.ROWNO = 3 THEN MPEP_EVENT_PROD_NO_DUPS.PROD_LLY_ID
								ELSE NULL
							END AS PROD_LLY_ID_3,
							CASE
								WHEN MPEP_EVENT_PROD_NO_DUPS.ROWNO = 4 THEN MPEP_EVENT_PROD_NO_DUPS.PROD_LLY_ID
								ELSE NULL
							END AS PROD_LLY_ID_4,
							CASE
								WHEN MPEP_EVENT_PROD_NO_DUPS.ROWNO = 5 THEN MPEP_EVENT_PROD_NO_DUPS.PROD_LLY_ID
								ELSE NULL
							END AS PROD_LLY_ID_5
						FROM (
							SELECT ROW_NUMBER() OVER (PARTITION BY OTHR_EVENT_PRODS.OTHR_EVNT_ID, OTHR_EVENT_PRODS.SRC_SYS_CD ORDER BY OTHR_EVENT_PRODS.SS_PRD_IND, OTHR_EVENT_PRODS.PROD_LLY_ID) AS ROWNO,
								OTHR_EVENT_PRODS.OTHR_EVNT_ID AS OTHR_EVNT_ID,
								OTHR_EVENT_PRODS.SRC_SYS_CD AS SRC_SYS_CD,
								OTHR_EVENT_PRODS.PROD_LLY_ID AS PROD_LLY_ID
							FROM (
								SELECT DISTINCT MPEP.MTG_OR_PRGRM_EVNT_ID AS OTHR_EVNT_ID,
												MPEP.SRC_SYS_CD AS SRC_SYS_CD,
												MPEP.PROD_GRP_ID AS PROD_LLY_ID,
												COALESCE(SUNSHINE_PRDINFO.SS_PRD_IND, '100') AS SS_PRD_IND
								FROM ACT_OWNER.ACT_MTG_OR_PRGRM_EVNT_PROD MPEP
								LEFT OUTER JOIN DBO.SUNSHINE_PROD_INFO SUNSHINE_PRDINFO ON MPEP.PROD_GRP_ID = SUNSHINE_PRDINFO.PROD_ID
								WHERE MPEP.MTG_OR_PRGRM_EVNT_ID IN (SELECT DISTINCT EVNT_ID FROM DBO.SPND_INFO)
							) OTHR_EVENT_PRODS
							WHERE OTHR_EVENT_PRODS.PROD_LLY_ID IS NOT NULL
						) MPEP_EVENT_PROD_NO_DUPS
					) PROD_PIVOT
					GROUP BY OTHR_EVNT_ID, SRC_SYS_CD
				) CONSOLIDATED_PRODUCTS
					ON CONSOLIDATED_PRODUCTS.EVENT_ID = OEH.OTHR_EVNT_P_ID
					AND CONSOLIDATED_PRODUCTS.SRC_SYS_CD = OEH.PRNT_SRC_SYS_CD;

				--ALTER INDEX CUST_IDX ON DBO.SPND_INFO REBUILD
				--ALTER INDEX SPND_ID_IDX ON DBO.SPND_INFO REBUILD

                -- Truncate tables
                -- TRUNCATE TABLE dbo.best_non_prod;
                -- TRUNCATE TABLE dbo.best_non_prod_nm;
                -- TRUNCATE TABLE dbo.best_evnt_loc;
                -- TRUNCATE TABLE dbo.best_prnt_evnt_loc;

                --=================================================================================================================
				--   Adjustment of Partial Refunds for AMEX-Unused Transportation
				--
				--   Special Rules/Considerations:
				--   1)    We need to readjust the spnd amount for AMX transactions not coming from the Netherlands.(GTR-3551 Sprint 5 2021)
				--=================================================================================================================

				UPDATE dbo.SPND_INFO si 
				SET SPND_AMT = si.SPND_AMT + pramx.SPND_AMT
				FROM (
					SELECT 
						SPND_ID,
						SPND_SRC_SYS_CD,
						LEFT(SPND_ID, LENGTH(SPND_ID) - 1) as GROUP_SPND_ID,
						SPND_AMT
					FROM dbo.SPND_INFO
					WHERE 
						SPND_PRPS_CD = 'Unused Transportation' AND 
						RIGHT(SPND_ID, 1) = 'P' AND 
						SPND_SRC_SYS_CD = 'AMX'
				) pramx
				WHERE 
					si.SPND_ID = pramx.GROUP_SPND_ID AND 
					si.SPND_SRC_SYS_CD = pramx.SPND_SRC_SYS_CD AND 
					COALESCE(
						(
							SELECT 
								CASE 
									WHEN adr.ADRS_CNTRY IS NOT NULL THEN adr.ADRS_CNTRY 
									WHEN adr.CNTRY_CD IS NOT NULL THEN adr.CNTRY_CD 
									WHEN SUBSTRING(si.CUST_ID, 1, 2) IS NOT NULL THEN SUBSTRING(si.CUST_ID, 1, 2)
									ELSE 'XX' 
								END
							FROM dbo.CUST_GENL_INFO adr 
							WHERE adr.CUST_ID = si.CUST_ID
						), 
						'XX'
					) != 'NL';
				
				-- Pause for 5 seconds
				DO $$ BEGIN
					PERFORM pg_sleep(2);
				END $$;

				UPDATE dbo.SPND_INFO si 
				SET SPND_AMT = 0
				FROM (
					SELECT si1.CUST_ID
					FROM dbo.SPND_INFO si1
					INNER JOIN dbo.CUST_GENL_INFO cgi ON cgi.CUST_ID = si1.CUST_ID
					WHERE 
						COALESCE(
							(
								SELECT 
									CASE 
										WHEN adr.ADRS_CNTRY IS NOT NULL THEN adr.ADRS_CNTRY 
										WHEN adr.CNTRY_CD IS NOT NULL THEN adr.CNTRY_CD 
										WHEN SUBSTRING(si1.CUST_ID, 1, 2) IS NOT NULL THEN SUBSTRING(si1.CUST_ID, 1, 2)
										ELSE 'XX' 
									END
								FROM dbo.CUST_GENL_INFO adr 
								WHERE adr.CUST_ID = si1.CUST_ID
							), 
							'XX'
						) != 'NL' AND 
						si1.SPND_PRPS_CD = 'Unused Transportation' AND 
						RIGHT(si1.SPND_ID, 1) = 'P' AND 
						si1.SPND_SRC_SYS_CD = 'AMX'
				) AS filter
				WHERE 
					si.CUST_ID = filter.CUST_ID;
				
				-- Pause for 5 seconds
				DO $$ BEGIN
					PERFORM pg_sleep(2);
				END $$;

				--=================================================================================================================
				--   Adjustment of SPND_AMT when SPND_PRPS_CD is like Food & Beverage for CVENT transaction.
				--
				--   Special Rules/Considerations:
				--   1)    We need to aggregate SPND_AMT for CVENT transaction made on same day starting from 2021 
				--		for SPND_PRPS_CD like 'Food & Beverage%' and having same SPND_ALT_ID and CUST_ID.(GTR-3730 Sprint 8 2021)
				--=================================================================================================================
				
				UPDATE dbo.SPND_INFO si 
				SET SPND_AMT = safv.SPND_AMT_NEW
				FROM (
					SELECT 
						si_in.SPND_ID,
						si_in.CUST_ID,
						si_in.SPND_ALT_ID,
						si_in.SPND_PD_DT,
						si_in.SPND_PRPS_CD,
						si_in.SPND_AMT,
						si_in.SPND_SRC_SYS_CD,
						CASE 
							WHEN si_in.SPND_PRPS_CD = 'Food & Beverage' THEN SUM(si_in.SPND_AMT) OVER(PARTITION BY si_in.CUST_ID, si_in.SPND_PD_DT, si_in.SPND_ALT_ID) 
							ELSE 0 
						END AS SPND_AMT_NEW
					FROM dbo.SPND_INFO si_in
					WHERE 
						si_in.SPND_PD_DT >= '2021-01-01' AND 
						si_in.SPND_PRPS_CD LIKE 'Food & Beverage%' AND 
						si_in.SPND_SRC_SYS_CD = 'CVENT' AND 
						EXISTS (
							SELECT 1
							FROM dbo.SPND_INFO si1
							WHERE 
								si1.SPND_PD_DT >= '2021-01-01' AND 
								si1.SPND_PRPS_CD = 'Food & Beverage' AND 
								si_in.SPND_ALT_ID = si1.SPND_ALT_ID AND 
								si_in.CUST_ID = si1.CUST_ID AND 
								si_in.SPND_PD_DT = si1.SPND_PD_DT
						)
				) AS safv
				WHERE 
					si.SPND_ID = safv.SPND_ID AND 
					si.CUST_ID = safv.CUST_ID AND 
					si.SPND_ALT_ID = safv.SPND_ALT_ID AND 
					si.SPND_PD_DT = safv.SPND_PD_DT AND 
					si.SPND_PRPS_CD = safv.SPND_PRPS_CD AND 
					si.SPND_SRC_SYS_CD = safv.SPND_SRC_SYS_CD;
				
				-- Pause for 5 seconds
				DO $$ BEGIN
					PERFORM pg_sleep(2);
				END $$;

				--=================================================================================================================
				--   Adjustment of SPND_AMT when SPND_PRPS_CD is like Food & Beverage for CVENT transaction.
				--
				--   Special Rules/Considerations:
				--   1)    Temporary Fix on bug coming from SAP Data. 
				--			There is data coming from SAP that has an incorrect: CUST_EVNT_ROLE_TYP_CD. (GTR-4098 OffCycle Change Sprint 1 2021)
				--=================================================================================================================
				UPDATE dbo.SPND_INFO 
				SET CUST_EVNT_ROLE_TYP_CD = 'Recipient' 
				WHERE 
					SPND_SRC_SYS_CD = 'SAP' AND 
					SPND_COST_ELMNT NOT LIKE '%-6010%' AND 
					SPND_COST_ELMNT NOT LIKE '%-4830%' AND 
					SPND_COST_ELMNT != '4830' AND 
					SPND_COST_ELMNT != '6010' AND 
					CUST_EVNT_ROLE_TYP_CD = 'Principal Investigator' AND 
					EVNT_ID LIKE 'EP%';
				
				INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
				VALUES (NULL, 'Spend Load', 'SPND_INFO', CURRENT_TIMESTAMP, current_database(), 'Process Ended', 'dbo.BUILD_SPND_INFO_TBL', NULL, 'REPLACE');

            EXCEPTION
                WHEN OTHERS THEN
                    -- Rollback transaction
                    ROLLBACK;
					
					error_catch$ERROR_NUMBER := '0';
                    error_catch$ERROR_SEVERITY := '0';
                    error_catch$ERROR_LINE := '0';
                    error_catch$ERROR_PROCEDURE := 'BUILD_SPND_INFO_TBL';
                    GET STACKED DIAGNOSTICS error_catch$ERROR_STATE = RETURNED_SQLSTATE,
                        error_catch$ERROR_MESSAGE = MESSAGE_TEXT;
					
                    -- Insert log
                    INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
                    VALUES (NULL, 'Spend Load', 'SPND_INFO', clock_timestamp(), current_database(), 'ERROR: | Error Number = ' || COALESCE(CAST (error_catch$ERROR_NUMBER AS VARCHAR(10)), '') || ' | Error Line = ' || COALESCE(CAST (error_catch$ERROR_LINE AS VARCHAR(10)), '') || ' | Error Message = ' || COALESCE(error_catch$ERROR_MESSAGE, ''), 'dbo.BUILD_SPND_INFO_TBL', NULL, 'REPLACE');
                    
            END;
			-- Commit transaction
            COMMIT;
        END;
    ELSE
        -- Insert log
        INSERT INTO dbo.masterrunlog (parentdesc, shortdesc, tablename, updatetime, database, addlinfo, processname, nbrrows, method)
        VALUES (NULL, 'Spend Load', 'SPND_INFO', NOW(), current_database(), 'Check Customer/Spend/Material ETL not complete', 'dbo.BUILD_SPND_INFO_TBL', NULL, 'REPLACE');
    END IF;
END;
$BODY$;
ALTER PROCEDURE dbo.build_spnd_info_tbl(character varying)
    OWNER TO pgadmin;
