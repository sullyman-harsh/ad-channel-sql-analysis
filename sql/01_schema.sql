-- ============================================================
-- 项目二：广告渠道效果评估
-- 01 建库建表
-- 环境：MySQL 8.0（Navicat 里执行）
-- ============================================================

DROP DATABASE IF EXISTS ad_analysis;
CREATE DATABASE ad_analysis
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_general_ci;

USE ad_analysis;

DROP TABLE IF EXISTS raw_ad_daily;

CREATE TABLE raw_ad_daily (
  stat_date    DATE          NOT NULL COMMENT '投放日期',
  channel      VARCHAR(20)   NOT NULL COMMENT '渠道：search/feed/social/video/affiliate',
  placement    VARCHAR(30)   NOT NULL COMMENT '版位：搜索结果页/开屏/短视频流…',
  audience     VARCHAR(10)   NOT NULL COMMENT '人群：新客/老客',
  impressions  INT           NOT NULL COMMENT '曝光次数',
  clicks       INT           NOT NULL COMMENT '点击次数',
  spend        DECIMAL(12,2) NOT NULL COMMENT '花费（元）',
  conversions  INT           NOT NULL COMMENT '转化数（下单）',
  revenue      DECIMAL(12,2) NOT NULL COMMENT '转化带来的收入（元）',
  PRIMARY KEY (stat_date, channel, placement, audience),
  KEY idx_channel (channel),
  KEY idx_date (stat_date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='广告投放日粒度明细（2018 全年，5 渠道 × 版位 × 人群）';
