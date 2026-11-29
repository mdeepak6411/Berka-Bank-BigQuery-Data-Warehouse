-- staging: fix types, dates, czech codes etc. one row per id

-- dates are stored like 930705 (yymmdd), small helper to convert them
CREATE TEMP FUNCTION to_date6(x STRING) AS (
  DATE(1900 + CAST(SUBSTR(x, 1, 2) AS INT64),
       CAST(SUBSTR(x, 3, 2) AS INT64),
       CAST(SUBSTR(x, 5, 2) AS INT64))
);

-- account
CREATE OR REPLACE TABLE staging.account AS
SELECT
  CAST(account_id AS INT64) AS account_id,
  CAST(district_id AS INT64) AS district_id,
  CASE frequency
    WHEN 'POPLATEK MESICNE'   THEN 'Monthly'
    WHEN 'POPLATEK TYDNE'     THEN 'Weekly'
    WHEN 'POPLATEK PO OBRATU' THEN 'After transaction'
    ELSE frequency END AS statement_frequency,
  to_date6(CAST(`date` AS STRING)) AS open_date
FROM raw.account
WHERE TRUE
QUALIFY ROW_NUMBER() OVER (PARTITION BY account_id ORDER BY `date`) = 1;

-- client. gender is inside birth_number, for women the month has +50 added
CREATE OR REPLACE TABLE staging.client AS
WITH c AS (
  SELECT CAST(client_id AS INT64) AS client_id,
         CAST(district_id AS INT64) AS district_id,
         LPAD(CAST(birth_number AS STRING), 6, '0') AS bn
  FROM raw.client
)
SELECT
  client_id,
  district_id,
  IF(CAST(SUBSTR(bn, 3, 2) AS INT64) > 50, 'Female', 'Male') AS gender,
  DATE(1900 + CAST(SUBSTR(bn, 1, 2) AS INT64),
       MOD(CAST(SUBSTR(bn, 3, 2) AS INT64), 50),
       CAST(SUBSTR(bn, 5, 2) AS INT64)) AS birth_date
FROM c
WHERE TRUE
QUALIFY ROW_NUMBER() OVER (PARTITION BY client_id ORDER BY bn) = 1;

-- disp = link between client and account (owner / disponent)
CREATE OR REPLACE TABLE staging.disp AS
SELECT
  CAST(disp_id AS INT64) AS disp_id,
  CAST(client_id AS INT64) AS client_id,
  CAST(account_id AS INT64) AS account_id,
  IF(type = 'OWNER', 'Owner', 'Disponent') AS disp_type
FROM raw.disp
WHERE TRUE
QUALIFY ROW_NUMBER() OVER (PARTITION BY disp_id ORDER BY client_id) = 1;

-- card, issued comes as '931107 00:00:00' so taking first 6 chars
CREATE OR REPLACE TABLE staging.card AS
SELECT
  CAST(card_id AS INT64) AS card_id,
  CAST(disp_id AS INT64) AS disp_id,
  INITCAP(type) AS card_type,
  to_date6(SUBSTR(CAST(issued AS STRING), 1, 6)) AS issued_date
FROM raw.card
WHERE TRUE
QUALIFY ROW_NUMBER() OVER (PARTITION BY card_id ORDER BY issued) = 1;

-- loan status: A,B finished / C,D running. B and D are the bad ones
CREATE OR REPLACE TABLE staging.loan AS
SELECT
  CAST(loan_id AS INT64) AS loan_id,
  CAST(account_id AS INT64) AS account_id,
  to_date6(CAST(`date` AS STRING)) AS loan_date,
  CAST(amount AS NUMERIC) AS loan_amount,
  CAST(duration AS INT64) AS duration_months,
  CAST(payments AS NUMERIC) AS monthly_payment,
  status AS status_code,
  CASE status
    WHEN 'A' THEN 'Finished - paid'
    WHEN 'B' THEN 'Finished - not paid'
    WHEN 'C' THEN 'Running - OK'
    WHEN 'D' THEN 'Running - in debt' END AS loan_status,
  IF(status IN ('B', 'D'), 1, 0) AS is_bad_loan,
  IF(status IN ('C', 'D'), 1, 0) AS is_running
