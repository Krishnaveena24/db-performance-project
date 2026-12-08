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
