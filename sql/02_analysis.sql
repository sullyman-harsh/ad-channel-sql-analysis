-- ============================================================
-- 02 五条核心查询（MySQL 8.0）
-- 每条查询后面都标了「回答什么问题」，写报告时直接抄
-- ============================================================
USE ad_analysis;

-- ------------------------------------------------------------
-- Q1 渠道效率总表：花费、转化、CPA、ROAS、CTR、CVR、花费占比
-- 回答：钱花在哪、每个渠道换回来多少
-- ------------------------------------------------------------
SELECT
    channel                                        AS 渠道,
    ROUND(SUM(spend), 2)                           AS 花费,
    SUM(conversions)                               AS 转化数,
    ROUND(SUM(spend) / SUM(conversions), 2)        AS CPA,
    ROUND(SUM(revenue) / SUM(spend), 2)            AS ROAS,
    ROUND(100 * SUM(clicks) / SUM(impressions), 2) AS CTR百分比,
    ROUND(100 * SUM(conversions) / SUM(clicks), 2) AS CVR百分比,
    ROUND(100 * SUM(spend) / (SELECT SUM(spend) FROM raw_ad_daily), 1) AS 花费占比
FROM raw_ad_daily
GROUP BY channel
ORDER BY 花费 DESC;

-- ------------------------------------------------------------
-- Q2 月度趋势：花费与转化的走势，看边际是否递减
-- 回答：加钱还能不能换来同比例的转化
-- ------------------------------------------------------------
SELECT
    DATE_FORMAT(stat_date, '%Y-%m')                AS 月份,
    ROUND(SUM(spend), 2)                           AS 花费,
    SUM(conversions)                               AS 转化数,
    ROUND(SUM(spend) / SUM(conversions), 2)        AS CPA,
    ROUND(SUM(revenue) / SUM(spend), 2)            AS ROAS
FROM raw_ad_daily
GROUP BY 月份
ORDER BY 月份;

-- 月度趋势（分渠道版，看谁在下滑）
SELECT
    DATE_FORMAT(stat_date, '%Y-%m')                AS 月份,
    channel                                        AS 渠道,
    ROUND(SUM(spend), 2)                           AS 花费,
    SUM(conversions)                               AS 转化数,
    ROUND(SUM(spend) / SUM(conversions), 2)        AS CPA
FROM raw_ad_daily
GROUP BY 月份, channel
ORDER BY 月份, 花费 DESC;

-- ------------------------------------------------------------
-- Q3 边际效率：把每个渠道的月度花费分成高/中/低三档，
--    看每多花 1 元钱能多买多少转化（边际 CPA 越大，越接近天花板）
-- 回答：继续加预算，效率会不会掉
-- ------------------------------------------------------------
WITH m AS (
    SELECT channel,
           DATE_FORMAT(stat_date, '%Y-%m') AS ym,
           SUM(spend) AS sp, SUM(conversions) AS cv
    FROM raw_ad_daily
    GROUP BY channel, ym
),
b AS (
    SELECT channel, ym, sp, cv,
           NTILE(3) OVER (PARTITION BY channel ORDER BY sp) AS 档位
    FROM m
),
g AS (
    SELECT channel, 档位, SUM(sp) AS 花费, SUM(cv) AS 转化
    FROM b
    GROUP BY channel, 档位
)
SELECT
    channel                                        AS 渠道,
    档位,
    ROUND(花费, 0)                                 AS 档内花费,
    转化                                           AS 档内转化,
    ROUND(花费 / 转化, 2)                          AS 档内CPA,
    ROUND((花费 - LAG(花费) OVER (PARTITION BY channel ORDER BY 档位))
        / NULLIF(转化 - LAG(转化) OVER (PARTITION BY channel ORDER BY 档位), 0), 2)
                                                   AS 边际CPA
FROM g
ORDER BY 渠道, 档位;

-- ------------------------------------------------------------
-- Q4 低效渠道识别
-- 口径说明：只有 5 个渠道时，"花费排名前 20%" 只能覆盖 0~1 个渠道
--  （PERCENT_RANK 第 2 名已经是 0.25），会漏掉真正该抓的目标。
--  所以改用业务上等价、结果更稳的口径：花费占比 ≥ 20% 且 ROAS 低于均值
-- ------------------------------------------------------------
WITH ch AS (
    SELECT channel,
           SUM(spend) AS sp,
           SUM(revenue) AS rev,
           SUM(revenue) / SUM(spend) AS roas
    FROM raw_ad_daily
    GROUP BY channel
),
calc AS (
    SELECT
        channel,
        sp,
        roas,
        100 * sp / (SELECT SUM(sp) FROM ch) AS share_pct,
        (SELECT AVG(roas) FROM ch)          AS avg_roas
    FROM ch
)
SELECT
    channel                                 AS 渠道,
    ROUND(sp, 0)                            AS 花费,
    ROUND(share_pct, 1)                     AS 花费占比,
    ROUND(roas, 2)                          AS ROAS,
    ROUND(avg_roas, 2)                      AS 均值ROAS,
    ROUND(100 * (roas / avg_roas - 1), 1)   AS 相对均值偏离,
    CASE WHEN share_pct >= 20 AND roas < avg_roas
         THEN '低效' ELSE '' END             AS 判定
FROM calc
ORDER BY sp DESC;

-- ------------------------------------------------------------
-- Q5 拆分：版位 / 人群的转化差异
-- 回答：同一个渠道里，钱该投给哪个版位、哪类人
-- ------------------------------------------------------------
SELECT
    placement                                      AS 版位,
    ROUND(100 * SUM(spend) / (SELECT SUM(spend) FROM raw_ad_daily), 1) AS 花费占比,
    ROUND(SUM(spend) / SUM(conversions), 2)        AS CPA,
    ROUND(SUM(revenue) / SUM(spend), 2)            AS ROAS
FROM raw_ad_daily
GROUP BY placement
ORDER BY ROAS DESC;

SELECT
    audience                                       AS 人群,
    ROUND(100 * SUM(spend) / (SELECT SUM(spend) FROM raw_ad_daily), 1) AS 花费占比,
    ROUND(100 * SUM(conversions) / SUM(clicks), 2) AS CVR百分比,
    ROUND(SUM(spend) / SUM(conversions), 2)        AS CPA,
    ROUND(SUM(revenue) / SUM(spend), 2)            AS ROAS
FROM raw_ad_daily
GROUP BY audience;
