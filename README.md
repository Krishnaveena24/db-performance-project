# Database Performance Optimization and Reporting

## Problem
Reporting queries on a sales database with 500,000 orders were slow, and there was
no evidence for which optimizations actually helped.

## What I built
- Normalized sales schema (ER diagram: `docs/er_diagram.png`)
- Deterministic data generator: 500k orders, ~1.5M order items, ~440k payments
- 5 reporting queries (joins, CTE + window function, top-N, sargable rewrite, anti-join)
- 2 stored procedures, one of them transactional with rollback on error
- Baseline vs tuned execution plans (`plans/`) and repeatable benchmarks (`bench/`)

## Environment
<!-- fill in from your own machine -->
MySQL [version] | [Mac model, chip] | [RAM] | SSD | innodb_buffer_pool_size [value]
Timing: warm cache, 1 warm-up run discarded, 7 measured runs, median reported.

## How to reproduce
```bash
mysql -u perf -p < sql/01_schema.sql
mysql -u perf -p perfdb < sql/02_seed_data.sql
export DB_PASS='your-password'
bash bench/capture_plans.sh baseline        # plans before tuning
python bench/benchmark.py baseline          # timings before tuning
# apply ONE block from sql/05_indexes.sql, then:
bash bench/capture_plans.sh idx1
python bench/benchmark.py idx1
# undo all tuning indexes:
mysql -u perf -p perfdb < sql/06_rollback.sql
```

## Results (measured on the machine above)
<!-- only numbers from bench/results.csv and plans/ -->
| Query | Change | Before median (ms) | After median (ms) | Plan change |
|-------|--------|--------------------|-------------------|-------------|
| Q1 | | | | |
| Q2 | | | | |
| Q3 | | | | |
| Q4 | | | | |
| Q5 | | | | |

## Trade-offs
- Index storage added: [measured MB]
- Write cost (insert 10,000 orders): [before ms] -> [after ms]
- Indexes I tested and rejected, and why: ...

## What I learned / next steps
...
