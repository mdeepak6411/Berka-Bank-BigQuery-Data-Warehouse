# Banking Data Warehouse on Google BigQuery1

A layered data warehouse for a retail bank, built entirely in BigQuery SQL on the Berka Czech bank dataset: 8 related files and about 1 million transactions. It covers ingestion, cleaning, a star schema, partitioning and clustering, an incremental MERGE (upsert) with an audit trail, reporting views and data quality checks.

## The question

A bank's raw data arrives as separate files with number dates, Czech codes and hidden fields. Before any dashboard can be trusted, the data has to be cleaned, modelled and kept up to date as loans change status every month. This project answers: **how do you turn raw bank files into fast, low-cost, reliable tables that a BI tool can read directly?**

## Architecture

```mermaid
flowchart LR
    A[8 CSV files<br/>Berka dataset] --> B[raw<br/>as loaded]
    B --> C[staging<br/>cleaned, decoded,<br/>one row per key]
    C --> D[mart<br/>star schema,<br/>partitioned + clustered]
    E[monthly loan<br/>update batch] -->|MERGE upsert| D
    D --> F[reporting<br/>KPI and risk views]
    F --> G[BI tool<br/>Tableau / Looker Studio]
```

| Dataset | Purpose |
| --- | --- |
| `raw` | The 8 files exactly as loaded (delimiter `;`, schema auto detect) |
| `staging` | Typed, cleaned and translated tables, one row per key |
| `mart` | Star schema: 2 facts, 4 dimensions, plus a loan status history table |
| `reporting` | Views with KPIs, window functions and risk rankings |

## Data

[Berka dataset](https://www.kaggle.com/datasets/marceloventura/the-berka-dataset) (PKDD'99 Financial Dataset, CC0): anonymised data from a Czech bank, 1993 to 1998.

| Table | Rows |
| --- | --- |
| account | 4,500 |
| client | 5,369 |
| disp (client to account link) | 5,369 |
| card | 892 |
| loan | 682 |
| order (standing payment orders) | 6,471 |
| trans | 1,056,320 |
| district | 77 |

## What was built

**1. Ingestion (`01`)**: 8 CSV files uploaded to `raw` with a `;` delimiter, and row counts checked against the source files.

**2. Staging (`02`)**: cleaning problems solved in SQL:
- Dates stored as numbers (`930705`) converted to real dates with a reusable temp function
- Gender decoded from the birth number (for women, 50 is added to the birth month)
- Czech codes translated (`PRIJEM` = credit, `VYDAJ` = debit, `POPLATEK MESICNE` = monthly statement, and so on)
- District columns `A1` to `A16` renamed, and `?` values loaded as NULL
- `QUALIFY ROW_NUMBER()` to guarantee one row per key

**3. Mart, a star schema (`03`)**

| Table | Grain | Design |
| --- | --- | --- |
| `fact_transactions` | 1 row per transaction | Partitioned by month, clustered by `account_id`, `direction` |
| `fact_loans` | 1 row per loan | Clustered by `status_code`, target of the MERGE |
| `dim_account` | 1 row per account | Owner, card type, number of users, has loan |
| `dim_client` | 1 row per client | Gender, birth date, region |
| `dim_district` | 1 row per district | Demographics, salary, unemployment |
| `dim_date` | 1 row per day | Calendar attributes |

**4. Incremental load with MERGE (`04`)**: a monthly batch of loan changes (finished, written off, fallen into debt, new loans) is upserted into `fact_loans`. Matching loans are updated in place, new loans are inserted, and every status change is logged to `loan_status_history` first. Re-running the same batch changes nothing (idempotent).

| Status | Before | After MERGE |
| --- | --- | --- |
| A Finished, paid | 203 | 208 |
| B Finished, not paid | 31 | 34 |
| C Running, OK | 403 | 398 |
| D Running, in debt | 45 | 44 |
| **Total** | **682** | **684** |

**5. Reporting views (`05`)**: `v_monthly_kpis` (LAG for month on month, running SUM for year to date, ROWS window for a 3-month moving average), `v_loan_risk_by_region` (bad-loan rate, portfolio share, RANK), `v_loan_risk_by_segment` and `v_account_latest_balance`.

**6. Data quality (`06`)**: 10 PASS/FAIL checks: row counts reconcile from raw to mart, no duplicate keys after the MERGE, no null or orphan keys, every account has an owner, valid date ranges and status codes.

**7. Cost proof (`07`)**: the same December 1998 query on a flat copy and on the partitioned table.

| Table | Bytes processed |
| --- | --- |
| Flat (no partition, no cluster) | [FLAT_MB] MB |
| Partitioned by month + clustered | [PARTITIONED_MB] MB |
| **Saving** | **[SAVING]%** |

## Key findings

- **11.4% of loans are bad** (78 of 684 are finished unpaid or running in debt).
- **West Bohemia has the highest bad-loan rate at 15.8%** (9 of 57 loans). **North Bohemia has the lowest at 1.6%** (1 of 61).
- **North Moravia is the biggest risk exposure**: a 15.4% bad-loan rate on 17.5% of the loan book.
- **December 1998 credits jumped 25.9%** month on month while transaction count fell 7.1%, pointing to year-end interest and pension credits.

## How to run

1. Create a Google Cloud project and open BigQuery. Create datasets `raw`, `staging` and `mart` in the same location (this project used `asia-south1`).
2. Download the Berka dataset and upload the 8 files to `raw` (Create table > Upload, field delimiter Custom `;`, header rows to skip 1, schema auto detect, null marker `?` for district). Name the order file's table `orders`.
3. Run the files in `sql/` in order, `01` to `07`. Every check query should match the numbers in this README.

## Tools

Google BigQuery (Standard SQL), Google Cloud free trial

## Author

**Deepak Mishra**, Tableau Developer, Tableau Desktop Specialist

[LinkedIn](https://www.linkedin.com/in/md64) | [Portfolio](https://portfolio-deepak6411.netlify.app/) | [Tableau Public](https://public.tableau.com/app/profile/deepak.mishra6411)
