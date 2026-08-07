-- ============================================================
-- PHASE 2 — The governed Rule Catalog
-- Every DQ rule is registered here with an owner, dimension,
-- severity, and whether it is guest-facing. This IS the
-- "rule governance" layer: rules are defined once, centrally,
-- and every measurement references this table.
-- ============================================================

CREATE OR REPLACE TABLE item_dq.dq_rules AS
SELECT * FROM UNNEST([
  STRUCT('DQ-001' AS rule_id, 'Title present'            AS rule_name, 'Completeness' AS dimension, 'Critical' AS severity, TRUE  AS guest_facing, 'Item must have a title' AS description),
  ('DQ-002', 'Title meets minimum length',  'Relevancy',    'High',     TRUE,  'Title must be at least 20 characters to support search and guest clarity'),
  ('DQ-003', 'Brand present',               'Completeness', 'High',     TRUE,  'Item must have a brand'),
  ('DQ-004', 'Brand format standardized',   'Accuracy',     'Medium',   TRUE,  'Brand must match the canonical (normalized) brand value'),
  ('DQ-005', 'Description present',         'Completeness', 'High',     TRUE,  'Item must have a description'),
  ('DQ-006', 'Description meets min length','Relevancy',    'Medium',   TRUE,  'Description must be at least 40 characters'),
  ('DQ-007', 'At least one image',          'Completeness', 'Critical', TRUE,  'Item must have at least one image'),
  ('DQ-008', 'Multiple images present',     'Relevancy',    'Low',      TRUE,  'Items should have 2+ images for a strong guest experience'),
  ('DQ-009', 'UPC present',                 'Completeness', 'Critical', FALSE, 'Item must have a UPC'),
  ('DQ-010', 'UPC format valid',            'Accuracy',     'Critical', FALSE, 'UPC must be exactly 12 numeric digits'),
  ('DQ-011', 'Weight present',              'Completeness', 'High',     FALSE, 'Shipping weight required for fulfillment'),
  ('DQ-012', 'Dimensions present',          'Completeness', 'High',     FALSE, 'Package dimensions required for fulfillment'),
  ('DQ-013', 'Retail price valid',          'Accuracy',     'Critical', TRUE,  'Retail price must be greater than zero'),
  ('DQ-014', 'Record maintained in 365 days','Timeliness',  'Medium',   FALSE, 'Item data must be reviewed/updated at least annually')
]);

SELECT dimension, COUNT(*) AS rules, STRING_AGG(rule_id, ', ' ORDER BY rule_id) AS rule_ids
FROM item_dq.dq_rules
GROUP BY dimension
ORDER BY dimension;
