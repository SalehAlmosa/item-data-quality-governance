-- ============================================================
-- PHASE 1 — Build the simulated product catalog
-- Project: Retail Item Data Quality & Governance Framework
--
-- Creates ~12,000 items with realistic data-quality defects.
-- Defect RATES vary by setup_source on purpose, so the root-cause
-- analysis in Phase 4 has a real signal to find.
-- Deterministic (FARM_FINGERPRINT, no RAND) = reproducible.
-- ============================================================

CREATE SCHEMA IF NOT EXISTS item_dq OPTIONS(location = 'US');

CREATE OR REPLACE TABLE item_dq.raw_items AS
WITH n AS (SELECT i FROM UNNEST(GENERATE_ARRAY(1, 12000)) AS i),
cats  AS (SELECT ['Apparel','Home','Grocery','Electronics','Beauty','Toys','Sporting Goods','Baby'] AS a),
vends AS (SELECT ['Northline Supply','Cedar & Co','Vertex Goods','Harborview Brands','Lakeside Mfg','Ironwood Partners','Summit Home','Blue Prairie'] AS a),
canon AS (SELECT ['Acme','Rivet','Nordic Peak','Threadline','Cobalt','Everline'] AS a),  -- canonical brand names
srcs  AS (SELECT ['Vendor Portal','Internal Setup','Bulk Upload','Legacy Migration'] AS a)
SELECT
  item_id, category, vendor, src AS setup_source, item_title, brand, item_description,
  image_count, upc, weight_lbs, dimensions, retail_price, last_updated_date, guest_traffic_tier
