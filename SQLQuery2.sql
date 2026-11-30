/* =====================================================================
   MARKETING CAMPAIGN PERFORMANCE & ROI ANALYSIS  (SQL Server / SSMS)  - v2
   Source table : stg_campaign_raw   (already imported, 204 rows)
   Clean table  : campaign_clean     (created in PART 2)

   CHANGES IN v2
   - 1.4 fixed (COLLATE must appear in both SELECT and GROUP BY)
   - ROAS_Exact column added; tiers and ROAS<1.5 use the UNROUNDED ratio
     (fixes 30 vs 31 Review campaigns: C059 has ROAS 1.498)
   - Monthly trend: data has 10 start months (Jan-Oct 2024), not 12
   - Part 11 added: export queries for Python / Power BI

   HOW TO RUN: the script can be re-run safely (it drops and rebuilds
   campaign_clean and the view). Press F5 for everything, or highlight
   one part at a time. Do NOT add CREATE DATABASE - it already exists.
   ===================================================================== */

USE MarketingDB;
GO

/* =====================================================================
   PART 1 - PROFILE THE RAW DATA (find the problems, change nothing)
   ===================================================================== */

-- 1.1 Row count                                   -> expect 204
SELECT COUNT(*) AS total_rows FROM stg_campaign_raw;

-- 1.2 Duplicate Campaign_IDs                      -> expect 4 rows
SELECT Campaign_ID, COUNT(*) AS cnt
FROM stg_campaign_raw
GROUP BY Campaign_ID
HAVING COUNT(*) > 1;

-- 1.3 Zero spend rows                             -> expect 3 rows
SELECT Campaign_ID, Platform, Clicks, CPC, Marketing_Spend, Revenue_Generated
FROM stg_campaign_raw
WHERE Marketing_Spend = 0;

-- 1.4 Platform spellings (case-sensitive so mixed case is visible)
--     -> lowercase rows: facebook 1, linkedin 5, youtube 2 (= 8)
SELECT Platform COLLATE Latin1_General_CS_AS AS Platform_CS,
       COUNT(*) AS cnt
FROM stg_campaign_raw
GROUP BY Platform COLLATE Latin1_General_CS_AS
ORDER BY Platform_CS;

-- 1.5 Missing values                              -> expect 10 / 10 / 10
SELECT
    SUM(CASE WHEN CTR_Pct         IS NULL THEN 1 ELSE 0 END) AS null_ctr,
    SUM(CASE WHEN CAC             IS NULL THEN 1 ELSE 0 END) AS null_cac,
    SUM(CASE WHEN Leads_Generated IS NULL THEN 1 ELSE 0 END) AS null_leads
FROM stg_campaign_raw;

-- 1.6 Logic checks                                -> all should be 0
SELECT
    SUM(CASE WHEN Clicks > Impressions                    THEN 1 ELSE 0 END) AS clicks_gt_impr,
    SUM(CASE WHEN Conversions > Clicks                    THEN 1 ELSE 0 END) AS conv_gt_clicks,
    SUM(CASE WHEN Campaign_End_Date < Campaign_Start_Date THEN 1 ELSE 0 END) AS bad_dates,
    SUM(CASE WHEN Impressions < 0 OR Clicks < 0 OR Conversions < 0
              OR Marketing_Spend < 0 OR Revenue_Generated < 0 THEN 1 ELSE 0 END) AS negatives
FROM stg_campaign_raw;
GO

/* =====================================================================
   PART 2 - BUILD THE CLEAN TABLE
   Fixes: remove duplicates, standardise Platform, recover zero spend,
          recalculate every KPI.
   ROAS       = rounded to 2 decimals (for display)
   ROAS_Exact = unrounded (for tiers and thresholds)
   ===================================================================== */

DROP VIEW  IF EXISTS vw_campaign_tier;   -- view depends on the table
GO
DROP TABLE IF EXISTS campaign_clean;
GO

