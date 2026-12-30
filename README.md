# Database Performance Optimization and Reporting

Slow reporting queries, measured and tuned with evidence: execution plans before and after
every change, repeatable timings, and the cost of each index.

## Problem
Reporting queries on a sales database (500,000 orders, ~1.5M order items) were slow, and
there was no evidence for which optimizations actually helped.

## What I built
- Normalized sales schema - ER diagram: [`docs/er_diagram.png`](docs/er_diagram.png)
- Deterministic data generator (`sql/02_seed_data.sql`): 500,000 orders, 1,499,490 order items,
  441,161 payments - identical data on every run
- 5 reporting queries (`sql/03_queries/`): multi-table joins, CTE + window function, top-N,
  non-sargable vs sargable predicate, anti-join
- 2 stored procedures (`sql/04_procedures.sql`); `sp_refresh_daily_sales` runs DELETE + INSERT
  in one transaction with rollback on error
- Execution plans for every phase in `plans/` and timings in `bench/results.csv`
- Scripts: `bench/benchmark.py` (timing), `bench/capture_plans.sh` (plans),
  `bench/write_cost.sh` (insert cost), `sql/06_rollback.sql` (undo tuning indexes)

## Environment
MacBook Air ([Apple M5], [16GB]) | macOS | MySQL 8.4.13 (Homebrew), default settings
Timing method: 1 warm-up run discarded, 7 measured runs, median reported, warm cache.

## Results (measured)
Baseline = Dec 8 run (automatic FK indexes only). Final = `idx3` run, Dec 12 12:25 (final index set).

| Query | Baseline (ms) | Final (ms) | Change | What changed in the plan |
|---|---|---|---|---|
| Q1 monthly revenue by region | 604.62 | 323.50 | -46% | Full table scan -> covering index range scan; covering lookups on order_items |
| Q2 top 5 products per category | 326.53 | 160.51 | -51% | Range scan on orders + covering index on order_items |
| Q3 customer's latest orders | 0.99 | 0.71 | sub-ms | Index used, but GROUP BY still forces temp table + filesort |
| Q3b (rewrite of Q3) | 0.99 | 0.28 | -72% | Backward index scan, stops after 20 rows, no filesort; same result rows |
| Q4A `YEAR(order_date) = 2025` | 52.88 | 41.03 | -22% | Only the `status` part of the index is usable (non-sargable) |
| Q4B date range rewrite | 54.71 | 32.70 | -40% | Both `status` and the date range used |
| Q5 completed orders without payment | 90.73 | 30.59 | -66% | Index now includes `customer_id`, answered from the index |

All tuned queries return the same row counts as the baseline (`rows` column in `bench/results.csv`).

## Indexes added
| Index | Size | Helps |
|---|---|---|
| `orders (status, order_date, customer_id)` | 16.5 MB | Q1, Q2, Q4, Q5 |
| `orders (customer_id, order_date)` | 15.5 MB | Q3 / Q3b |
| `order_items (order_id, product_id, quantity, unit_price)` | 47.6 MB | Q1, Q2, Q3b |

They replaced the automatic FK indexes `fk_ord_cust` (11.5 MB) and `fk_oi_order` (29.6 MB).
Net extra space: about **38.5 MB**.

## Trade-offs and findings (measured)
- **Write cost:** inserting 10,000 orders + 10,000 order items went from a median of
  192.05 ms (10 runs, `baseline_indexes_v3`) to 220.00 ms (15 runs, `final_indexes_v3`),
  about **15% slower**. Both sets were measured back-to-back in the same sessions; the power
  mode during these runs was not confirmed, so compare them with each other, not with query times.
- **An index made a query slower without being used.** The first index (`status, order_date`)
  made Q1 25% slower (604.62 -> 754.80 ms). Q1 did not use it; the new statistics changed the
  join order to customers-first with 50,000 lookups on orders instead of one sequential scan.
- **Bad estimate, bad plan.** The optimizer estimated 196,008 rows for the date range; the
  actual was 99,147. A `JOIN_ORDER` hint test (q1c) confirmed that the orders-first plan was faster.
- **Plan instability.** The slow Q1 plan appeared in the run right after each new index was
  created, then switched to the good plan minutes later with no change by me. 10 repeated
  `ANALYZE TABLE` + `EXPLAIN` runs all chose the good plan, so it was not reproduced by
  re-sampling statistics. Cause not proven.
- **A rewrite can beat an index.** Q3 kept its filesort even with the right index; rewriting it
  to pick 20 orders first and total them afterwards removed the filesort.
- **MySQL silently drops its automatic FK index** when a new index starts with the same column.
  `sql/06_rollback.sql` re-creates the FK index first, otherwise DROP INDEX fails (ERROR 1553).

## Transaction test
`sp_refresh_daily_sales` deletes and re-inserts one day inside a transaction. A temporary trigger
forced the INSERT to fail (ERROR 1644). After the failed call the day's rows and revenue were
unchanged, so the DELETE was rolled back. Details in `docs/benchmark_notes.md`.

## Excluded runs (honest reporting)
Runs where every query became about 2x slower at the same time, including queries whose plan
and indexes did not change (e.g. Q3b 0.28 -> 0.47 ms), were excluded as a machine slowdown,
not a database effect. Low Power Mode was on for at least some of these runs.
Excluded phases: `final`, `final_v2`, `final_v3`, `final_v4`, `final_v5`, `power_check`;
write-cost runs `baseline_indexes`, `baseline_indexes_v2`, `final_indexes`, `final_indexes_v2`.
Raw data is kept in `bench/results.csv` and `bench/write_cost.csv`.

## How to reproduce
    mysql -u perf -p < sql/01_schema.sql
    mysql -u perf -p perfdb < sql/02_seed_data.sql
    mysql -u perf -p perfdb < sql/04_procedures.sql
    export DB_PASS='<your password>'
    bash bench/capture_plans.sh baseline && python bench/benchmark.py baseline
    # apply one index from sql/05_indexes.sql, wait, then capture + benchmark again

## What I learned
- Measure every change: one index made a query slower even though the query didn't use it.
- Read the plan, not just the time: estimated vs actual rows explained the bad join order.
- A query rewrite (Q3b) can solve what an index alone cannot.
- Control the environment: Low Power Mode doubled every timing, so those runs were excluded.
