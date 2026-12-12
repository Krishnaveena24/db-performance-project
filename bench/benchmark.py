import csv, os, statistics, sys, time, datetime
import mysql.connector

PHASE = sys.argv[1] if len(sys.argv) > 1 else "baseline"   # e.g. baseline, idx1, idx2
RUNS = 7
QUERIES = ["q1_monthly_revenue", "q2_top_products", "q3_customer_history",
           "q4a_yearly_nonsargable", "q4b_yearly_sargable", "q5_unpaid_orders", "q1c_monthly_revenue_hinted", "q3b_customer_history_rewrite"]

conn = mysql.connector.connect(host="127.0.0.1", user="perf", database="perfdb",
                               password=os.environ["DB_PASS"])
cur = conn.cursor()

def run(sql):
    t0 = time.perf_counter()
    cur.execute(sql)
    rows = cur.fetchall()                       # fetch everything
    return (time.perf_counter() - t0) * 1000, len(rows)

with open("bench/results.csv", "a", newline="") as f:
    w = csv.writer(f)
    if f.tell() == 0:
        w.writerow(["timestamp", "phase", "query", "runs", "median_ms",
                    "min_ms", "max_ms", "rows"])
    for q in QUERIES:
        sql = open(f"sql/03_queries/{q}.sql").read().strip().rstrip(";")
        run(sql)                                # warm-up, discarded
        res = [run(sql) for _ in range(RUNS)]
        times = [r[0] for r in res]
        w.writerow([datetime.datetime.now().isoformat(timespec="seconds"), PHASE, q,
                    RUNS, round(statistics.median(times), 2), round(min(times), 2),
                    round(max(times), 2), res[0][1]])
        print(q, "median", round(statistics.median(times), 2), "ms")
conn.close()
