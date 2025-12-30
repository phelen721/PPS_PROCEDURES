-- PROCEDURE: dbo.load_rpt_us_state_smpl_data(character varying)

-- DROP PROCEDURE IF EXISTS dbo.load_rpt_us_state_smpl_data(character varying);

CREATE OR REPLACE PROCEDURE dbo.load_rpt_us_state_smpl_data(
	IN par_inpt_rprtng_prd_strt character varying DEFAULT NULL::character varying)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    SmplsRcrdBfrCnt INT := 0;
    SmplsRcrdAftrCnt INT := 0;         
    StartDate VARCHAR(50) := NULL;
    EndDate VARCHAR(50) := NULL;
    SmplState VARCHAR(50) := NULL;
    USSmplStartDt VARCHAR(50) := NULL;
    RptStateCd VARCHAR(50);
	state_cursor CURSOR FOR
    SELECT RPT_STATE_CD,
                   MIN(RPT_STRT_DT) AS SMPL_STRT_DT,
                   MAX(RPT_END_DT) AS SMPL_END_DT
            FROM dbo.RPT_CNTRL RC
            WHERE LOWER(RC.RFRSH_CNTL_CD) != LOWER('Suspend Report Processing')
            AND RC.RPT_STATE_CD IN (
                SELECT DISTINCT PCV.CD_FLD_VAL 
                FROM dbo.RPT_CNTRL RC 
                JOIN dbo.PPS_CODE_VALUES PCV ON RC.RPT_STATE_CD = PCV.CD_FLD_VAL 
                WHERE LOWER(PCV.CD_FLD_NM) = LOWER('SMPL_CNTRY_ST')
                AND LOWER(PCV.STATUS_CD) = LOWER('ACTIVE')
            )
            GROUP BY RPT_STATE_CD
            ORDER BY RPT_STATE_CD;
