-- mart tables (star schema)

-- calendar table
CREATE OR REPLACE TABLE mart.dim_date AS
SELECT
  d AS date_key,
  EXTRACT(YEAR FROM d) AS year,
  EXTRACT(QUARTER FROM d) AS quarter,
  EXTRACT(MONTH FROM d) AS month,
  FORMAT_DATE('%b', d) AS month_name,
  DATE_TRUNC(d, MONTH) AS month_start,
  FORMAT_DATE('%A', d) AS day_name,
  EXTRACT(DAYOFWEEK FROM d) IN (1, 7) AS is_weekend
FROM UNNEST(GENERATE_DATE_ARRAY('1993-01-01', '1998-12-31')) AS d;

-- district
CREATE OR REPLACE TABLE mart.dim_district AS
SELECT * FROM staging.district;

-- client with region
CREATE OR REPLACE TABLE mart.dim_client AS
SELECT
  c.client_id,
  c.gender,
  c.birth_date,
  c.district_id,
  d.district_name,
  d.region
FROM staging.client c
LEFT JOIN staging.district d ON d.district_id = c.district_id;

-- account level details - owner, card type, no of users, has loan or not
CREATE OR REPLACE TABLE mart.dim_account AS
WITH owner AS (
  SELECT account_id, client_id
  FROM staging.disp
  WHERE disp_type = 'Owner'
  QUALIFY ROW_NUMBER() OVER (PARTITION BY account_id ORDER BY disp_id) = 1
),
users AS (
  SELECT account_id, COUNT(*) AS num_users
  FROM staging.disp
  GROUP BY account_id
),
card AS (
  SELECT d.account_id,
         ARRAY_AGG(c.card_type ORDER BY c.issued_date DESC LIMIT 1)[OFFSET(0)] AS card_type
  FROM staging.card c
  JOIN staging.disp d ON d.disp_id = c.disp_id
  GROUP BY d.account_id
),
loan_acc AS (
  SELECT DISTINCT account_id FROM staging.loan
)
SELECT
  a.account_id,
  a.open_date,
  a.statement_frequency,
  a.district_id,
  dd.district_name,
  dd.region,
  o.client_id AS owner_client_id,
  cl.gender AS owner_gender,
  cl.birth_date AS owner_birth_date,
  u.num_users,
  IFNULL(cd.card_type, 'No card') AS card_type,
  la.account_id IS NOT NULL AS has_loan
FROM staging.account a
LEFT JOIN staging.district dd ON dd.district_id = a.district_id
LEFT JOIN owner o ON o.account_id = a.account_id
LEFT JOIN staging.client cl ON cl.client_id = o.client_id
LEFT JOIN users u ON u.account_id = a.account_id
LEFT JOIN card cd ON cd.account_id = a.account_id
LEFT JOIN loan_acc la ON la.account_id = a.account_id;

-- trans fact. partition by month + cluster on account_id, most queries filter on these
CREATE OR REPLACE TABLE mart.fact_transactions
PARTITION BY DATE_TRUNC(trans_date, MONTH)
CLUSTER BY account_id, direction
AS
SELECT
  t.trans_id,
  t.account_id,
  a.district_id,
  t.trans_date,
  t.direction,
  t.operation,
  t.trans_purpose,
  t.amount,
  t.signed_amount,
  t.balance_after,
  t.partner_bank
FROM staging.trans t
LEFT JOIN staging.account a ON a.account_id = t.account_id;

-- loan fact, this one gets updated by the merge in 04b
CREATE OR REPLACE TABLE mart.fact_loans
CLUSTER BY status_code
AS
SELECT
  l.loan_id,
  l.account_id,
  a.district_id,
  a.owner_client_id,
  l.loan_date,
  l.loan_amount,
  l.duration_months,
  l.monthly_payment,
  l.status_code,
  l.loan_status,
  l.is_bad_loan,
  l.is_running,
  DATE_DIFF(l.loan_date, a.owner_birth_date, YEAR) AS owner_age_at_loan,
  CURRENT_TIMESTAMP() AS updated_at
FROM staging.loan l
LEFT JOIN mart.dim_account a ON a.account_id = l.account_id;
