-- PROCEDURE: dbo.get_sdm_keytables(text, text)

-- DROP PROCEDURE IF EXISTS dbo.get_sdm_keytables(text, text);

CREATE OR REPLACE PROCEDURE dbo.get_sdm_keytables(
	IN var_list text DEFAULT NULL::text,
	IN var_persona text DEFAULT NULL::text)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    var_query TEXT;
	tmp_name varchar(256);
BEGIN

	tmp_name:= 'read_get_sdm_keytables';
	EXECUTE 'drop table if exists ' || tmp_name;
	
		IF ((var_list = '' OR var_list IS NULL) and LOWER(var_persona) = LOWER('Publication lead')) THEN
		var_query := 'SELECT
			distinct t.table_name
			FROM information_schema.tables AS t
			WHERE t.table_schema = ''dbo''
			and t.table_name in (
				''rpt_overrides''
				, ''rpt_rcrd_updt_rqsts''
				, ''rpt_submsn''
				, ''rpt_comment''
				, ''rpt_rcrd_add_rqsts''
				)
			ORDER BY t.table_name ASC;';
		END IF;

		IF ((var_list = '' OR var_list IS NULL) and LOWER(var_persona) = LOWER('Management Leadership')) THEN
		var_query := 'SELECT
			distinct t.table_name
			FROM information_schema.tables AS t
			WHERE t.table_schema = ''dbo''
			and t.table_name in (
				''rpt_overrides''
				, ''rpt_rcrd_updt_rqsts''
				, ''rpt_submsn''
				, ''rpt_comment''
				, ''rpt_rcrd_add_rqsts''
				)
			ORDER BY t.table_name ASC;';
		END IF;
		
		IF ((var_list = '' OR var_list IS NULL) and LOWER(var_persona) = LOWER('Data Analyst')) THEN
		var_query := 'SELECT
			distinct t.table_name
			FROM information_schema.tables AS t
			WHERE t.table_schema = ''dbo''
			and t.table_name in (
				''rpt_comment''
				, ''rpt_us_hco_data''
				, ''trial_info_data''
				)
			ORDER BY t.table_name ASC;';
		END IF;
		
		IF ((var_list = '' OR var_list IS NULL) and LOWER(var_persona) = LOWER('Gtitadmin Support')) THEN
		var_query := 'SELECT
			distinct t.table_name
			FROM information_schema.tables AS t
			WHERE t.table_schema = ''dbo''
			and t.table_name in (
				''rpt_overrides''
				, ''pps_code_values''
				, ''pps_parms''
				, ''rpt_file_cntrl''
				, ''rpt_format_rules''
				)
			ORDER BY t.table_name ASC;';
		END IF;
		
		IF ((var_list = '' OR var_list IS NULL) and LOWER(var_persona) = LOWER('Super User')) THEN
		var_query := 'SELECT
			distinct t.table_name
			FROM information_schema.tables AS t
			WHERE t.table_schema = ''dbo''
			and t.table_name in (
				''rpt_overrides''
				, ''rpt_rcrd_updt_rqsts''
				, ''rpt_submsn''
				, ''rpt_comment''
				, ''rpt_rcrd_add_rqsts''
				)
			ORDER BY t.table_name ASC;';
		END IF;
		
		IF ((var_list = '' OR var_list IS NULL) and LOWER(var_persona) = LOWER('Natc')) THEN
		var_query := 'SELECT
			distinct t.table_name
			FROM information_schema.tables AS t
			WHERE t.table_schema = ''dbo''
			and t.table_name in (
				''rpt_comment''
				, ''rpt_us_hco_data''
				, ''trial_info_data''
				)
			ORDER BY t.table_name ASC;';
		END IF;
		
		IF (LOWER(var_list) = LOWER('all') and (var_persona = '' OR var_persona IS NULL)) THEN
		var_query := 'SELECT
			distinct t.table_name
			FROM information_schema.tables AS t
			WHERE t.table_schema = ''dbo''
			and t.table_name in (
				''co_cust_alt_id''
				, ''co_cust_ctgry''
				, ''cust_cntry_prfrd_ids''
				, ''empl_info''
				, ''nv_sales_rep_id''
				, ''or_sales_rep_id''
				, ''rpt_belgium_target_cols''
				, ''rpt_canada_target_cols''
				, ''rpt_cntrl''
				, ''rpt_cntry''
				, ''rpt_colombia_target_cols''
				, ''rpt_comment''
				, ''rpt_efpia_agg_types''
				, ''rpt_efpia_target_cols''
				, ''rpt_extract_flds''
				, ''rpt_extract_genl''
				, ''rpt_file_cntrl''
				, ''rpt_format_rules''
				, ''rpt_fr_hco_category''
				, ''rpt_fr_occupation''
				, ''rpt_fr_target_cols''
				, ''rpt_fr_title''
				, ''rpt_inclusion_rules''
				, ''rpt_overrides''
				, ''rpt_po_fnd_lctn''
				, ''rpt_prod_edctn''
				, ''rpt_rcrd_add_rqsts''
				, ''rpt_rcrd_updt_rqsts''
				, ''rpt_sa_title''
				, ''rpt_saudi_target_cols''
				, ''rpt_selection_criteria''
				, ''rpt_state_cntrctd_roles''
				, ''rpt_state_lic_excptn''
				, ''rpt_state_ma_rcp''
				, ''rpt_state_nv_smpl_data''
				, ''rpt_state_rptblty_crdntls''
				, ''rpt_state_smpl_prod_dtl''
				, ''rpt_state_spnd_clsfctn''
				, ''rpt_state_vt_hcp_rcp''
				, ''rpt_state_vt_smpl_data''
				, ''rpt_submsn''
				, ''rpt_submsn_removal''
				, ''rpt_summary_rules''
				, ''rpt_update_rules''
				, ''rpt_us_hco_data''
				, ''rpt_vrfctn_rules''
				, ''rptbl_items''
				, ''sa_cust_alt_id''
				, ''source_blocked_cust''
				, ''sunshine_general_buckets''
				, ''sunshine_pre_clin_cost_ctrs''
				, ''sunshine_prod_info''
				, ''sunshine_prod_info_save''
				, ''sunshine_research_buckets''
				, ''sunshine_rptbl_cmpny_codes''
				, ''sunshine_spclty_xref''
				, ''sunshine_teaching_hospital''
				, ''trial_info''
				, ''trial_info_data''
				, ''unapld_rsrch_aggrcrd''
				, ''update_mapping_tbl''
				)
			ORDER BY t.table_name ASC;';
		END IF;
			
		--RAISE Notice '%', var_query;
		
		EXECUTE  'create temp table ' || tmp_name || ' as ' || var_query;

END;
$BODY$;
ALTER PROCEDURE dbo.get_sdm_keytables(text, text)
    OWNER TO pgadmin;
