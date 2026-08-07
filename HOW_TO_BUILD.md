# How to Build This Project — Step by Step

You'll build a **Retail Item Data Quality & Governance Framework** in your free BigQuery Sandbox. It simulates a 12,000-item product catalog (like a retailer's online item data), then measures, diagnoses, and prioritizes data-quality problems the way a governance team actually does.

**Time:** ~45–60 minutes · **Cost:** free · **Tools:** BigQuery + SQL

---

## Phase 0 — Open BigQuery (2 min)

1. Go to **console.cloud.google.com** → search **BigQuery** → open it.
2. Click **+ SQL query**.
3. Run one file at a time, in order. Paste, click **▶ Run**, read the result, then move on.

> Everything creates tables inside a dataset called `item_dq`.

---

## Phase 1 — Build the catalog (`sql/1_build_catalog.sql`)

Creates `raw_items`: 12,000 products across 8 categories, 8 vendors, and 4 setup sources, with realistic defects deliberately seeded in — missing images, malformed UPCs, inconsistent brand spellings, thin titles, missing shipping attributes, zero prices, and stale records.

✅ **Check:** the final query returns `total_items = 12000`, 8 vendors, 8 categories.

**Why it matters:** every item also carries a `guest_traffic_tier` (High/Medium/Low). That's what lets you prioritize by *guest impact* later — not just count errors.

---

## Phase 2 — Register the rule catalog (`sql/2_rule_catalog.sql`)

Creates `dq_rules`: 14 governed rules, each with an ID, dimension, severity, and a guest-facing flag.

✅ **Check:** you get a summary showing rules grouped across four dimensions — **Completeness, Accuracy, Timeliness, Relevancy**.

**Why it matters:** this *is* the governance layer. Rules live in one central, versioned place instead of being scattered across ad-hoc queries — so they're consistent, reviewable, and sustainable.

---

## Phase 3 — Run the rule engine (`sql/3_rule_engine.sql`)

Creates `dq_violations`: one row per (item, failed rule), joined to the rule catalog for severity and dimension, plus a **priority score**.

The priority formula:
```
priority = severity weight (1–4) × guest traffic weight (1–3) × guest-facing multiplier (1 or 2)
```

✅ **Check:** returns total violations and how many distinct items have at least one issue.

**Why it matters:** counting defects is easy; *ranking* them by business and guest impact is what makes the analysis actionable.

---

## Phase 4 — Scorecards & root cause (`sql/4_scorecards_and_root_cause.sql`)

Run each section and note the results — these are your project's findings:

- **4.1 Dimension scorecard** — a 0–100 DQ score for Completeness, Accuracy, Timeliness, Relevancy.
- **4.2 Item health** — every item labeled Clean / Minor Issues / At Risk / Critical.
- **4.3 Root cause by setup source** — which intake channel (Vendor Portal, Bulk Upload, Legacy Migration, Internal Setup) produces the most defects per item.
- **4.4 Vendor scorecard** — which vendors need partnership/coaching.
- **4.5 Rule performance** — which rules fire most (and whether any rule is too noisy to be useful).
- **4.6 Remediation work queue** — the top 100 items to fix first, ranked by priority score.
- **4.7 Category view** — where guests feel the problems most.

✅ **Check:** each query returns rows. **Write down the numbers** — you'll put the headline ones in your README and resume.

---

## Phase 5 — Write up your findings (20 min)

Open the `README.md` in this folder and fill in the bracketed `[ ]` placeholders with the real numbers you got. Then answer these three questions in the Recommendations section:

1. Which **setup source** has the highest violations-per-item? → that's your prevention target.
2. Which **rule** fires most often on guest-facing data? → that's your remediation target.
3. Which **vendor** is the worst offender? → that's your partnership target.

**This is the most important step.** Anyone can run SQL; the value is naming the root cause and recommending what to do about it.

---

## Phase 6 — Push to GitHub (15 min)

1. In VS Code, open this `item-data-quality-governance` folder.
2. Confirm it has your `sql/` files and the completed `README.md`.
3. In GitHub Desktop: **Add existing repository** → select this folder → **Publish repository** (public).

✅ It's now live at `github.com/SalehAlmosa/item-data-quality-governance`.

---

## What to say about it in an interview

- **Problem:** bad item data (missing images, wrong UPCs, inconsistent brands) creates friction for guests and breaks downstream systems.
- **What I built:** a governed rule catalog (14 rules across completeness, accuracy, timeliness, relevancy), a SQL rule engine that scores 12K items, and a prioritization model weighting severity × guest traffic.
- **What I found:** [your top root-cause finding] — e.g., one intake channel produced ~X× more defects per item than the others.
- **What I recommended:** fix the intake source to *prevent* defects, not just remediate them — plus a ranked work queue so the team fixes the highest-guest-impact items first.
- **Honest caveat:** the catalog is simulated data I generated; the framework and SQL run the same on real data.

---

*If a query errors, copy the exact red message and ask — SQL errors are usually a one-line fix.*