BEGIN
    INSERT INTO dbo.MASTERRUNLOG (PARENTDESC, SHORTDESC, TABLENAME, UPDATETIME, DATABASE, ADDLINFO, PROCESSNAME, NBRROWS, METHOD)
    VALUES (NULL, 'Sample Load', 'SMPL_INFO', CURRENT_TIMESTAMP, current_database(), 'Sample Load for US States Started', 'dbo.LOAD_RPT_US_STATE_SMPL_DATA', NULL, 'REPLACE');

    BEGIN
        SELECT MIN(RPT_STRT_DT) INTO USSmplStartDt
        FROM dbo.RPT_CNTRL RC 
        WHERE RC.RPT_CNTRY_CD = 'US'
        AND RC.RFRSH_CNTL_CD != 'Suspend Report Processing';

        DROP TABLE IF EXISTS dbo.BEST_US_STATE_NPI;

        CREATE TABLE dbo.BEST_US_STATE_NPI AS
        SELECT PAI4.CUST_ID,
               PAI4.PARTY_RCRD_TYP_CD,
               PAI4.EFCTV_END_DT AS LTST_END_DT,
               PAI4.ODS_LD_TMSTMP AS LTST_LD_DT,
               MAX(PAI4.ALTRNT_ID) AS BEST_ALTRNT_ID
        FROM (
            SELECT PAI2.CUST_ID,
                   PAI2.PARTY_RCRD_TYP_CD,
                   PAI2.EFCTV_END_DT,
                   MAX(PAI2.ODS_LD_TMSTMP) AS LTST_LD_DT
            FROM (
                SELECT PAI.CUST_ID,
                       PAI.PARTY_RCRD_TYP_CD,
                       MAX(PAI.EFCTV_END_DT) AS LTST_END_DT
                FROM GCO_OWNER.GCO_PARTY_ALTRNT_ID_GT_VW PAI
                WHERE PAI.PARTY_RCRD_TYP_CD = 'HCP'
                AND PAI.ALTRNT_ID_TYP_CD = 'NPI'
                AND COALESCE(PAI.EFCTV_END_DT, CURRENT_DATE) >= USSmplStartDt::DATE
                GROUP BY PAI.CUST_ID, PAI.PARTY_RCRD_TYP_CD
            ) PAI
            INNER JOIN GCO_OWNER.GCO_PARTY_ALTRNT_ID_GT_VW PAI2 ON PAI2.CUST_ID = PAI.CUST_ID
            AND PAI2.EFCTV_END_DT = PAI.LTST_END_DT
            AND PAI2.PARTY_RCRD_TYP_CD = 'HCP'
            AND PAI2.ALTRNT_ID_TYP_CD = 'NPI'
            AND COALESCE(PAI2.EFCTV_END_DT, CURRENT_DATE) >= USSmplStartDt::DATE
            GROUP BY PAI2.CUST_ID, PAI2.PARTY_RCRD_TYP_CD, PAI2.EFCTV_END_DT
        ) PAI3
        INNER JOIN GCO_OWNER.GCO_PARTY_ALTRNT_ID_GT_VW PAI4 ON PAI4.CUST_ID = PAI3.CUST_ID
        AND PAI4.EFCTV_END_DT = PAI3.EFCTV_END_DT
        AND PAI4.ODS_LD_TMSTMP = PAI3.LTST_LD_DT
        AND PAI4.PARTY_RCRD_TYP_CD = 'HCP'
        AND PAI4.ALTRNT_ID_TYP_CD = 'NPI'
        AND COALESCE(PAI4.EFCTV_END_DT, CURRENT_DATE) >= USSmplStartDt::DATE
        GROUP BY PAI4.CUST_ID, PAI4.PARTY_RCRD_TYP_CD, PAI4.EFCTV_END_DT, PAI4.ODS_LD_TMSTMP;

        CREATE INDEX IX_BEST_US_STATE_NPI_PARTY_RCRD_TYP_CD_CUST_ID ON dbo.BEST_US_STATE_NPI (PARTY_RCRD_TYP_CD, CUST_ID);

        -- Cursor declaration and processing
        
        OPEN state_cursor;
        
        LOOP
            FETCH state_cursor INTO RptStateCd, StartDate, EndDate;
            EXIT WHEN NOT FOUND;

            DROP TABLE IF EXISTS dbo.BEST_US_STATE_SLN;

            CREATE TABLE dbo.BEST_US_STATE_SLN AS
            SELECT PAI4.CUST_ID,
                   PAI4.PARTY_RCRD_TYP_CD,
                   PAI4.ALTRNT_ID_SUBTYP_CD,
                   PAI4.EFCTV_END_DT AS LTST_END_DT,
                   PAI4.ODS_LD_TMSTMP AS LTST_LD_DT,
                   MAX(PAI4.ALTRNT_ID) AS BEST_ALTRNT_ID
            FROM (
                SELECT PAI2.CUST_ID,
                       PAI2.PARTY_RCRD_TYP_CD,
                       PAI2.ALTRNT_ID_SUBTYP_CD,
                       PAI2.EFCTV_END_DT,
                       MAX(PAI2.ODS_LD_TMSTMP) AS LTST_LD_DT
                FROM (
                    SELECT PAI.CUST_ID,
                           PAI.PARTY_RCRD_TYP_CD,
                           PAI.ALTRNT_ID_SUBTYP_CD,
                           MAX(PAI.EFCTV_END_DT) AS LTST_END_DT
                    FROM GCO_OWNER.GCO_PARTY_ALTRNT_ID_GT_VW PAI
                    WHERE PAI.PARTY_RCRD_TYP_CD = 'HCP'
                    AND PAI.ALTRNT_ID_TYP_CD = 'SLN'
                    AND PAI.ALTRNT_ID_SUBTYP_CD = RptStateCd
                    AND COALESCE(PAI.EFCTV_END_DT, CURRENT_DATE) >= StartDate::DATE
                    AND COALESCE(PAI.EXPRTN_DT, CURRENT_DATE) >= StartDate::DATE
                    GROUP BY PAI.CUST_ID, PAI.PARTY_RCRD_TYP_CD, PAI.ALTRNT_ID_SUBTYP_CD
                ) PAI
                INNER JOIN GCO_OWNER.GCO_PARTY_ALTRNT_ID_GT_VW PAI2 ON PAI2.CUST_ID = PAI.CUST_ID
                AND PAI2.ALTRNT_ID_SUBTYP_CD = PAI.ALTRNT_ID_SUBTYP_CD
                AND PAI2.EFCTV_END_DT = PAI.LTST_END_DT
                AND PAI2.PARTY_RCRD_TYP_CD = 'HCP'
                AND PAI2.ALTRNT_ID_TYP_CD = 'SLN'
                AND PAI2.ALTRNT_ID_SUBTYP_CD = RptStateCd
                AND COALESCE(PAI2.EFCTV_END_DT, CURRENT_DATE) >= StartDate::DATE
                AND COALESCE(PAI2.EXPRTN_DT, CURRENT_DATE) >= StartDate::DATE
                GROUP BY PAI2.CUST_ID, PAI2.PARTY_RCRD_TYP_CD, PAI2.ALTRNT_ID_SUBTYP_CD, PAI2.EFCTV_END_DT
            ) PAI3
            INNER JOIN GCO_OWNER.GCO_PARTY_ALTRNT_ID_GT_VW PAI4 ON PAI4.CUST_ID = PAI3.CUST_ID
            AND PAI4.ALTRNT_ID_SUBTYP_CD = PAI3.ALTRNT_ID_SUBTYP_CD
            AND PAI4.EFCTV_END_DT = PAI3.EFCTV_END_DT
            AND PAI4.ODS_LD_TMSTMP = PAI3.LTST_LD_DT
            AND PAI4.PARTY_RCRD_TYP_CD = 'HCP'
            AND PAI4.ALTRNT_ID_TYP_CD = 'SLN'
            AND PAI4.ALTRNT_ID_SUBTYP_CD = RptStateCd
            AND COALESCE(PAI4.EFCTV_END_DT, CURRENT_DATE) >= StartDate::DATE
            AND COALESCE(PAI4.EXPRTN_DT, CURRENT_DATE) >= StartDate::DATE
            GROUP BY PAI4.CUST_ID, PAI4.PARTY_RCRD_TYP_CD, PAI4.ALTRNT_ID_SUBTYP_CD, PAI4.EFCTV_END_DT, PAI4.ODS_LD_TMSTMP;

            CREATE INDEX IX_BEST_US_STATE_SLN_PARTY_RCRD_TYP_CD_CUST_ID ON dbo.BEST_US_STATE_SLN (PARTY_RCRD_TYP_CD, CUST_ID);
			
			DROP TABLE IF EXISTS dbo.temp_smpls;
			
			CREATE TABLE dbo.temp_smpls AS
			SELECT
                    (smpl_dtp.src_sys_cd || '-' || smpl_dtp.cntry_cd || '-' || smpl_dtp.act_drop_smpl_shpmnt_id || '-' || smpl_dtp.prod_id) AS smpl_id, 'DTP' AS trns_src_cd, smpl_dtp.cust_id AS cust_id, 'HCP' AS cust_typ_cd, smpl_dtp.mtrl_num AS src_prod_id, smpl_dtp.prod_id AS prod_id, smpl_dtp.shpd_qty AS prod_qty, smpl_dtp.shpd_dt AS evnt_strt_dt, NULL AS evnt_id, smpl_dtp.act_drop_smpl_shpmnt_id AS smpl_shpmt_id, smpl_dtp.shpd_dt AS smpl_pd_dt, smpl_dtp.ly_wrkr_id AS empl_glbl_id, NULL AS src_cmpny_cd, NULL AS smpl_trnsctn_typ_cd
                    FROM act_owner.act_drop_smpl_shpmnt AS smpl_dtp
                    WHERE (smpl_dtp.shpmnt_typ) = ('Z11') AND smpl_dtp.shpd_dt BETWEEN StartDate::DATE AND EndDate::DATE;
					
                --UNION
                /* -------------------------------------------------------------------------------------------- */
                /* Sample drops by sales rep */
                /* -------------------------------------------------------------------------------------------- */
                
				
				INSERT INTO dbo.temp_smpls
				SELECT DISTINCT
                    (smpl_rep.src_sys_cd || '-' || smpl_rep.cntry_cd || '-' || smpl_rep.cntct_evnt_smpl_id || '-' || smpl_rep.prod_id) AS smpl_id, ace.src_sys_cd AS trns_src_cd, acce.cust_id, acce.cust_typ_cd, smpl_rep.src_prod_id, smpl_rep.prod_id, smpl_rep.prod_qty, ace.evnt_strt_dt, ace.cntct_evnt_id, NULL, smpl_rep.smpl_dt AS smpl_pd_dt, ace.glbl_id, smpl_rep.src_cmpny_cd AS src_cmpny_cd, smpl_rep.smpl_trnsctn_typ_cd AS smpl_trnsctn_typ_cd
                    FROM act_owner.act_cntct_evnt AS ace
                    INNER JOIN act_owner.act_cust_cntct_evnt AS acce
                        ON (ace.cntct_evnt_id) = (acce.cntct_evnt_id) AND (ace.cntry_cd) = (acce.cntry_cd) AND (ace.src_sys_cd) = (acce.src_sys_cd) AND (ace.src_cmpny_cd) = (acce.src_cmpny_cd)
                    INNER JOIN act_owner.act_cntct_evnt_smpl AS smpl_rep
                        ON (ace.cntct_evnt_id) = (smpl_rep.cntct_evnt_id) AND (ace.cntry_cd) = (smpl_rep.cntry_cd) AND (ace.src_sys_cd) = (smpl_rep.src_sys_cd) AND (ace.src_cmpny_cd) = (smpl_rep.src_cmpny_cd)
                    WHERE ace.evnt_strt_dt BETWEEN StartDate::DATE AND EndDate::DATE AND ((ace.sls_force_typ_cd) NOT IN (('HEP'), ('MEDICAL')) OR ace.sls_force_typ_cd IS NULL) AND (ace.cntct_typ_cd) IN (('Group Detail with Sample'), ('Detail with Sample'), ('DS'), ('Sample Only'), ('SO'), ('DTP')) AND (acce.cust_typ_cd) = ('HCP') AND (COALESCE(smpl_rep.smpl_trnsctn_typ_cd, '~~~')) <> ('DTP ORDER');
                --UNION
                /* -------------------------------------------------------------------------------------------- */
                /* EIs and Sample Vouchers */
                /* -------------------------------------------------------------------------------------------- */
                INSERT INTO dbo.temp_smpls
				SELECT
                    (acce.src_sys_cd || '-' || acce.cntry_cd || '-' || acce.cust_cntct_evnt_id || '-' || acenp.prod_id) AS smpl_id, ace.src_sys_cd AS trns_src_cd, acce.cust_id, acce.cust_typ_cd, acenp.src_prod_id, acenp.prod_id, smpl_rep.prod_qty, ace.evnt_strt_dt, ace.cntct_evnt_id, NULL, acenp.non_prod_drop_dt AS smpl_pd_dt, ace.glbl_id, acenp.src_cmpny_cd AS src_cmpny_cd, smpl_rep.smpl_trnsctn_typ_cd AS smpl_trnsctn_typ_cd
                    FROM act_owner.act_cntct_evnt AS ace
                    INNER JOIN act_owner.act_cust_cntct_evnt AS acce
                        ON (ace.cntct_evnt_id) = (acce.cntct_evnt_id) AND (ace.cntry_cd) = (acce.cntry_cd) AND (ace.src_sys_cd) = (acce.src_sys_cd) AND (ace.src_cmpny_cd) = (acce.src_cmpny_cd)
                    INNER JOIN act_owner.act_cntct_evnt_non_prod AS acenp
                        ON (ace.cntct_evnt_id) = (acenp.cntct_evnt_id) AND (ace.cntry_cd) = (acenp.cntry_cd) AND (ace.src_sys_cd) = (acenp.src_sys_cd) AND (ace.src_cmpny_cd) = (acenp.src_cmpny_cd) AND (acenp.prod_id) NOT SIMILAR TO ('%[^0-9]%')
                    INNER JOIN act_owner.act_cntct_evnt_smpl AS smpl_rep
                        ON (ace.cntct_evnt_id) = (smpl_rep.cntct_evnt_id) AND (ace.cntry_cd) = (smpl_rep.cntry_cd) AND (ace.src_sys_cd) = (smpl_rep.src_sys_cd) AND (ace.src_cmpny_cd) = (smpl_rep.src_cmpny_cd)
                    WHERE ace.evnt_strt_dt BETWEEN StartDate::DATE AND EndDate::DATE AND NOT EXISTS (SELECT
                        1
                        FROM dbo.rpt_info AS ri
                        WHERE (acenp.src_sys_cd || '-' || acenp.cntry_cd || '-' || acce.cust_cntct_evnt_id || '-' || COALESCE(acenp.prod_id, acenp.src_prod_id, '')) = (ri.spnd_id) AND ri.rpt_id IN (SELECT
                            rpt_id
                            FROM dbo.rpt_cntrl AS rc
                            WHERE rc.rpt_type = (SELECT
                                rpt_type
                                FROM dbo.rpt_cntrl
                                WHERE (rpt_cntry_cd) = ('US') AND (rpt_state_cd) = (SmplState)
                                LIMIT 1) AND rc.rpt_strt_dt <= EndDate::DATE AND rc.rpt_end_dt >= StartDate::DATE)) AND EXISTS (SELECT
                        1
                        FROM (SELECT
                            prd.prod_id, prd.edctnl_mtrl_id
                            FROM mtm_ods_owner.mtm_gh_prod_vw AS prd
                            LEFT OUTER JOIN mtm_ods_owner.mtm_gh_prod_prc_vw AS prc
                                ON prc.prod_id = prd.prod_id AND (prc.prc_typ_cd) = ('FMV') AND prc.end_dt >= StartDate::DATE AND prc.start_dt <= EndDate::DATE
                            WHERE (prod_typ) = ('EDUCATIONAL') AND (trackable_item) = ('Y') AND StartDate::DATE <= prd.end_dt AND EndDate::DATE >= prd.start_dt AND NOT EXISTS (SELECT
                                1
                                FROM mtm_ods_owner.mtm_gh_prod_prc_vw AS prc_in
                                WHERE prc_in.prod_id = prc.prod_id AND (prc.prc_typ_cd) = (prc_in.prc_typ_cd) AND prc_in.end_dt >= StartDate::DATE AND prc_in.start_dt <= EndDate::DATE AND prc_in.end_dt > prc.end_dt) AND (prc.prc_amt IS NULL OR prc.prc_amt > 0 OR (prd.edctnl_mtrl_ctgry_cd) IN (('DEMO KIT'), ('STRKT INIT'), ('VCHR')))) AS rei
                        WHERE acenp.prod_id = cast(rei.prod_id as varchar(20)) OR (acenp.src_prod_id) = (rei.edctnl_mtrl_id)) AND (ace.cntry_cd) = ('US') AND (acce.cust_typ_cd) = ('HCP');
			
			
			

            /* ====================================================================================================================== */
            /* Step 2:  Load Base Sample Records into RPT_STATE_NV_SMPL_DATA */
            /* ====================================================================================================================== */
			
            INSERT INTO dbo.smpl_info (smpl_id, src_sys_cd, cntry_cd, evnt_id, prod_id, src_prod_id, cust_id, cust_rcrd_typ_cd, smpl_pd_dt, evnt_strt_dt, src_cmpny_cd, smpl_qty, spnd_glbl_id, rcp_frst_nm, rcp_mdl_nm, rcp_lst_nm, prd_prod_id, trackable_item, edctnl_mtrl_id, prc_typ_cd, prd_start_dt, prd_end_dt, prod_typ, prc_amt, edctnl_mtrl_ctgry_cd, prc_start_dt, prc_end_dt, orig_cust_id, smpl_trnsctn_typ_cd, prod_nm, grp_nm, cmpny_nm)
            SELECT DISTINCT
                smpls.smpl_id, smpls.trns_src_cd, 'US' AS cntry_cd, smpls.evnt_id AS evnt_id, smpls.prod_id AS prod_id, smpls.src_prod_id AS src_prod_id, xref.cust_id, 'HCP' AS cust_rcrd_typ_cd, smpls.smpl_pd_dt, smpls.evnt_strt_dt, smpls.src_cmpny_cd, smpls.prod_qty AS rpt_smpl_qty, smpls.empl_glbl_id, p.first_nm AS rcp_frst_nm, p.mdl_nm AS rcp_mdl_nm, p.last_nm AS rcp_lst_nm, smpls.prod_id AS src_prod_id, NULL AS trackable_item, NULL AS edctnl_mtrl_id, NULL AS prc_typ_cd, prd_outer.start_dt, prd_outer.end_dt, 'SAMPLE' AS prod_typ, CAST(NULL AS NUMERIC(15,2)) AS prc_amt, NULL AS edctnl_mtrl_ctgry_cd, cast(NULL as date) AS prc_start_dt, cast(NULL as date) AS prc_end_dt, smpls.cust_id AS orig_cust_id,
                CASE
                    WHEN smpls.smpl_pd_dt >= cast('2020-01-01' as date) THEN smpls.smpl_trnsctn_typ_cd
                    ELSE NULL
                END AS smpl_trnsctn_typ_cd, mp.prod_nm AS prod_nm, pgn.prod_grp_nm AS grp_nm, mcp.cmpny_nm AS cmpny_nm
                FROM
				
                /* -------------------------------------------------------------------------------------------- */
                /* Samples sent directly to physicians */
                /* -------------------------------------------------------------------------------------------- */
                dbo.temp_smpls AS smpls
						
                INNER JOIN gco_owner.gco_party_xref_gt_vw AS xref
                    ON (smpls.cust_id) = (xref.orgnl_cust_id) AND (smpls.cust_typ_cd) = (xref.orgnl_party_rcrd_typ_cd)
                INNER JOIN gco_owner.gco_party_gt_vw AS p
                    ON (p.cust_id) = (xref.cust_id) AND (p.party_rcrd_typ_cd) = (xref.party_rcrd_typ_cd)
                INNER JOIN dbo.best_us_state_sln AS nv_sln
                    ON (nv_sln.cust_id) = (xref.cust_id) AND (nv_sln.party_rcrd_typ_cd) = (xref.party_rcrd_typ_cd)
                LEFT OUTER JOIN dbo.best_us_state_npi AS nv_npi
                    ON (nv_npi.cust_id) = (xref.cust_id) AND (nv_npi.party_rcrd_typ_cd) = (xref.party_rcrd_typ_cd)
                LEFT OUTER JOIN mtm_ods_owner.mtm_gh_prod_vw AS prd_outer
                    ON smpls.prod_id = cast(prd_outer.prod_id as varchar(20))
                INNER JOIN mtm_ods_owner.mtm_prod AS mp
                    ON smpls.prod_id = cast(mp.prod_id as varchar(20))
                LEFT OUTER JOIN (SELECT DISTINCT
                    grp_prod_tab.prod_id AS prod_id, pg.grp_nm AS prod_grp_nm
                    FROM mtm_ods_owner.mtm_prod_grp AS pg
                    INNER JOIN (SELECT
                        ppp.prod_child_id AS prod_id, prod_grp_prnt_id, end_dt, ROW_NUMBER() OVER (PARTITION BY prod_child_id ORDER BY end_dt DESC) AS seq
                        FROM mtm_ods_owner.mtm_prod_grp_to_prod AS ppp
                        WHERE end_dt >= par_INPT_RPRTNG_PRD_STRT::DATE) AS grp_prod_tab
                        ON grp_prod_tab.prod_grp_prnt_id = pg.prod_grp_id
                    WHERE seq = 1) AS pgn
                    ON smpls.prod_id = CAST(pgn.prod_id as varchar(20))
                LEFT OUTER JOIN (SELECT DISTINCT
                    com_prod_tab.prod_id AS prod_id, mc.cmpny_nm AS cmpny_nm
                    FROM mtm_ods_owner.mtm_cmpny AS mc
                    INNER JOIN (SELECT
                        prod_id, cmpny_id, end_dt, ROW_NUMBER() OVER (PARTITION BY prod_id ORDER BY end_dt DESC) AS seq
                        FROM mtm_ods_owner.mtm_prod_cmpny
                        WHERE end_dt >= par_INPT_RPRTNG_PRD_STRT::DATE) AS com_prod_tab
                        ON (com_prod_tab.cmpny_id) = (mc.cmpny_id)
                    WHERE seq = 1) AS mcp
                    ON smpls.prod_id = CAST(mcp.prod_id AS VARCHAR(20))
                WHERE EXISTS (SELECT
                    1
                    FROM gco_owner.gco_party_physcl_adrs_gt_vw AS adrs
                    WHERE (xref.cust_id) = (adrs.cust_id) AND (adrs.party_rcrd_typ_cd) = (xref.party_rcrd_typ_cd) AND (adrs.adrs_cntry_cd) = ('US') AND (adrs.st_cd) = (SmplState) AND cast(adrs.efctv_start_dt as DATE) <= EndDate::DATE AND CAST(adrs.efctv_end_dt AS DATE) >= StartDate::DATE AND (adrs.st_cd) = (SmplState)) AND smpls.prod_qty != 0;
			
			--SmplsRcrdAftrCnt := 0;
			
			SmplsRcrdAftrCnt := (SELECT COUNT(*) FROM dbo.smpl_info);

            --DROP TABLE IF EXISTS dbo.BEST_US_STATE_SLN;
			--DROP TABLE IF EXISTS dbo.temp_smpls;

            INSERT INTO dbo.MASTERRUNLOG (PARENTDESC, SHORTDESC, TABLENAME, UPDATETIME, DATABASE, ADDLINFO, PROCESSNAME, NBRROWS, METHOD)
            VALUES (NULL, 'Sample Load', 'SMPL_INFO', CURRENT_TIMESTAMP, current_database(), 'Record Count for ' || RptStateCd || ' state is : ' || CAST(SmplsRcrdAftrCnt AS VARCHAR(100)), 'dbo.LOAD_RPT_US_STATE_SMPL_DATA', SmplsRcrdAftrCnt, 'REPLACE');
        END LOOP;

        CLOSE state_cursor;

    EXCEPTION
        WHEN OTHERS THEN
            INSERT INTO dbo.MASTERRUNLOG (PARENTDESC, SHORTDESC, TABLENAME, UPDATETIME, DATABASE, ADDLINFO, PROCESSNAME, NBRROWS, METHOD)
            VALUES (NULL, 'Sample Load', 'SMPL_INFO', CURRENT_TIMESTAMP, current_database(), 'ERROR: Error Number = ' || '0' || ' | Error Message = ' || COALESCE(SQLERRM, ''), 'dbo.LOAD_RPT_US_STATE_SMPL_DATA', NULL, NULL);
            RETURN;
    END;

    DROP TABLE IF EXISTS dbo.BEST_US_STATE_NPI;	  
    PERFORM pg_sleep(1);

    INSERT INTO dbo.MASTERRUNLOG (PARENTDESC, SHORTDESC, TABLENAME, UPDATETIME, DATABASE, ADDLINFO, PROCESSNAME, NBRROWS, METHOD)
    VALUES (NULL, 'Sample Load', 'SMPL_INFO', CURRENT_TIMESTAMP, current_database(), 'Sample Load for US States Ended', 'dbo.LOAD_RPT_US_STATE_SMPL_DATA', NULL, 'REPLACE');
END;
$BODY$;
ALTER PROCEDURE dbo.load_rpt_us_state_smpl_data(character varying)
    OWNER TO pgadmin;