FROM raw.loan
WHERE TRUE
QUALIFY ROW_NUMBER() OVER (PARTITION BY loan_id ORDER BY `date`) = 1;

-- standing orders (table name order is reserved so loaded as orders)
CREATE OR REPLACE TABLE staging.payment_order AS
SELECT
  CAST(order_id AS INT64) AS order_id,
  CAST(account_id AS INT64) AS account_id,
  bank_to,
  CAST(account_to AS STRING) AS account_to,
  CAST(amount AS NUMERIC) AS order_amount,
  CASE TRIM(k_symbol)
    WHEN 'POJISTNE' THEN 'Insurance'
    WHEN 'SIPO'     THEN 'Household'
    WHEN 'LEASING'  THEN 'Leasing'
    WHEN 'UVER'     THEN 'Loan payment'
    ELSE 'Other' END AS order_purpose
FROM raw.orders
WHERE TRUE
QUALIFY ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY account_id) = 1;

-- trans, ~1M rows. PRIJEM = credit, VYDAJ/VYBER = debit
CREATE OR REPLACE TABLE staging.trans AS
SELECT
  CAST(trans_id AS INT64) AS trans_id,
  CAST(account_id AS INT64) AS account_id,
  to_date6(CAST(`date` AS STRING)) AS trans_date,
  IF(type = 'PRIJEM', 'Credit', 'Debit') AS direction,
  CASE operation
    WHEN 'VYBER KARTOU'   THEN 'Card withdrawal'
    WHEN 'VKLAD'          THEN 'Cash deposit'
    WHEN 'PREVOD Z UCTU'  THEN 'Transfer in'
    WHEN 'VYBER'          THEN 'Cash withdrawal'
    WHEN 'PREVOD NA UCET' THEN 'Transfer out'
    ELSE 'Other' END AS operation,
  CAST(amount AS NUMERIC) AS amount,
  IF(type = 'PRIJEM', 1, -1) * CAST(amount AS NUMERIC) AS signed_amount,
  CAST(balance AS NUMERIC) AS balance_after,
  CASE TRIM(k_symbol)
    WHEN 'POJISTNE'    THEN 'Insurance'
    WHEN 'SLUZBY'      THEN 'Statement fee'
    WHEN 'UROK'        THEN 'Interest credited'
    WHEN 'SANKC. UROK' THEN 'Penalty interest'
    WHEN 'SIPO'        THEN 'Household'
    WHEN 'DUCHOD'      THEN 'Pension'
    WHEN 'UVER'        THEN 'Loan payment'
    ELSE NULL END AS trans_purpose,
  NULLIF(TRIM(CAST(bank AS STRING)), '') AS partner_bank,
  NULLIF(TRIM(CAST(account AS STRING)), '') AS partner_account
FROM raw.trans
WHERE TRUE
QUALIFY ROW_NUMBER() OVER (PARTITION BY trans_id ORDER BY `date`) = 1;

-- district columns come as A1..A16, renaming the ones I need
CREATE OR REPLACE TABLE staging.district AS
SELECT
  CAST(A1 AS INT64) AS district_id,
  A2 AS district_name,
  A3 AS region,
  CAST(A4 AS INT64) AS inhabitants,
  CAST(A9 AS INT64) AS num_cities,
  SAFE_CAST(CAST(A10 AS STRING) AS FLOAT64) AS urban_ratio_pct,
  CAST(A11 AS INT64) AS avg_salary,
  SAFE_CAST(CAST(A12 AS STRING) AS FLOAT64) AS unemployment_rate_95,
  SAFE_CAST(CAST(A13 AS STRING) AS FLOAT64) AS unemployment_rate_96,
  CAST(A14 AS INT64) AS entrepreneurs_per_1000,
  SAFE_CAST(CAST(A15 AS STRING) AS INT64) AS crimes_95,
  SAFE_CAST(CAST(A16 AS STRING) AS INT64) AS crimes_96
FROM raw.district;
