-- ============================================================
-- PHASE 3 — The Rule Engine
-- Evaluates every item against every rule and produces one row
-- per (item, rule) violation. This is the heart of the framework.
-- ============================================================

-- Canonical brand list: the "golden" standard each brand should match
CREATE OR REPLACE TABLE item_dq.brand_standard AS
SELECT DISTINCT
  brand AS raw_brand,
  -- normalize: lowercase, strip punctuation & corporate suffixes, collapse spaces
  TRIM(REGEXP_REPLACE(
    REGEXP_REPLACE(LOWER(TRIM(brand)), r'\b(inc|llc|corp|co|ltd)\b', ''),
    r'[^a-z0-9 ]', '')) AS canonical_brand
FROM item_dq.raw_items
WHERE brand IS NOT NULL;

-- One row per violation
CREATE OR REPLACE TABLE item_dq.dq_violations AS
WITH checks AS (
  -- NOTE: the UNNEST must be aliased (chk) and its fields qualified,
  -- otherwise BigQuery cannot resolve rule_id/failed against raw_items.
  SELECT item_id, category, vendor, setup_source, guest_traffic_tier, chk.rule_id, chk.failed
  FROM item_dq.raw_items,
  UNNEST([
    STRUCT('DQ-001' AS rule_id, item_title IS NULL AS failed),
    ('DQ-002', item_title IS NOT NULL AND LENGTH(item_title) < 20),
    ('DQ-003', brand IS NULL),
    ('DQ-004', brand IS NOT NULL AND brand != INITCAP(TRIM(REGEXP_REPLACE(
                 REGEXP_REPLACE(LOWER(TRIM(brand)), r'\b(inc|llc|corp|co|ltd)\b',''), r'[^a-z0-9 ]','')))),
    ('DQ-005', item_description IS NULL),
    ('DQ-006', item_description IS NOT NULL AND LENGTH(item_description) < 40),
    ('DQ-007', image_count = 0),
    ('DQ-008', image_count = 1),
    ('DQ-009', upc IS NULL),
    ('DQ-010', upc IS NOT NULL AND NOT REGEXP_CONTAINS(upc, r'^[0-9]{12}$')),
    ('DQ-011', weight_lbs IS NULL),
    ('DQ-012', dimensions IS NULL),
    ('DQ-013', retail_price IS NULL OR retail_price <= 0),
    ('DQ-014', DATE_DIFF(DATE '2026-07-29', last_updated_date, DAY) > 365)
  ]) AS chk
)
SELECT
  c.item_id, c.category, c.vendor, c.setup_source, c.guest_traffic_tier,
  c.rule_id, r.rule_name, r.dimension, r.severity, r.guest_facing,
  -- Remediation priority: severity weight x guest traffic weight x guest-facing multiplier
  (CASE r.severity WHEN 'Critical' THEN 4 WHEN 'High' THEN 3 WHEN 'Medium' THEN 2 ELSE 1 END)
  * (CASE c.guest_traffic_tier WHEN 'High' THEN 3 WHEN 'Medium' THEN 2 ELSE 1 END)
  * (CASE WHEN r.guest_facing THEN 2 ELSE 1 END) AS priority_score
FROM checks c
JOIN item_dq.dq_rules r USING (rule_id)
WHERE c.failed;

SELECT COUNT(*) AS total_violations,
       COUNT(DISTINCT item_id) AS items_with_at_least_one_issue
FROM item_dq.dq_violations;
