-- apply the batch to fact_loans. update if status changed, insert if new loan

CREATE TABLE IF NOT EXISTS mart.loan_status_history (
  loan_id INT64,
  old_status STRING,
  new_status STRING,
  batch_date DATE,
  changed_at TIMESTAMP
);

-- keep old vs new status before updating
INSERT INTO mart.loan_status_history (loan_id, old_status, new_status, batch_date, changed_at)
SELECT t.loan_id, t.status_code, s.status_code, s.batch_date, CURRENT_TIMESTAMP()
FROM mart.fact_loans t
JOIN staging.loan_updates s ON s.loan_id = t.loan_id
WHERE t.status_code <> s.status_code;

MERGE mart.fact_loans AS t
USING (
  SELECT u.*, a.district_id, a.owner_client_id, a.owner_birth_date
  FROM staging.loan_updates u
  LEFT JOIN mart.dim_account a ON a.account_id = u.account_id
) AS s
ON t.loan_id = s.loan_id

WHEN MATCHED AND t.status_code <> s.status_code THEN UPDATE SET
  status_code = s.status_code,
  loan_status = CASE s.status_code
                  WHEN 'A' THEN 'Finished - paid'
                  WHEN 'B' THEN 'Finished - not paid'
                  WHEN 'C' THEN 'Running - OK'
                  WHEN 'D' THEN 'Running - in debt' END,
  is_bad_loan = IF(s.status_code IN ('B', 'D'), 1, 0),
  is_running = IF(s.status_code IN ('C', 'D'), 1, 0),
  updated_at = CURRENT_TIMESTAMP()

WHEN NOT MATCHED THEN INSERT (
  loan_id, account_id, district_id, owner_client_id, loan_date, loan_amount,
  duration_months, monthly_payment, status_code, loan_status, is_bad_loan,
  is_running, owner_age_at_loan, updated_at)
VALUES (
  s.loan_id, s.account_id, s.district_id, s.owner_client_id, s.loan_date, s.loan_amount,
  s.duration_months, s.monthly_payment, s.status_code,
  CASE s.status_code
    WHEN 'A' THEN 'Finished - paid'
    WHEN 'B' THEN 'Finished - not paid'
    WHEN 'C' THEN 'Running - OK'
    WHEN 'D' THEN 'Running - in debt' END,
  IF(s.status_code IN ('B', 'D'), 1, 0),
  IF(s.status_code IN ('C', 'D'), 1, 0),
  DATE_DIFF(s.loan_date, s.owner_birth_date, YEAR),
  CURRENT_TIMESTAMP());
