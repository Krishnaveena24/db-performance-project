#!/bin/bash
# Save the execution plans of every query in sql/03_queries into plans/<phase>/
# Usage (from the project folder):   bash bench/capture_plans.sh baseline
#                                     bash bench/capture_plans.sh idx1
# Needs the perf password in DB_PASS:  export DB_PASS='your-password'
# Note: EXPLAIN ANALYZE really runs each query, so this takes a little while.

PHASE="${1:-baseline}"
OUT="plans/$PHASE"
mkdir -p "$OUT"
export MYSQL_PWD="$DB_PASS"
M="mysql -u perf perfdb"

# indexes at this moment
$M -t -e "SELECT table_name, index_name,
                 GROUP_CONCAT(column_name ORDER BY seq_in_index) AS cols
          FROM information_schema.statistics
          WHERE table_schema = 'perfdb'
          GROUP BY table_name, index_name
          ORDER BY table_name, index_name;" > "$OUT/indexes.txt"

for f in sql/03_queries/*.sql; do
  q=$(basename "$f" .sql)
  sql=$(sed 's/;[[:space:]]*$//' "$f")
  echo "capturing $q"
  $M -t -e "EXPLAIN FORMAT=TRADITIONAL $sql" > "$OUT/${q}_explain.txt"
  $M -t -e "EXPLAIN FORMAT=TREE $sql"        > "$OUT/${q}_explain_tree.txt"
  $M -e    "EXPLAIN ANALYZE $sql" | sed 's/\\n/\n/g' > "$OUT/${q}_explain_analyze.txt"
done
echo "saved to $OUT/"