WITH dedup AS (
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY Campaign_ID ORDER BY Campaign_ID) AS rn
    FROM stg_campaign_raw
),
fixed AS (
    SELECT
        Campaign_ID,
        Campaign_Name,
        Campaign_Type,
        CASE LOWER(LTRIM(RTRIM(Platform)))
            WHEN 'linkedin'   THEN 'LinkedIn'
            WHEN 'youtube'    THEN 'YouTube'
            WHEN 'facebook'   THEN 'Facebook'
            WHEN 'instagram'  THEN 'Instagram'
            WHEN 'google ads' THEN 'Google Ads'
            WHEN 'email'      THEN 'Email'
            ELSE LTRIM(RTRIM(Platform))
        END AS Platform,
        Campaign_Start_Date,
        Campaign_End_Date,
        Region,
        Audience_Segment,
        Impressions,
        Clicks,
        Leads_Generated,                       -- NULLs are kept (not guessed)
        Conversions,
        Revenue_Generated,
        CASE WHEN Marketing_Spend = 0
             THEN ROUND(CPC * Clicks, 2)       -- recover spend = CPC x Clicks
             ELSE Marketing_Spend
        END AS Marketing_Spend,
        CAST(CASE WHEN Marketing_Spend = 0 THEN 1 ELSE 0 END AS BIT) AS spend_recovered_flag
    FROM dedup
    WHERE rn = 1
)
SELECT
    *,
    ROUND(Clicks * 100.0 / NULLIF(Impressions, 0), 2)               AS CTR_Pct,
    ROUND(Conversions * 100.0 / NULLIF(Clicks, 0), 2)               AS Conversion_Rate_Pct,
    ROUND(Marketing_Spend * 1.0 / NULLIF(Clicks, 0), 2)             AS CPC,
    ROUND(Marketing_Spend * 1000.0 / NULLIF(Impressions, 0), 2)     AS CPM,
    ROUND(Marketing_Spend * 1.0 / NULLIF(Conversions, 0), 2)        AS CPA,
    ROUND(Revenue_Generated * 1.0 / NULLIF(Marketing_Spend, 0), 2)  AS ROAS,
    Revenue_Generated * 1.0 / NULLIF(Marketing_Spend, 0)            AS ROAS_Exact,
    ROUND((Revenue_Generated - Marketing_Spend) * 100.0
          / NULLIF(Marketing_Spend, 0), 2)                          AS ROI_Pct,
    ROUND(Revenue_Generated * 1.0 / NULLIF(Conversions, 0), 2)      AS Revenue_Per_Conversion,
    DATEFROMPARTS(YEAR(Campaign_Start_Date), MONTH(Campaign_Start_Date), 1) AS Start_Month
INTO campaign_clean
FROM fixed;
GO

/* =====================================================================
   PART 3 - VALIDATE AGAINST THE BRD BASELINE (STOP if these do not match)
   ===================================================================== */

SELECT
    COUNT(*)                                                AS campaigns,     -- 200
    ROUND(SUM(Marketing_Spend) / 1000000.0, 2)              AS spend_m,       -- 19.10
    ROUND(SUM(Revenue_Generated) / 1000000.0, 2)            AS revenue_m,     -- 41.38
    ROUND(SUM(Revenue_Generated) / SUM(Marketing_Spend), 2) AS overall_roas   -- 2.17
FROM campaign_clean;

-- 3.1 Cleaning proof
SELECT COUNT(*) AS recovered_rows     FROM campaign_clean WHERE spend_recovered_flag = 1;  -- 3
SELECT COUNT(*) AS zero_spend_left    FROM campaign_clean WHERE Marketing_Spend = 0;       -- 0
SELECT COUNT(*) AS duplicate_ids_left FROM (SELECT Campaign_ID FROM campaign_clean
                                            GROUP BY Campaign_ID
                                            HAVING COUNT(*) > 1) d;                        -- 0
SELECT Platform, COUNT(*) AS campaigns FROM campaign_clean GROUP BY Platform;              -- 6 rows
GO

/* =====================================================================
   PART 4 - OVERALL KPIs   (Business question: Overall)
   Always a RATIO OF SUMS, never an average of row-level ratios.
   ===================================================================== */

