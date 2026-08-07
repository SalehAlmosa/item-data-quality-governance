-- ============================================================
-- PHASE 4 — DQ Scorecards, Root-Cause Analysis, Prioritization
-- These are the "DQ performance metrics" a governance team
-- monitors and acts on.
-- ============================================================

-- ---------- 4.1  ENTERPRISE SCORECARD: the four DQ dimensions ----------
-- Score = % of item/rule checks that PASSED within each dimension.
CREATE OR REPLACE TABLE item_dq.gold_dimension_scorecard AS
WITH totals AS (
  SELECT r.dimension, COUNT(*) * (SELECT COUNT(*) FROM item_dq.raw_items) AS checks_run
  FROM item_dq.dq_rules r GROUP BY r.dimension
),
fails AS (
  SELECT dimension, COUNT(*) AS violations
  FROM item_dq.dq_violations GROUP BY dimension
)
SELECT
  t.dimension,
  t.checks_run,
  COALESCE(f.violations, 0) AS violations,
  ROUND(100 * (1 - COALESCE(f.violations,0) / t.checks_run), 2) AS dq_score_pct
FROM totals t LEFT JOIN fails f USING (dimension)
ORDER BY dq_score_pct;

-- ---------- 4.2  ITEM-LEVEL HEALTH ----------
CREATE OR REPLACE TABLE item_dq.gold_item_health AS
SELECT
  i.item_id, i.category, i.vendor, i.setup_source, i.guest_traffic_tier,
  COUNT(v.rule_id) AS violation_count,
  COALESCE(SUM(v.priority_score), 0) AS total_priority_score,
  COUNTIF(v.severity = 'Critical') AS critical_violations,
  CASE WHEN COUNT(v.rule_id) = 0 THEN 'Clean'
       WHEN COUNTIF(v.severity = 'Critical') > 0 THEN 'Critical'
       WHEN COUNT(v.rule_id) >= 3 THEN 'At Risk'
       ELSE 'Minor Issues' END AS health_status
FROM item_dq.raw_items i
LEFT JOIN item_dq.dq_violations v USING (item_id)
GROUP BY 1,2,3,4,5;

-- Health distribution (headline metric)
SELECT health_status, COUNT(*) AS items,
       ROUND(100*COUNT(*)/SUM(COUNT(*)) OVER (), 1) AS pct_of_catalog
FROM item_dq.gold_item_health
GROUP BY health_status ORDER BY items DESC;

-- ---------- 4.3  ROOT CAUSE: which SETUP SOURCE creates the most defects? ----------
SELECT
  i.setup_source,
  COUNT(DISTINCT i.item_id) AS items,
  COUNT(v.rule_id) AS violations,
  ROUND(COUNT(v.rule_id) / COUNT(DISTINCT i.item_id), 2) AS violations_per_item
FROM item_dq.raw_items i
LEFT JOIN item_dq.dq_violations v USING (item_id)
GROUP BY i.setup_source
ORDER BY violations_per_item DESC;

-- ---------- 4.4  ROOT CAUSE: vendor scorecard (who to partner with) ----------
SELECT
  i.vendor,
  COUNT(DISTINCT i.item_id) AS items,
  COUNT(v.rule_id) AS violations,
  ROUND(COUNT(v.rule_id) / COUNT(DISTINCT i.item_id), 2) AS violations_per_item,
  COUNTIF(v.severity = 'Critical') AS critical_violations
FROM item_dq.raw_items i
LEFT JOIN item_dq.dq_violations v USING (item_id)
GROUP BY i.vendor
ORDER BY violations_per_item DESC;

-- ---------- 4.5  RULE PERFORMANCE: which rules fire most? ----------
SELECT
  v.rule_id, r.rule_name, r.dimension, r.severity, r.guest_facing,
  COUNT(*) AS violations,
  ROUND(100 * COUNT(*) / (SELECT COUNT(*) FROM item_dq.raw_items), 1) AS pct_of_catalog
FROM item_dq.dq_violations v
JOIN item_dq.dq_rules r USING (rule_id)
GROUP BY 1,2,3,4,5
ORDER BY violations DESC;

-- ---------- 4.6  REMEDIATION WORK QUEUE (guest impact first) ----------
-- The actionable output: what should the team fix first?
SELECT
  item_id, category, vendor, guest_traffic_tier,
  violation_count, critical_violations, total_priority_score
FROM item_dq.gold_item_health
WHERE health_status IN ('Critical','At Risk')
ORDER BY total_priority_score DESC
LIMIT 100;

-- ---------- 4.7  CATEGORY VIEW (where guests feel it most) ----------
SELECT
  i.category,
  COUNT(DISTINCT i.item_id) AS items,
  COUNTIF(v.guest_facing) AS guest_facing_violations,
  ROUND(100 * COUNT(DISTINCT IF(v.rule_id IS NOT NULL, i.item_id, NULL)) / COUNT(DISTINCT i.item_id), 1) AS pct_items_with_issues
FROM item_dq.raw_items i
LEFT JOIN item_dq.dq_violations v USING (item_id)
GROUP BY i.category
ORDER BY pct_items_with_issues DESC;
