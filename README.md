# Retail Item Data Quality & Governance Framework

I built a data quality framework for a retail product catalog — the item data behind an online store. It scores quality across four dimensions, digs into *why* the defects are happening, and ranks what to fix first based on how many guests would actually see the problem.

**What I found:** 74.7% of items have at least one defect. But the defects aren't random. Two of the four ways items get into the system — **Legacy Migration** and **Bulk Upload** — produce about 46% more defects per item than the other two. Legacy Migration alone accounts for 2.4× the critical defects of internal setup. So the real fix isn't cleaning up the catalog. It's stopping bad data at the door.

## Why I built it

Item data is what the guest actually sees. A missing image, a broken UPC, a brand spelled three different ways — each one is friction for the shopper and a headache for search, fulfillment, and pricing downstream. I wanted to treat data quality as something you can measure, govern, and act on, instead of a cleanup project that never ends.

## How it works

**1. A rule catalog** — 14 rules, each with an ID, a dimension, a severity, and a flag for whether the guest sees it. They all live in one table. That way everyone measures "completeness" the same way, and changing a rule happens in one place instead of ten scattered queries.

| Dimension | The question it answers | Example rules |
|---|---|---|
| **Completeness** | Is the required info there? | Title, brand, image, UPC, weight, dimensions |
| **Accuracy** | Is it correct? | UPC is 12 digits, brand matches standard, price > 0 |
| **Timeliness** | Is it current? | Reviewed in the last 365 days |
| **Relevancy** | Is it good enough for a guest? | Title ≥ 20 chars, description ≥ 40 chars, 2+ images |

**2. A rule engine** — checks all 12,000 items against all 14 rules in one pass and writes out a row for every violation.

**3. A priority score** — because not every defect is worth the same:
```
priority = severity (1–4) × guest traffic (1–3) × guest-facing (1 or 2)
```
A missing image on a popular item beats a stale timestamp on one nobody visits.

**4. Root cause analysis** — I sliced the violations by intake channel, vendor, and category to find where the problems start, not just where they show up.

## What the numbers say

**Catalog health**

| Status | Items | % |
|---|---:|---:|
| Clean | 3,032 | 25.3% |
| Minor Issues | 5,523 | 46.0% |
| At Risk (3+ violations) | 623 | 5.2% |
| **Critical** | **2,822** | **23.5%** |

15,169 violations across 12,000 items.

**Scores by dimension** (100 = everything passes)

| Dimension | Score |
|---|---:|
| Relevancy | **87.2** |
| Timeliness | 88.0 |
| Completeness | 92.2 |
| Accuracy | 92.9 |

Relevancy is the weak spot. The catalog is mostly *filled in* — it's just not always good enough for someone actually shopping. Thin titles, one-line descriptions, single images.

**Where the defects come from**

| Intake channel | Violations per item | Critical |
|---|---:|---:|
| **Legacy Migration** | **1.52** | **1,216** |
| **Bulk Upload** | **1.46** | 811 |
| Vendor Portal | 1.04 | 540 |
| Internal Setup | 1.04 | 509 |

The interesting part: the two bad channels fail *differently*. Legacy Migration drops titles, descriptions, and UPCs — content and identifiers. Bulk Upload drops images and shipping attributes. That means they need two different fixes, not one generic cleanup.

**Guest impact:** 335 items (23.4% of high-traffic items) are Critical. Those are the ones guests are most likely to hit, so they go to the top of the queue.

**What I ruled out:** defect rates are basically flat across all 8 categories (75.1–75.6%) and all 8 vendors (1.21–1.37 per item). Neither one is the driver. Ruling those out is what pointed me at intake channel.

## What I'd recommend

1. **Validate at the front door.** Legacy Migration and Bulk Upload cause most of the critical defects. Requiring key fields at entry stops the problem instead of paying to find and fix it later.
2. **Fix in priority order.** Start with the 335 high-traffic Critical items rather than working through the list however it comes.
3. **Two fixes, not one.** A title/description/UPC backfill for migrated items. An image and shipping-attribute requirement for bulk uploads.
4. **Retune DQ-008.** The "2+ images" rule fires on 17.9% of the catalog at Low severity. Either it matters — raise the severity — or it doesn't, and it should go. A rule that flags a fifth of the catalog without changing anyone's behavior is just noise.

## One thing worth mentioning

My first run flagged 94.7% of items, which I didn't believe. I dug in and found two rules were swamping everything: the staleness rule was firing on 59% because I'd spread update dates evenly across 900 days, and the brand rule on 49% because most of my sample brands weren't in standard format. Neither reflected a real catalog. I fixed the assumptions, re-ran, and landed at 74.7% with every rule firing somewhere between 1.8% and 17.9%.

That's the part I'd want someone to see. Catching a number that doesn't pass the smell test matters more than the query that produced it.

## What's in here

```
sql/1_build_catalog.sql              The simulated 12K-item catalog
sql/2_rule_catalog.sql               The 14 governed rules
sql/3_rule_engine.sql                Runs every rule against every item + priority scoring
sql/4_scorecards_and_root_cause.sql  Scorecards, root cause, remediation queue
dashboard/item_dq_dashboard.html     Dashboard — open it in any browser
HOW_TO_BUILD.md                      Step-by-step if you want to rebuild it
```

## Running it yourself

Run the four SQL files in order in BigQuery — the free Sandbox is enough. Everything lands in an `item_dq` dataset. The data generation is deterministic, so you'll get the same numbers I did.

## Being upfront

The catalog is **simulated**. Real retail item data isn't public, so I generated it in SQL using hashing (not random numbers) so it rebuilds identically every time. The rules, the scoring, the root cause method, and the prioritization are the actual work — and they'd run the same way against a real catalog.

## Skills

SQL (CTEs, `UNNEST` struct arrays, regex validation, conditional aggregation) · data quality dimensions · data governance · root cause analysis · scorecard and KPI design · prioritization modeling · turning analysis into recommendations