FROM (
  SELECT
    100000 + i AS item_id,
    (SELECT a FROM cats)[OFFSET(MOD(ABS(FARM_FINGERPRINT(CONCAT('c',i))),8))]  AS category,
    (SELECT a FROM vends)[OFFSET(MOD(ABS(FARM_FINGERPRINT(CONCAT('v',i))),8))] AS vendor,
    src,

    -- TITLE: missing/thin rates are ~3x worse for Legacy Migration
    CASE
      WHEN MOD(ABS(FARM_FINGERPRINT(CONCAT('t',i))),100) < IF(src='Legacy Migration',9,3)  THEN NULL
      WHEN MOD(ABS(FARM_FINGERPRINT(CONCAT('t',i))),100) < IF(src='Legacy Migration',26,11) THEN CONCAT('Item ', CAST(i AS STRING))
      ELSE CONCAT('Premium ', (SELECT a FROM cats)[OFFSET(MOD(ABS(FARM_FINGERPRINT(CONCAT('c',i))),8))],
                  ' Product Model ', CAST(i AS STRING), ' - Standard Size')
    END AS item_title,

    -- BRAND: mostly canonical; ~14% corrupted (lowercase or " Inc" suffix)
    CASE
      WHEN MOD(ABS(FARM_FINGERPRINT(CONCAT('b',i))),100) < 3  THEN NULL
      WHEN MOD(ABS(FARM_FINGERPRINT(CONCAT('b',i))),100) < 10 THEN LOWER(base_brand)
      WHEN MOD(ABS(FARM_FINGERPRINT(CONCAT('b',i))),100) < 17 THEN CONCAT(base_brand, ' Inc')
      ELSE base_brand
    END AS brand,

    CASE
      WHEN MOD(ABS(FARM_FINGERPRINT(CONCAT('d',i))),100) < IF(src='Legacy Migration',18,7)  THEN NULL
      WHEN MOD(ABS(FARM_FINGERPRINT(CONCAT('d',i))),100) < IF(src='Legacy Migration',32,17) THEN 'Good product.'
      ELSE 'A detailed product description covering materials, care instructions, dimensions, and intended use for the guest.'
    END AS item_description,

    -- IMAGES: Bulk Upload is the weak channel here
    CASE
      WHEN MOD(ABS(FARM_FINGERPRINT(CONCAT('img',i))),100) < IF(src='Bulk Upload',15,6)  THEN 0
      WHEN MOD(ABS(FARM_FINGERPRINT(CONCAT('img',i))),100) < IF(src='Bulk Upload',38,22) THEN 1
      ELSE 2 + MOD(ABS(FARM_FINGERPRINT(CONCAT('img2',i))),5)
    END AS image_count,

    -- UPC: should be exactly 12 digits
    CASE
      WHEN MOD(ABS(FARM_FINGERPRINT(CONCAT('u',i))),100) < IF(src='Legacy Migration',11,3) THEN NULL
      WHEN MOD(ABS(FARM_FINGERPRINT(CONCAT('u',i))),100) < IF(src='Legacy Migration',22,7) THEN CONCAT('UPC-', CAST(100000+i AS STRING))
      ELSE LPAD(CAST(MOD(ABS(FARM_FINGERPRINT(CONCAT('u2',i))), 999999999999) AS STRING), 12, '0')
    END AS upc,

    CASE WHEN MOD(ABS(FARM_FINGERPRINT(CONCAT('w',i))),100) < IF(src='Bulk Upload',19,8) THEN NULL
         ELSE ROUND(0.2 + MOD(ABS(FARM_FINGERPRINT(CONCAT('w2',i))),400)/10, 2) END AS weight_lbs,
    CASE WHEN MOD(ABS(FARM_FINGERPRINT(CONCAT('dim',i))),100) < IF(src='Bulk Upload',23,9) THEN NULL
         ELSE CONCAT(CAST(2+MOD(ABS(FARM_FINGERPRINT(CONCAT('l',i))),30)  AS STRING),'x',
                     CAST(2+MOD(ABS(FARM_FINGERPRINT(CONCAT('w3',i))),20) AS STRING),'x',
                     CAST(1+MOD(ABS(FARM_FINGERPRINT(CONCAT('h',i))),15)  AS STRING)) END AS dimensions,

    CASE WHEN MOD(ABS(FARM_FINGERPRINT(CONCAT('p',i))),100) < 2 THEN 0.0
         ELSE ROUND(2.99 + MOD(ABS(FARM_FINGERPRINT(CONCAT('p2',i))),9000)/100, 2) END AS retail_price,

    -- TIMELINESS: realistic skew — 62% updated <180d, 26% 180–365d, 12% stale
    DATE_SUB(DATE '2026-07-29', INTERVAL
      CASE
        WHEN MOD(ABS(FARM_FINGERPRINT(CONCAT('lu',i))),100) < 62 THEN MOD(ABS(FARM_FINGERPRINT(CONCAT('lu2',i))),180)
        WHEN MOD(ABS(FARM_FINGERPRINT(CONCAT('lu',i))),100) < 88 THEN 180 + MOD(ABS(FARM_FINGERPRINT(CONCAT('lu2',i))),185)
        ELSE 366 + MOD(ABS(FARM_FINGERPRINT(CONCAT('lu2',i))),700)
      END DAY) AS last_updated_date,

    -- GUEST TRAFFIC TIER: drives remediation priority
    CASE
      WHEN MOD(ABS(FARM_FINGERPRINT(CONCAT('tr',i))),100) < 12 THEN 'High'
      WHEN MOD(ABS(FARM_FINGERPRINT(CONCAT('tr',i))),100) < 45 THEN 'Medium'
      ELSE 'Low'
    END AS guest_traffic_tier
  FROM n,
  UNNEST([STRUCT(
    (SELECT a FROM srcs)[OFFSET(MOD(ABS(FARM_FINGERPRINT(CONCAT('s',i))),4))]  AS src,
    (SELECT a FROM canon)[OFFSET(MOD(ABS(FARM_FINGERPRINT(CONCAT('b2',i))),6))] AS base_brand)])
);

-- ✅ Verified result: 12,000 items · 8 vendors · 8 categories · 4 setup sources
SELECT COUNT(*) AS total_items,
       COUNT(DISTINCT vendor) AS vendors,
       COUNT(DISTINCT category) AS categories,
       COUNT(DISTINCT setup_source) AS setup_sources
FROM item_dq.raw_items;
