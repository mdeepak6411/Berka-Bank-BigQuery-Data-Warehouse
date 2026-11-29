-- dummy monthly batch (jan 1999) to test the merge
CREATE OR REPLACE TABLE staging.loan_updates AS
-- 5 loans C -> A (finished, paid)
(SELECT loan_id, account_id, loan_date, loan_amount, duration_months, monthly_payment,
        'A' AS status_code, DATE '1999-01-31' AS batch_date
 FROM staging.loan WHERE status_code = 'C' ORDER BY loan_id LIMIT 5)
UNION ALL
-- 2 loans C -> D (went into debt)
(SELECT loan_id, account_id, loan_date, loan_amount, duration_months, monthly_payment,
        'D', DATE '1999-01-31'
 FROM staging.loan WHERE status_code = 'C' ORDER BY loan_id DESC LIMIT 2)
UNION ALL
-- 3 loans D -> B (closed without paying)
(SELECT loan_id, account_id, loan_date, loan_amount, duration_months, monthly_payment,
        'B', DATE '1999-01-31'
 FROM staging.loan WHERE status_code = 'D' ORDER BY loan_id LIMIT 3)
UNION ALL
-- 2 new loans on accounts that didnt have one
(SELECT 8000 + ROW_NUMBER() OVER (ORDER BY account_id) AS loan_id, account_id,
        DATE '1999-01-15', CAST(120000 AS NUMERIC), 24, CAST(5000 AS NUMERIC),
        'C', DATE '1999-01-31'
 FROM mart.dim_account WHERE has_loan = FALSE ORDER BY account_id LIMIT 2);

SELECT status_code, COUNT(*) AS rows_in_batch
FROM staging.loan_updates
GROUP BY 1
ORDER BY 1;
