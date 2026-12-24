# Baseline before the restructure (task 0.2)

Date: 2026-12-12. Repository `CC_SUIT_MAESTRA`, branch `feature/tenant-provisioning-automation`, working tree clean, Node 22.22.3.

| Check | Result |
|---|---|
| `npm run test:unit` | 114 suites passed (1 skipped), 1529 tests passed, 9 skipped |
| `npm run test:db` | 67 suites passed, 782 tests passed (678 s) |
| `npm run build` + `npx serverless package --stage local` | packaged, 26 s, 1 deprecation notice |

Row counts of the local `cc_maestra` database after `db:migrate` and the DB suite (37 tables, `public` schema):

- attribute_definition 0
- audit_log 0
- barcode 0
- barcode_prefix_rule 18
- barcode_scale_pattern 0
- change_feed 0
- cost_event 0
- cost_record 0
- country_profile 0
- country_profile_load 0
- customer_segment 0
- databasechangelog 35
- databasechangeloglock 1
- presentation 0
- price_entry 0
- price_list 0
- price_list_assignment 0
- price_override 0
- processed_event 0
- product 0
- product_category 0
- product_tax_assignment 0
- rejected_event 0
- store_ref 0
- supplier_ref 0
- tax_category 0
- tax_rate 0
- tenant_barcode_setting 0
- tenant_change_counter 0
- tenant_cost_setting 0
- tenant_feed_state 0
- tenant_ref 0
- terminal_sync_status 0
- unit_of_measure 0
- unit_of_measure_template 5
- variant 0
- variant_supplier 0
