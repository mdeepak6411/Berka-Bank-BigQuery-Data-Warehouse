-- comparing bytes scanned with and without partition (turn off cached results first)

-- copy without partition / cluster
CREATE OR REPLACE TABLE mart.fact_transactions_flat AS
SELECT * FROM mart.fact_transactions;

-- dec 1998 on the flat copy
SELECT account_id, SUM(signed_amount) AS net_flow
FROM mart.fact_transactions_flat
WHERE trans_date BETWEEN '1998-12-01' AND '1998-12-31'
GROUP BY account_id;

-- same query on the partitioned table
SELECT account_id, SUM(signed_amount) AS net_flow
FROM mart.fact_transactions
WHERE trans_date BETWEEN '1998-12-01' AND '1998-12-31'
GROUP BY account_id;

-- check MB processed for both from job history
SELECT
  creation_time,
  REGEXP_EXTRACT(query, r'FROM\s+(mart\.\w+)') AS table_used,
  ROUND(total_bytes_processed / 1024 / 1024, 2) AS mb_processed
FROM `region-asia-south1`.INFORMATION_SCHEMA.JOBS_BY_USER
WHERE creation_time > TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 1 HOUR)
  AND statement_type = 'SELECT'
  AND query LIKE '%1998-12-01%'
  AND query NOT LIKE '%INFORMATION_SCHEMA%'
ORDER BY creation_time;
