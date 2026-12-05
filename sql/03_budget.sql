-- ============================================================
-- 03 预算重新分配测算
-- 逻辑：从低效渠道 video 挪走 20% 预算，按 6:4 分给 search 和 feed，
--       用各自「最高档的边际 CPA」估算能多买多少转化，再折算收入
-- 这是静态测算，假设加预算后边际效率不进一步恶化
-- ============================================================
USE ad_analysis;

SET @cut_ratio    = 0.20;
SET @share_search = 0.60;
SET @share_feed   = 0.40;

WITH ch AS (
    SELECT channel,
           SUM(spend) AS sp, SUM(conversions) AS cv, SUM(revenue) AS rev
    FROM raw_ad_daily
    GROUP BY channel
),
mon AS (
    SELECT channel, DATE_FORMAT(stat_date, '%Y-%m') AS ym,
           SUM(spend) AS dsp, SUM(conversions) AS dcv
    FROM raw_ad_daily
    GROUP BY channel, ym
),
bk AS (
    SELECT channel, dsp, dcv,
           NTILE(3) OVER (PARTITION BY channel ORDER BY dsp) AS b
    FROM mon
),
agg AS (
    SELECT channel, b, SUM(dsp) AS sp, SUM(dcv) AS cv
    FROM bk
    GROUP BY channel, b
),
marg AS (
    SELECT channel,
           (sp - LAG(sp) OVER (PARTITION BY channel ORDER BY b))
         / NULLIF(cv - LAG(cv) OVER (PARTITION BY channel ORDER BY b), 0) AS marginal_cpa
    FROM agg
),
-- 每个渠道：客单价 + 最高档边际 CPA
eff AS (
    SELECT c.channel,
           c.rev / c.cv AS aov,
           c.sp         AS sp,
           c.cv         AS cv,
           c.rev        AS rev,
           (SELECT m.marginal_cpa
              FROM marg m
             WHERE m.channel = c.channel
               AND m.marginal_cpa IS NOT NULL
             ORDER BY m.marginal_cpa DESC
             LIMIT 1)   AS mcpa
    FROM ch c
)
SELECT
    ROUND(v.sp, 0)                                        AS 视频原花费,
    ROUND(v.sp * @cut_ratio, 0)                           AS 挪出预算,
    ROUND(v.sp * @cut_ratio * @share_search, 0)           AS 转给search,
    ROUND(v.sp * @cut_ratio * @share_feed, 0)             AS 转给feed,
    ROUND(s.mcpa, 2)                                      AS search边际CPA,
    ROUND(f.mcpa, 2)                                      AS feed边际CPA,
    ROUND(v.sp * @cut_ratio * @share_search / s.mcpa
        + v.sp * @cut_ratio * @share_feed   / f.mcpa, 0)  AS 预计新增转化,
    ROUND(v.sp * @cut_ratio / v.mcpa, 0)                  AS 视频同预算可买转化,
    ROUND((v.sp * @cut_ratio * @share_search / s.mcpa) * s.aov
        + (v.sp * @cut_ratio * @share_feed   / f.mcpa) * f.aov, 0)
                                                          AS 预计新增收入,
    ROUND(v.sp * @cut_ratio * (v.rev / v.sp), 0)          AS 挪走后少收入,
    ROUND((v.sp * @cut_ratio * @share_search / s.mcpa) * s.aov
        + (v.sp * @cut_ratio * @share_feed   / f.mcpa) * f.aov
        - v.sp * @cut_ratio * (v.rev / v.sp), 0)          AS 净增收
FROM eff v
JOIN eff s ON s.channel = 'search'
JOIN eff f ON f.channel = 'feed'
WHERE v.channel = 'video';

-- 调整前后整体 ROAS（总预算不变）
-- 把上一条查询里的「净增收」数字填到下面 133670 的位置再运行
SELECT
    ROUND(SUM(revenue) / SUM(spend), 2)                    AS 调整前整体ROAS,
    ROUND((SUM(revenue) + 133670) / SUM(spend), 2)         AS 调整后整体ROAS
FROM raw_ad_daily;
