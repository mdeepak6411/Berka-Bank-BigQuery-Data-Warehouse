-- basic checks after the load, everything should come PASS

SELECT 'trans_count_raw_vs_mart' AS check_name,
       IF((SELECT COUNT(*) FROM raw.trans) = (SELECT COUNT(*) FROM mart.fact_transactions), 'PASS', 'FAIL') AS result,
       CONCAT((SELECT COUNT(*) FROM raw.trans), ' vs ', (SELECT COUNT(*) FROM mart.fact_transactions)) AS detail

UNION ALL
SELECT 'dup_trans_id',
       IF(COUNT(*) = COUNT(DISTINCT trans_id), 'PASS', 'FAIL'),
       CONCAT(COUNT(*) - COUNT(DISTINCT trans_id), ' duplicates')
FROM mart.fact_transactions

UNION ALL
SELECT 'dup_loan_id',
       IF(COUNT(*) = COUNT(DISTINCT loan_id), 'PASS', 'FAIL'),
       CONCAT(COUNT(*), ' loans, ', COUNT(DISTINCT loan_id), ' distinct')
FROM mart.fact_loans

UNION ALL
SELECT 'null_keys_trans',
       IF(COUNTIF(account_id IS NULL OR district_id IS NULL OR trans_date IS NULL) = 0, 'PASS', 'FAIL'),
       CONCAT(COUNTIF(account_id IS NULL OR district_id IS NULL OR trans_date IS NULL), ' rows')
FROM mart.fact_transactions

UNION ALL
SELECT 'loan_without_account',
       IF(COUNTIF(a.account_id IS NULL) = 0, 'PASS', 'FAIL'),
       CONCAT(COUNTIF(a.account_id IS NULL), ' orphan loans')
FROM mart.fact_loans f
LEFT JOIN mart.dim_account a ON a.account_id = f.account_id

UNION ALL
SELECT 'account_without_owner',
       IF(COUNTIF(owner_client_id IS NULL) = 0, 'PASS', 'FAIL'),
       CONCAT(COUNTIF(owner_client_id IS NULL), ' accounts without owner')
FROM mart.dim_account

UNION ALL
SELECT 'trans_date_range',
       IF(MIN(trans_date) >= '1993-01-01' AND MAX(trans_date) <= '1998-12-31', 'PASS', 'FAIL'),
       CONCAT(CAST(MIN(trans_date) AS STRING), ' to ', CAST(MAX(trans_date) AS STRING))
FROM mart.fact_transactions

UNION ALL
SELECT 'invalid_loan_status',
       IF(COUNTIF(status_code NOT IN ('A', 'B', 'C', 'D')) = 0, 'PASS', 'FAIL'),
       CONCAT(COUNTIF(status_code NOT IN ('A', 'B', 'C', 'D')), ' invalid')
FROM mart.fact_loans

UNION ALL
SELECT 'negative_amount',
       IF(COUNTIF(amount < 0) = 0, 'PASS', 'FAIL'),
       CONCAT(COUNTIF(amount < 0), ' rows')
FROM mart.fact_transactions

UNION ALL
SELECT 'client_gender_missing',
       IF(COUNTIF(gender IS NULL OR birth_date IS NULL) = 0, 'PASS', 'FAIL'),
       CONCAT(COUNTIF(gender = 'Female'), ' female, ', COUNTIF(gender = 'Male'), ' male')
FROM mart.dim_client

ORDER BY check_name;
