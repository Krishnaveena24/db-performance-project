#!/bin/bash
# Times inserting 10,000 orders + 10,000 order_items, 5 times, then removes them.
LABEL="${1:-run}"
export MYSQL_PWD="$DB_PASS"
for i in 1 2 3 4 5; do
  ms=$(mysql -u perf perfdb -N -e "
    SET @t = NOW(6);
    INSERT INTO orders (order_id, customer_id, order_date, status)
      SELECT 500000 + n, 1 + (n % 50000), '2026-01-01', 'PENDING' FROM seq WHERE n <= 10000;
    INSERT INTO order_items (order_id, product_id, quantity, unit_price)
      SELECT 500000 + n, 1 + (n % 2000), 1, 10.00 FROM seq WHERE n <= 10000;
    SELECT ROUND(TIMESTAMPDIFF(MICROSECOND, @t, NOW(6)) / 1000, 1);
    DELETE FROM order_items WHERE order_id > 500000;
    DELETE FROM orders WHERE order_id > 500000;")
  echo "$LABEL,run$i,$ms" | tee -a bench/write_cost.csv
done
