# Benchmark Notes

## Environment (record once, keep unchanged)
- Mac model / chip / RAM:
- macOS version:
- MySQL version (SELECT VERSION()):
- innodb_buffer_pool_size:
- Data: orders = , order_items = , payments =  (from sanity checks)
- Cache state for all runs: warm / cold

## Baseline indexes
(paste plans/baseline/indexes.txt)

---

## Plan worksheet - copy this block once per query

### Q_ - name
| Question | Observation (from saved plan) |
|---|---|
| Driving table and access type | |
| Largest step by actual time / rows | |
| Filters not served by an index | |
| Sorts / temporary tables / filesort | |
| Estimated vs actual rows mismatch? | |
| Hypothesis: what might help, and why | |

---

## Changes log (one entry per change)

### Change 1 - (index or rewrite)
- Date/time:
- Exact statement:
- Indexes after the change (plans/<phase>/indexes.txt):
- Queries re-measured:

---

## Findings - one per query

Q_ - name
Baseline: [access type] on [table], [N] rows examined, median [X] ms (7 runs, warm cache).
Change:   ...
After:    [access type], [M] rows examined, median [Y] ms (7 runs, warm cache).
Why:      ...
Cost:     index size +[Z] MB; insert of 10k orders [A] ms -> [B] ms.
Verdict:  keep / drop, because ...

---

## Transaction test (sp_refresh_daily_sales)
- Rows for the day before the forced failure:
- How the failure was forced:
- Rows after the failed call (should be unchanged):
- Error message shown:

## Costs
| Measure | Before | After |
|---|---|---|
| orders index size (MB) | | |
| order_items index size (MB) | | |
| Insert 10,000 orders (median ms) | | |


### Change 1 - idx_orders_status_date (status, order_date)
Note: first idx1 run (11:54) was before ANALYZE TABLE; using second run (12:02).

Q2  326.53 -> 261.10 ms  (-20%)  index used for the date/status filter
Q4A  52.88 ->  40.13 ms  (-24%)  
Q4B  54.71 ->  32.13 ms  (-41%)  
Q5   90.73 ->  57.55 ms  (-37%)  
Q3    0.99 ->   0.95 ms  no meaningful change (index not relevant to Q3)
Q1  604.62 -> 754.80 ms  (+25%, SLOWER)
    New index NOT used by Q1. New statistics changed the join order:
    regions -> customers (50,000) -> 50,000 lookups on orders via fk_ord_cust
    instead of one sequential table scan. Same 99,147 rows kept, more work.
    Index cannot serve Q1 alone because Q1 needs customer_id (not in index).
Verdict: keep for Q2/Q4/Q5, but Q1 regression must be addressed (see Change 1b).

### Change 1b - replaced idx1 with (status, order_date, customer_id)
Q5  90.73 -> 31.51 ms (-65% vs baseline): customer_id now in index, covering
Q1  604.62 -> 769.53 ms (+27% vs baseline): plan unchanged from idx1, new index
    still not used. Conclusion: the regression is caused by the optimizer's
    join order (customers first, 50,000 lookups on orders), not a missing column.
Next: test with JOIN_ORDER hint to confirm the diagnosis.