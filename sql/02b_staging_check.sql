-- counts should be same in raw and staging
SELECT 'account' AS table_name, (SELECT COUNT(*) FROM raw.account) AS raw_rows, (SELECT COUNT(*) FROM staging.account) AS staging_rows
UNION ALL SELECT 'client', (SELECT COUNT(*) FROM raw.client), (SELECT COUNT(*) FROM staging.client)
UNION ALL SELECT 'disp', (SELECT COUNT(*) FROM raw.disp), (SELECT COUNT(*) FROM staging.disp)
UNION ALL SELECT 'card', (SELECT COUNT(*) FROM raw.card), (SELECT COUNT(*) FROM staging.card)
UNION ALL SELECT 'loan', (SELECT COUNT(*) FROM raw.loan), (SELECT COUNT(*) FROM staging.loan)
UNION ALL SELECT 'orders', (SELECT COUNT(*) FROM raw.orders), (SELECT COUNT(*) FROM staging.payment_order)
UNION ALL SELECT 'trans', (SELECT COUNT(*) FROM raw.trans), (SELECT COUNT(*) FROM staging.trans)
UNION ALL SELECT 'district', (SELECT COUNT(*) FROM raw.district), (SELECT COUNT(*) FROM staging.district);
