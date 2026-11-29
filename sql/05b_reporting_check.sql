SELECT * FROM reporting.v_monthly_kpis
WHERE month_start >= '1998-11-01'
ORDER BY month_start;

SELECT * FROM reporting.v_loan_risk_by_region ORDER BY risk_rank;

SELECT COUNT(*) AS loans, SUM(is_bad_loan) AS bad_loans,
       ROUND(SUM(is_bad_loan) / COUNT(*) * 100, 1) AS bad_rate_pct
FROM mart.fact_loans;

SELECT balance_band, COUNT(*) AS accounts
FROM reporting.v_account_latest_balance
GROUP BY 1 ORDER BY 1;
