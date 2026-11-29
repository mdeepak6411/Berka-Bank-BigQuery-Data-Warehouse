-- should be 684 now (682 + 2 new) and no duplicates
SELECT COUNT(*) AS total_loans, COUNT(DISTINCT loan_id) AS distinct_loans
FROM mart.fact_loans;

-- status counts after merge
SELECT status_code, loan_status, COUNT(*) AS loans
FROM mart.fact_loans
GROUP BY 1, 2
ORDER BY 1;

-- what changed
SELECT old_status, new_status, COUNT(*) AS loans
FROM mart.loan_status_history
GROUP BY 1, 2
ORDER BY 1, 2;
