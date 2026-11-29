-- views for reporting, dashboard can connect directly to these

CREATE SCHEMA IF NOT EXISTS reporting OPTIONS (location = 'asia-south1');

-- monthly numbers + mom %, ytd and 3 month avg
CREATE OR REPLACE VIEW reporting.v_monthly_kpis AS
WITH m AS (
  SELECT
    DATE_TRUNC(trans_date, MONTH) AS month_start,
    COUNT(*) AS transactions,
    COUNT(DISTINCT account_id) AS active_accounts,
    SUM(IF(direction = 'Credit', amount, 0)) AS credits,
    SUM(IF(direction = 'Debit', amount, 0)) AS debits,
    SUM(signed_amount) AS net_flow
  FROM mart.fact_transactions
  GROUP BY 1
)
SELECT
  month_start,
  transactions,
  active_accounts,
  credits,
  debits,
  net_flow,
  ROUND(SAFE_DIVIDE(transactions - LAG(transactions) OVER w, LAG(transactions) OVER w) * 100, 1) AS transactions_mom_pct,
  ROUND(SAFE_DIVIDE(credits - LAG(credits) OVER w, LAG(credits) OVER w) * 100, 1) AS credits_mom_pct,
  SUM(credits) OVER (PARTITION BY EXTRACT(YEAR FROM month_start) ORDER BY month_start) AS credits_ytd,
  ROUND(AVG(credits) OVER (ORDER BY month_start ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 2) AS credits_3m_avg
FROM m
WINDOW w AS (ORDER BY month_start);

-- bad loan % by region
CREATE OR REPLACE VIEW reporting.v_loan_risk_by_region AS
SELECT
  d.region,
  COUNT(*) AS loans,
  SUM(f.loan_amount) AS loan_amount,
  SUM(f.is_bad_loan) AS bad_loans,
  ROUND(SAFE_DIVIDE(SUM(f.is_bad_loan), COUNT(*)) * 100, 1) AS bad_loan_rate_pct,
  ROUND(SAFE_DIVIDE(SUM(f.loan_amount), SUM(SUM(f.loan_amount)) OVER ()) * 100, 1) AS share_of_portfolio_pct,
  RANK() OVER (ORDER BY SAFE_DIVIDE(SUM(f.is_bad_loan), COUNT(*)) DESC) AS risk_rank
FROM mart.fact_loans f
JOIN mart.dim_district d ON d.district_id = f.district_id
GROUP BY d.region;

-- bad loan % by customer segment
CREATE OR REPLACE VIEW reporting.v_loan_risk_by_segment AS
SELECT
  a.owner_gender,
  CASE
    WHEN f.owner_age_at_loan < 30 THEN '1. Under 30'
    WHEN f.owner_age_at_loan < 45 THEN '2. 30 to 44'
    WHEN f.owner_age_at_loan < 60 THEN '3. 45 to 59'
    ELSE '4. 60 and over' END AS age_band,
  a.card_type,
  a.statement_frequency,
  COUNT(*) AS loans,
  SUM(f.is_bad_loan) AS bad_loans,
  ROUND(SAFE_DIVIDE(SUM(f.is_bad_loan), COUNT(*)) * 100, 1) AS bad_loan_rate_pct
FROM mart.fact_loans f
JOIN mart.dim_account a ON a.account_id = f.account_id
GROUP BY 1, 2, 3, 4;

-- last balance for each account
CREATE OR REPLACE VIEW reporting.v_account_latest_balance AS
SELECT
  t.account_id,
  a.region,
  a.card_type,
  a.has_loan,
  t.trans_date AS last_trans_date,
  t.balance_after AS latest_balance,
  CASE
    WHEN t.balance_after < 0 THEN '1. Negative'
    WHEN t.balance_after < 20000 THEN '2. Under 20K'
    WHEN t.balance_after < 50000 THEN '3. 20K to 50K'
    WHEN t.balance_after < 100000 THEN '4. 50K to 100K'
    ELSE '5. 100K and over' END AS balance_band
FROM mart.fact_transactions t
JOIN mart.dim_account a ON a.account_id = t.account_id
WHERE TRUE
QUALIFY ROW_NUMBER() OVER (PARTITION BY t.account_id ORDER BY t.trans_date DESC, t.trans_id DESC) = 1;