SELECT
    SUM(Impressions)                                                   AS impressions,
    SUM(Clicks)                                                        AS clicks,
    SUM(Conversions)                                                   AS conversions,
    SUM(Marketing_Spend)                                               AS total_spend,
    SUM(Revenue_Generated)                                             AS total_revenue,
    ROUND(SUM(Revenue_Generated) / SUM(Marketing_Spend), 2)            AS roas,
    ROUND((SUM(Revenue_Generated) - SUM(Marketing_Spend)) * 100.0
          / SUM(Marketing_Spend), 2)                                   AS roi_pct,
    ROUND(SUM(Clicks) * 100.0 / SUM(Impressions), 2)                   AS ctr_pct,
    ROUND(SUM(Conversions) * 100.0 / SUM(Clicks), 2)                   AS conv_rate_pct,
    ROUND(SUM(Marketing_Spend) / SUM(Clicks), 2)                       AS cpc,
    ROUND(SUM(Marketing_Spend) * 1000.0 / SUM(Impressions), 2)         AS cpm,
    ROUND(SUM(Marketing_Spend) / SUM(Conversions), 2)                  AS cpa,
    ROUND(SUM(Revenue_Generated) / SUM(Conversions), 2)                AS revenue_per_conversion
FROM campaign_clean;
GO

/* =====================================================================
   PART 5 - PLATFORM / CHANNEL ANALYSIS   (Business question: Channel)
   ===================================================================== */

SELECT
    Platform,
    COUNT(*)                                                           AS campaigns,
    SUM(Marketing_Spend)                                               AS spend,
    SUM(Revenue_Generated)                                             AS revenue,
    ROUND(SUM(Marketing_Spend)   * 100.0 / SUM(SUM(Marketing_Spend))   OVER (), 1) AS spend_share_pct,
    ROUND(SUM(Revenue_Generated) * 100.0 / SUM(SUM(Revenue_Generated)) OVER (), 1) AS revenue_share_pct,
    ROUND(SUM(Revenue_Generated) / SUM(Marketing_Spend), 2)            AS roas,
    ROUND(SUM(Marketing_Spend) / SUM(Conversions), 0)                  AS cpa,
    ROUND(SUM(Clicks) * 100.0 / SUM(Impressions), 2)                   AS ctr_pct,
    RANK() OVER (ORDER BY SUM(Revenue_Generated) / SUM(Marketing_Spend) DESC) AS roas_rank,
    RANK() OVER (ORDER BY SUM(Marketing_Spend)   / SUM(Conversions))          AS cpa_rank
FROM campaign_clean
GROUP BY Platform
ORDER BY roas_rank;
GO

/* =====================================================================
   PART 6 - CAMPAIGN RANKING & TIERS   (Business question: Campaign)
   Tiers use ROAS_Exact (unrounded). Cut-offs 3 / 2 / 1.5 are a
   suggestion - change them if you want, and write down why.
   ===================================================================== */

DROP VIEW IF EXISTS vw_campaign_tier;
GO

CREATE VIEW vw_campaign_tier AS
SELECT
    Campaign_ID, Campaign_Name, Campaign_Type, Platform, Region, Audience_Segment,
    Marketing_Spend, Revenue_Generated, Conversions, ROAS, CPA,
    RANK()   OVER (ORDER BY ROAS_Exact DESC) AS roas_rank,
    NTILE(4) OVER (ORDER BY ROAS_Exact DESC) AS roas_quartile,
    CASE
        WHEN ROAS_Exact >= 3   THEN 'Scale'
        WHEN ROAS_Exact >= 2   THEN 'Maintain'
        WHEN ROAS_Exact >= 1.5 THEN 'Optimise'
        ELSE 'Review'
    END AS tier
FROM campaign_clean;
GO

-- 6.1 Top 10 campaigns by ROAS
SELECT TOP 10 * FROM vw_campaign_tier ORDER BY roas_rank;

-- 6.2 Bottom 10 campaigns by ROAS
SELECT TOP 10 * FROM vw_campaign_tier ORDER BY roas_rank DESC;

