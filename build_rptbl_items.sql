-- PROCEDURE: dbo.build_rptbl_items()

-- DROP PROCEDURE IF EXISTS dbo.build_rptbl_items();

CREATE OR REPLACE PROCEDURE dbo.build_rptbl_items(
	)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    var_Database VARCHAR(50);
    var_ProcessName VARCHAR(50);
    var_effectivestart DATE;
    var_effectiveend DATE;
    var_active VARCHAR(100);
    var_last_updt_dt DATE;
    var_last_updt_usr VARCHAR(100);
    var_rationale VARCHAR(200);
    error_catch$ERROR_NUMBER TEXT;
    error_catch$ERROR_SEVERITY TEXT;
    error_catch$ERROR_STATE TEXT;
    error_catch$ERROR_LINE TEXT;
    error_catch$ERROR_PROCEDURE TEXT;
    error_catch$ERROR_MESSAGE TEXT;
BEGIN
    var_Database := current_database();
    var_ProcessName := 'rbtbl_items';
    var_active := 'Active';
    var_last_updt_dt := clock_timestamp();
    var_last_updt_usr := 'pgadmin';
    var_rationale := 'Uploaded via Inbound folder';

    -- Log Execution Start Time
    INSERT INTO dbo.MasterRunLog (
        ParentDesc,
        ShortDesc,
        TableName,
        UpdateTime,
        DATABASE,
        AddlInfo,
        ProcessName
    )
    VALUES (
        NULL,
        'Load RPTBL_ITEMS',
        'RPTBL_ITEMS',
        clock_timestamp(),
        var_Database,
        'Process Started',
        var_ProcessName
    );

    BEGIN
        -- Get Effective Dates
        SELECT MAX(
                CASE
                    WHEN PARM_TYP = 'RPTBL_ITEMS Start Date'
                        THEN DATE_VAL
                END
            ),
            MAX(
                CASE
                    WHEN PARM_TYP = 'RPTBL_ITEMS End Date'
                        THEN DATE_VAL
                END
            )
        INTO var_effectivestart,
            var_effectiveend
        FROM dbo.PPS_PARMS
        WHERE --ENV_LVL = '1-DEV'
            --AND 
			PARM_TYP IN (
                'RPTBL_ITEMS Start Date',
                'RPTBL_ITEMS End Date'
            );

        -- Inactivate Records
        /* Set value of RCRD_STS_CD column as Inactive */
        UPDATE dbo.RPTBL_ITEMS
        SET RCRD_STS_CD = 'Temp Inactive'
        WHERE EFFCTV_START_DT = var_effectivestart
            AND EFFCTV_END_DT = var_effectiveend
            AND RCRD_STS_CD = 'Active';

        DROP TABLE IF EXISTS dbo.temp_rptbl_items;

        CREATE TABLE IF NOT EXISTS dbo.temp_rptbl_items (
            prod_id character varying(50) COLLATE pg_catalog."default" NOT NULL,
            src_prod_id character varying(50) COLLATE pg_catalog."default",
            effctv_start_dt date NOT NULL,
            effctv_end_dt date NOT NULL,
            item_desc character varying(255) COLLATE pg_catalog."default",
            item_val_amt numeric(12, 2),
            bnfts_ptnt_flg character varying(20) COLLATE pg_catalog."default",
            bnfts_hcp_flg character varying(20) COLLATE pg_catalog."default",
            prod_edctn_flg character varying(20) COLLATE pg_catalog."default",
            edctnl_mtrl_ctgry_cd character varying(20) COLLATE pg_catalog."default",
            last_updt_dt timestamp without time zone,
            last_updt_usr character varying(50) COLLATE pg_catalog."default",
            rcrd_sts_cd character varying(50) COLLATE pg_catalog."default",
            rationale text COLLATE pg_catalog."default" NOT NULL DEFAULT ''::text
        );

        INSERT INTO dbo.temp_rptbl_items (
            prod_id,
            src_prod_id,
            effctv_start_dt,
            effctv_end_dt,
            item_desc,
            item_val_amt,
            bnfts_ptnt_flg,
            bnfts_hcp_flg,
            prod_edctn_flg,
            edctnl_mtrl_ctgry_cd,
            last_updt_dt,
            last_updt_usr,
            rcrd_sts_cd,
            rationale
        )
        SELECT
            MGPV.PROD_ID,
            MGPV.EDCTNL_MTRL_ID AS SRC_PROD_ID,
            var_effectivestart AS EFFCTV_START_DT,
            var_effectiveend AS EFFCTV_END_DT,
            MGPV.PROD_NM AS ITEM_DESC,
            CAST(MGPPV.PRC_AMT AS NUMERIC(12, 2)) AS ITEM_VAL_AMT,
            CASE
                WHEN EXISTS (
                        SELECT 1
                        FROM MTM_ODS_OWNER.MTM_GH_EDCTNL_ITEM_DTL_VW
                        WHERE ATTRIBUTE_TYP = 'AUDIENCE'
                            AND ATTRIBUTE_VAL = 'CONSUMER'
                            AND PROD_ID = MGPV.PROD_ID
                    )
                    THEN 'Y'
                ELSE 'N'
            END AS BNFTS_PTNT_FLG,
            CASE
                WHEN EXISTS (
                        SELECT 1
                        FROM MTM_ODS_OWNER.MTM_GH_EDCTNL_ITEM_DTL_VW
                        WHERE ATTRIBUTE_TYP = 'AUDIENCE'
                            AND ATTRIBUTE_VAL IN (
                                'PHYSICIAN',
                                'DIABETES EDUCATOR',
                                'PHARMACIST',
                                'HCP',
                                'NURSE'
                            )
                            AND PROD_ID = MGPV.PROD_ID
                    )
                    THEN 'Y'
                ELSE 'N'
            END AS BNFTS_HCP_FLG,
            CASE
                WHEN EXISTS (
                        SELECT 1
                        FROM MTM_ODS_OWNER.MTM_GH_EDCTNL_ITEM_DTL_VW
                        WHERE ATTRIBUTE_TYP = 'BRAND'
                            AND ATTRIBUTE_VAL IN (
                                SELECT DISTINCT PROD_EDCTN_BRND_NM
                                FROM dbo.RPT_PROD_EDCTN
                            )
                            AND PROD_ID = MGPV.PROD_ID
                    )
                    THEN 'Y'
                ELSE 'N'
            END AS PROD_EDCTN_FLG,
            MGPV.EDCTNL_MTRL_CTGRY_CD,
            var_last_updt_dt AS LAST_UPDT_DT,
            var_last_updt_usr AS LAST_UPDT_USR,
            var_active AS RCRD_STS_CD,
            var_rationale AS RATIONALE
        FROM (
            SELECT *
            FROM MTM_ODS_OWNER.MTM_GH_PROD_VW
            WHERE PROD_TYP = 'EDUCATIONAL'
                AND TRACKABLE_ITEM = 'Y'
                AND (var_effectivestart <= END_DT)
                AND (var_effectiveend >= START_DT)
        ) AS MGPV
        INNER JOIN (
            SELECT
                PROD_ID,
                MAX(END_DT) AS END_DT,
                PRC_AMT
            FROM MTM_ODS_OWNER.MTM_GH_PROD_PRC_VW
            WHERE PRC_TYP_CD = 'FMV'
                AND (var_effectivestart <= END_DT)
                AND (var_effectiveend >= START_DT)
            GROUP BY
                PROD_ID,
                PRC_AMT
            HAVING PRC_AMT > 0
        ) AS MGPPV ON (MGPPV.PROD_ID = MGPV.PROD_ID)
        WHERE NOT EXISTS (
            SELECT 1
            FROM MTM_ODS_OWNER.MTM_GH_PROD_PRC_VW MGPPV_IN
            WHERE MGPPV.PROD_ID = MGPPV_IN.PROD_ID
                AND MGPPV_IN.END_DT > MGPPV.END_DT
        );

		-- Insert New Records with rcrd_sts_cd as Active
        INSERT INTO dbo.rptbl_items (
            prod_id,
            src_prod_id,
            effctv_start_dt,
            effctv_end_dt,
            item_desc,
            item_val_amt,
            bnfts_ptnt_flg,
            bnfts_hcp_flg,
            prod_edctn_flg,
            edctnl_mtrl_ctgry_cd,
            last_updt_dt,
            last_updt_usr,
            rcrd_sts_cd,
            rationale
        )
        SELECT
            prod_id,
            src_prod_id,
            effctv_start_dt,
            effctv_end_dt,
            item_desc,
            item_val_amt,
            bnfts_ptnt_flg,
            bnfts_hcp_flg,
            prod_edctn_flg,
            edctnl_mtrl_ctgry_cd,
            last_updt_dt,
            last_updt_usr,
            rcrd_sts_cd,
            rationale
        FROM dbo.temp_rptbl_items s
        WHERE NOT EXISTS (
            SELECT 1
            FROM dbo.rptbl_items t
            WHERE t.prod_id = s.prod_id
                AND t.effctv_start_dt = s.effctv_start_dt
                AND t.effctv_end_dt = s.effctv_end_dt
        );

		-- Update modified existing Records with rcrd_sts_cd as Active
        UPDATE dbo.rptbl_items AS t
        SET src_prod_id = s.src_prod_id,
            item_desc = s.item_desc,
            item_val_amt = s.item_val_amt,
            bnfts_ptnt_flg = s.bnfts_ptnt_flg,
            bnfts_hcp_flg = s.bnfts_hcp_flg,
            prod_edctn_flg = s.prod_edctn_flg,
            edctnl_mtrl_ctgry_cd = s.edctnl_mtrl_ctgry_cd,
			rcrd_sts_cd = var_active,
			LAST_UPDT_DT = var_last_updt_dt,
			LAST_UPDT_USR = var_last_updt_usr
        FROM dbo.temp_rptbl_items AS s
        WHERE t.prod_id = s.prod_id
            AND t.effctv_start_dt = s.effctv_start_dt
            AND t.effctv_end_dt = s.effctv_end_dt
            AND (
                t.src_prod_id <> s.src_prod_id
                OR t.item_desc <> s.item_desc
                OR t.item_val_amt <> s.item_val_amt
                OR t.bnfts_ptnt_flg <> s.bnfts_ptnt_flg
                OR t.bnfts_hcp_flg <> s.bnfts_hcp_flg
                OR t.prod_edctn_flg <> s.prod_edctn_flg
                OR t.edctnl_mtrl_ctgry_cd <> s.edctnl_mtrl_ctgry_cd
            )
            AND EXISTS (
                SELECT 1
                FROM dbo.rptbl_items t
                WHERE t.prod_id = s.prod_id
                    AND t.effctv_start_dt = s.effctv_start_dt
                    AND t.effctv_end_dt = s.effctv_end_dt
            );

		-- Update rcrd_sts_cd to Active if there is no change in data
		UPDATE dbo.rptbl_items AS t
        SET rcrd_sts_cd = var_active
        FROM dbo.temp_rptbl_items AS s
        WHERE t.prod_id = s.prod_id
            AND t.effctv_start_dt = s.effctv_start_dt
            AND t.effctv_end_dt = s.effctv_end_dt
            AND (
                t.src_prod_id = s.src_prod_id
                AND t.item_desc = s.item_desc
                AND t.item_val_amt = s.item_val_amt
                AND t.bnfts_ptnt_flg = s.bnfts_ptnt_flg
                AND t.bnfts_hcp_flg = s.bnfts_hcp_flg
                AND t.prod_edctn_flg = s.prod_edctn_flg
                AND t.edctnl_mtrl_ctgry_cd = s.edctnl_mtrl_ctgry_cd
            )
            AND EXISTS (
                SELECT 1
                FROM dbo.rptbl_items t
                WHERE t.prod_id = s.prod_id
                    AND t.effctv_start_dt = s.effctv_start_dt
                    AND t.effctv_end_dt = s.effctv_end_dt
            );

		-- Update rcrd_sts_cd to Inactive if records already exists but no refrence found
		UPDATE dbo.RPTBL_ITEMS
        SET RCRD_STS_CD = 'Inactive'
		, LAST_UPDT_DT = var_last_updt_dt
		, LAST_UPDT_USR = var_last_updt_usr
        WHERE EFFCTV_START_DT = var_effectivestart
            AND EFFCTV_END_DT = var_effectiveend
            AND RCRD_STS_CD = 'Temp Inactive';

        INSERT INTO dbo.MasterRunLog (
            ParentDesc,
            ShortDesc,
            TableName,
            UpdateTime,
            DATABASE,
            AddlInfo,
            ProcessName
        )
        VALUES (
            NULL,
            'Load RPTBL_ITEMS',
            'RPTBL_ITEMS',
            clock_timestamp(),
            var_Database,
            'Process Ended',
            var_ProcessName
        );
		
		DROP TABLE IF EXISTS dbo.temp_rptbl_items;

        EXCEPTION
            WHEN others THEN
                error_catch$ERROR_NUMBER := '0';
                error_catch$ERROR_SEVERITY := '0';
                error_catch$ERROR_LINE := '0';
                error_catch$ERROR_PROCEDURE := 'BUILD_SMPL_INFO_TBL';

                GET STACKED DIAGNOSTICS error_catch$ERROR_STATE = RETURNED_SQLSTATE,
                    error_catch$ERROR_MESSAGE = MESSAGE_TEXT;

        INSERT INTO dbo.MasterRunLog (
            ParentDesc,
            ShortDesc,
            TableName,
            UpdateTime,
            DATABASE,
            AddlInfo,
            ProcessName
        )
        VALUES (
            NULL,
            'Load RPTBL_ITEMS',
            'RPTBL_ITEMS',
            clock_timestamp(),
            var_Database,
            'ERROR: | Error Number = '
                || COALESCE(CAST(error_catch$ERROR_NUMBER AS VARCHAR(10)), '')
                || ' | Error Line = '
                || COALESCE(CAST(error_catch$ERROR_LINE AS VARCHAR(10)), '')
                || ' | Error Message = '
                || COALESCE(error_catch$ERROR_MESSAGE, ''),
            var_ProcessName
        );
		
		DROP TABLE IF EXISTS dbo.temp_rptbl_items;

    END;
END;
$BODY$;
ALTER PROCEDURE dbo.build_rptbl_items()
    OWNER TO pgadmin;
