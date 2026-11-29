-- row counts in mart + loan status split
SELECT 'dim_date' AS table_name, COUNT(*) AS row_count FROM mart.dim_date
UNION ALL SELECT 'dim_district', COUNT(*) FROM mart.dim_district
UNION ALL SELECT 'dim_client', COUNT(*) FROM mart.dim_client
UNION ALL SELECT 'dim_account', COUNT(*) FROM mart.dim_account
UNION ALL SELECT 'fact_transactions', COUNT(*) FROM mart.fact_transactions
UNION ALL SELECT 'fact_loans', COUNT(*) FROM mart.fact_loans;

SELECT status_code, loan_status, COUNT(*) AS loans
FROM mart.fact_loans
GROUP BY 1, 2
ORDER BY 1;
