-- files were uploaded through Create table > Upload (delimiter ;, skip 1 header row, auto detect)
-- district has a few ? values, added ? as null marker while loading
-- quick count to make sure nothing got dropped
SELECT 'account' AS table_name, COUNT(*) AS row_count FROM raw.account
UNION ALL SELECT 'client', COUNT(*) FROM raw.client
UNION ALL SELECT 'disp', COUNT(*) FROM raw.disp
UNION ALL SELECT 'card', COUNT(*) FROM raw.card
UNION ALL SELECT 'loan', COUNT(*) FROM raw.loan
UNION ALL SELECT 'orders', COUNT(*) FROM raw.orders
UNION ALL SELECT 'trans', COUNT(*) FROM raw.trans
UNION ALL SELECT 'district', COUNT(*) FROM raw.district
ORDER BY table_name;