-- 6.3 Tier summary                               -> Review should be 31
SELECT tier,
       COUNT(*)                                                AS campaigns,
       SUM(Marketing_Spend)                                    AS spend,
       ROUND(SUM(Revenue_Generated) / SUM(Marketing_Spend), 2) AS roas
FROM vw_campaign_tier
GROUP BY tier
ORDER BY roas DESC;

-- 6.4 High-spend, low-return campaigns (ROAS < 1.5)   -> expect 31 rows
SELECT Campaign_ID, Campaign_Name, Platform, Marketing_Spend, Revenue_Generated, ROAS
FROM campaign_clean
WHERE ROAS_Exact < 1.5
ORDER BY Marketing_Spend DESC;

-- 6.5 Campaign NAME level (20 names)
SELECT Campaign_Name,
       COUNT(*)                                                AS campaigns,
       SUM(Marketing_Spend)                                    AS spend,
       ROUND(SUM(Revenue_Generated) / SUM(Marketing_Spend), 2) AS roas,
       ROUND(SUM(Marketing_Spend) / SUM(Conversions), 0)       AS cpa
FROM campaign_clean
GROUP BY Campaign_Name
ORDER BY roas DESC;

-- 6.6 Campaign TYPE level (5 types)
SELECT Campaign_Type,
       COUNT(*)                                                AS campaigns,
       SUM(Marketing_Spend)                                    AS spend,
       ROUND(SUM(Revenue_Generated) / SUM(Marketing_Spend), 2) AS roas,
       ROUND(SUM(Marketing_Spend) / SUM(Conversions), 0)       AS cpa
FROM campaign_clean
GROUP BY Campaign_Type
ORDER BY roas DESC;

-- 6.7 Which platforms do the Review campaigns belong to?
SELECT Platform,
       COUNT(*)             AS review_campaigns,
       SUM(Marketing_Spend) AS review_spend
FROM vw_campaign_tier
WHERE tier = 'Review'
GROUP BY Platform
ORDER BY review_spend DESC;
GO

/* =====================================================================
   PART 7 - AUDIENCE & REGION   (Business question: Audience / Region)
   ===================================================================== */

-- 7.1 Region
SELECT Region,
       COUNT(*)                                                AS campaigns,
       SUM(Marketing_Spend)                                    AS spend,
       ROUND(SUM(Revenue_Generated) / SUM(Marketing_Spend), 2) AS roas,
       ROUND(SUM(Marketing_Spend) / SUM(Conversions), 0)       AS cpa
FROM campaign_clean
GROUP BY Region
ORDER BY roas DESC;

-- 7.2 Age segment
SELECT Audience_Segment,
       COUNT(*)                                                AS campaigns,
       SUM(Marketing_Spend)                                    AS spend,
       ROUND(SUM(Revenue_Generated) / SUM(Marketing_Spend), 2) AS roas,
       ROUND(SUM(Marketing_Spend) / SUM(Conversions), 0)       AS cpa
FROM campaign_clean
GROUP BY Audience_Segment
ORDER BY roas DESC;

-- 7.3 Region x Segment (heatmap data for Power BI)
SELECT Region, Audience_Segment,
       COUNT(*)                                                AS campaigns,
       ROUND(SUM(Revenue_Generated) / SUM(Marketing_Spend), 2) AS roas
FROM campaign_clean
GROUP BY Region, Audience_Segment
ORDER BY Region, Audience_Segment;

-- 7.4 Platform x Region
SELECT Platform, Region,
       ROUND(SUM(Revenue_Generated) / SUM(Marketing_Spend), 2) AS roas
FROM campaign_clean
GROUP BY Platform, Region
ORDER BY Platform, Region;
GO

/* =====================================================================
   PART 8 - MONTHLY TREND WITH LAG   (Business question: Trend)
   Month = START month of the campaign (as the BRD says).
   NOTE: campaigns start Jan-Oct 2024 only (10 months). Nov and Dec
   have no campaign starts - mention this in your limitations.
   ===================================================================== */

