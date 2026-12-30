# Benchmark Notes

## Environment
- Mac: MacBook Air ([Apple M5], [16GB]), macOS
- MySQL 8.4.13 (Homebrew), default settings
- Data (sanity check): orders = 500,000, order_items = 1,499,490, payments = 441,161
- Timing: 1 warm-up run discarded, 7 measured runs, median reported, warm cache
- Baseline indexes: PRIMARY keys + automatic FK indexes (see plans/baseline/indexes.txt)

---

## Baseline plan - Q1 monthly revenue by region
| Question | Observation (plans/baseline/q1_monthly_revenue_explain_analyze.txt) |
|---|---|
| Driving table and access type | orders, full table scan (500,000 rows read) |
| Largest step | order_items lookups (99,147 loops -> 296,629 rows), done at ~613 ms |
| Filters not served by an index | status = 'COMPLETED' and the order_date range |
| Sorts / temporary tables | Sort of 296,629 rows before grouping |
| Estimated vs actual rows | Filter estimated 5,543, actual 99,147 (~18x under). Caused a regions hash join with no condition: 594,882 rows, 6x more customer lookups than needed |
| Hypothesis | Index (status, order_date): range scan instead of full scan, better estimates |

---

## Change 1 - idx_orders_status_date (status, order_date)
Note: first idx1 run (11:54) was before ANALYZE TABLE; using second run (12:02).

    Q2  326.53 -> 261.10 ms  (-20%)  index used for the date/status filter
    Q4A  52.88 ->  40.13 ms  (-24%)
    Q4B  54.71 ->  32.13 ms  (-41%)
    Q5   90.73 ->  57.55 ms  (-37%)
    Q3    0.99 ->   0.95 ms  no meaningful change (index not relevant to Q3)
    Q1  604.62 -> 754.80 ms  (+25%, SLOWER)

Q1: the new index was NOT used. New statistics changed the join order:
regions -> customers (50,000) -> 50,000 lookups on orders via fk_ord_cust instead of one
sequential table scan. Same 99,147 rows kept, more work. The index cannot serve Q1 alone
because Q1 needs customer_id, which is not in the index.
Verdict: keep for Q2/Q4/Q5, but the Q1 regression must be addressed.

## Change 1b - replaced idx1 with (status, order_date, customer_id)
    Q5  90.73 -> 31.51 ms (-65% vs baseline): customer_id now in the index, covering
    Q1 604.62 -> 769.53 ms (+27% vs baseline): plan unchanged from idx1, new index still unused
Conclusion: the regression is caused by the optimizer's join order, not a missing column.

## Q1 JOIN_ORDER hint experiment (q1c, phase idx1b_hint)
    q1c (hinted) 477.66 ms vs baseline 604.62 ms (-21%)
Plan: covering index range scan on idx_orders_status_date_cust, exactly 99,147 entries read;
99,147 customer lookups (baseline: 594,882).
Range estimate 196,008 vs actual 99,147 (2x over) -> explains why the optimizer rejected this
plan on its own.

## Plan instability - Q1 (same data, same indexes, no change by me)
    Dec 8  11:54  idx1         slow plan (customers first)
    Dec 8  12:09  idx1b  Q1 769.53 ms  slow plan, 50,000 lookups via fk_ord_cust
    Dec 8  12:25  idx1b  Q1 474.45 ms  good plan, covering range scan
    Dec 12 11:30  idx1b  Q1 476.56 ms  good plan (stable after 4 days)
    Dec 12 12:06  idx2   Q1 540.10 ms  slow plan, lookups via idx_orders_cust_date
    Dec 12 12:11  idx2   Q1 477.24 ms  good plan again
Pattern: the slow plan appeared in the run right after each new index was created, then
switched to the good plan minutes later.
Test: 10 x (ANALYZE TABLE + EXPLAIN) with default sampling -> 10/10 good plan.
=> Not reproduced by re-sampling statistics. Cause not proven (possibly background statistics
recalculation, or how much of the new index is in memory). STATS_SAMPLE_PAGES was set to 500
for a test and reset to DEFAULT afterwards.
Decision: keep idx_orders_status_date_cust; no hint needed; re-check plans after index changes.

## Change 2 - idx_orders_cust_date (customer_id, order_date)
    Q3 0.99 -> 0.94 ms: no measurable change
Index used (ref, 173 rows) but "Using temporary; Using filesort" remains: GROUP BY builds a
temp table of all 173 orders before ORDER BY ... LIMIT 20, so index order is not used.
MySQL auto-dropped fk_ord_cust (the new index starts with customer_id) - confirmed in
possible_keys.

## Q3 rewrite (q3b) - pick 20 orders by index order first, then total them
Results identical to Q3 (diff = SAME).
Same run: Q3 0.93 ms -> Q3b 0.41 ms. Plan: Backward index scan on idx_orders_cust_date,
no temporary table, no filesort, stops after 20 rows.

## Change 3 - idx_oi_order_cover (order_id, product_id, quantity, unit_price)
    Q1   485.60 -> 323.50 ms (previous run -> now); baseline 604.62 -> 323.50 (-46%)
    Q2   238.17 -> 160.51 ms;                     baseline 326.53 -> 160.51 (-51%)
    Q3b    0.41 ->   0.28 ms
Plan: "Covering index lookup on oi using idx_oi_order_cover" - quantity and unit_price read
from the index, no table access for 99,147 lookups. Q1 kept the good plan in this run.
This idx3 run (Dec 12 12:25) is the FINAL result set: it has exactly the final index set.

---

## Costs
Index sizes (mysql.innodb_index_stats):

| Index | Size |
|---|---|
| fk_ord_cust (baseline, replaced) | 11.5 MB |
| fk_oi_order (baseline, replaced) | 29.6 MB |
| idx_orders_status_date_cust | 16.5 MB |
| idx_orders_cust_date | 15.5 MB |
| idx_oi_order_cover | 47.6 MB |

Net extra space: 79.6 - 41.1 = about 38.5 MB.

Write cost (bench/write_cost.sh: insert 10,000 orders + 10,000 order_items, then delete):
- baseline_indexes_v3: 10 runs, median 192.05 ms
- final_indexes_v3: 15 runs, median 220.00 ms -> about 15% slower inserts
Both sets were measured back-to-back in the same sessions; power mode not confirmed for
these runs, so they are compared only with each other.

---

## Transaction test (sp_refresh_daily_sales)
- Rows for 2025-06-15 before the forced failure: [6] rows, revenue [1030776.12]
- How the failure was forced: temporary BEFORE INSERT trigger raising SQLSTATE '45000'
  (created as root - binary logging blocks trigger creation for normal users)
- Error shown: ERROR 1644 (45000): forced failure for rollback test
- Rows after the failed call: [6] rows, revenue [1030776.12] - unchanged,
  so the DELETE was rolled back
- Trigger dropped afterwards

---

## Excluded runs
- results phase "final" (Dec 12 12:29) - run order mixed up; index state not confirmed.
- results phases final_v2, final_v3, final_v4, final_v5, power_check - every query about 2x
  slower at once, including queries whose plan and indexes did not change
  (Q3b 0.28 -> 0.47 ms, Q4B 32.70 -> 63.77 ms). Uniform slowdown = machine, not database.
  Battery icon showed Low Power Mode for at least some of these runs.
- write_cost "baseline_indexes", "baseline_indexes_v2", "final_indexes", "final_indexes_v2" -
  index state or power state uncertain.
Lessons: verify the index list before every measurement; use one Terminal session;
run benchmarks plugged in with Low Power Mode off; wait after creating an index.