WITH monthly AS (
    SELECT Start_Month,
           SUM(Marketing_Spend)   AS spend,
           SUM(Revenue_Generated) AS revenue,
           SUM(Conversions)       AS conversions
    FROM campaign_clean
    GROUP BY Start_Month
)
SELECT
    Start_Month,
    spend,
    revenue,
    ROUND(revenue / spend, 2)          AS roas,
    ROUND(spend / conversions, 0)      AS cpa,
    ROUND((revenue - LAG(revenue) OVER (ORDER BY Start_Month)) * 100.0
          / LAG(revenue) OVER (ORDER BY Start_Month), 1) AS revenue_mom_pct,
    ROUND((spend - LAG(spend) OVER (ORDER BY Start_Month)) * 100.0
          / LAG(spend) OVER (ORDER BY Start_Month), 1)   AS spend_mom_pct
FROM monthly
ORDER BY Start_Month;
GO

/* =====================================================================
   PART 9 - FUNNEL   (Business question: Funnel)
   Rows with missing Leads are excluded, as the BRD says.
   ===================================================================== */

-- 9.1 Overall funnel
SELECT
    SUM(Impressions)     AS impressions,
    SUM(Clicks)          AS clicks,
    SUM(Leads_Generated) AS leads,
    SUM(Conversions)     AS conversions,
    ROUND(SUM(Clicks) * 100.0 / SUM(Impressions), 2)               AS impression_to_click_pct,
    ROUND(SUM(Leads_Generated) * 100.0 / SUM(Clicks), 2)           AS click_to_lead_pct,
    ROUND(SUM(Conversions) * 100.0 / SUM(Leads_Generated), 2)      AS lead_to_conversion_pct
FROM campaign_clean
WHERE Leads_Generated IS NOT NULL;

-- 9.2 Funnel by platform
SELECT
    Platform,
    SUM(Impressions)     AS impressions,
    SUM(Clicks)          AS clicks,
    SUM(Leads_Generated) AS leads,
    SUM(Conversions)     AS conversions,
    ROUND(SUM(Clicks) * 100.0 / SUM(Impressions), 2)               AS impression_to_click_pct,
    ROUND(SUM(Leads_Generated) * 100.0 / SUM(Clicks), 2)           AS click_to_lead_pct,
    ROUND(SUM(Conversions) * 100.0 / SUM(Leads_Generated), 2)      AS lead_to_conversion_pct
FROM campaign_clean
WHERE Leads_Generated IS NOT NULL
GROUP BY Platform
ORDER BY Platform;
GO

/* =====================================================================
   PART 10 - BUDGET RE-ALLOCATION EVIDENCE (Recommendation step)
   What if 10% of spend from Review campaigns moved to the best
   platform's ROAS? Simple what-if estimate, NOT a forecast.
   ===================================================================== */

WITH platform_roas AS (
    SELECT Platform,
           SUM(Revenue_Generated) / SUM(Marketing_Spend) AS roas
    FROM campaign_clean
    GROUP BY Platform
),
review_spend AS (
    SELECT SUM(Marketing_Spend)   AS review_spend,
           SUM(Revenue_Generated) AS review_revenue
    FROM vw_campaign_tier
    WHERE tier = 'Review'
)
SELECT
    r.review_spend,
    r.review_revenue,
    ROUND(r.review_revenue / r.review_spend, 2)                         AS review_roas,
    ROUND((SELECT MAX(roas) FROM platform_roas), 2)                     AS best_platform_roas,
    ROUND(r.review_spend * 0.10 *
          ((SELECT MAX(roas) FROM platform_roas)
           - r.review_revenue / r.review_spend), 0)                     AS extra_revenue_if_10pct_moved
FROM review_spend r;
GO

/* =====================================================================
   PART 11 - EXPORT FOR PYTHON / POWER BI
   Run the query, then in the Results grid: right-click ->
   "Save Results As..." -> CSV (name it campaign_clean.csv).
   ===================================================================== */

SELECT * FROM campaign_clean ORDER BY Campaign_ID;

-- Optional: tiers file for Power BI
SELECT * FROM vw_campaign_tier ORDER BY roas_rank;
GO