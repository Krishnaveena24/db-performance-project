USE perfdb;
SET SESSION cte_max_recursion_depth = 1000000;

-- helper number table 1..1,000,000
CREATE TABLE seq (n INT PRIMARY KEY);
INSERT INTO seq (n)
  WITH RECURSIVE s(n) AS (SELECT 1 UNION ALL SELECT n + 1 FROM s WHERE n < 1000000)
  SELECT n FROM s;

INSERT INTO regions VALUES (1,'North'),(2,'South'),(3,'East'),(4,'West'),
                           (5,'Central'),(6,'International');
INSERT INTO categories (category_id, category_name)
  SELECT n, CONCAT('Category ', n) FROM seq WHERE n <= 12;

INSERT INTO customers (customer_id, full_name, email, region_id, signup_date, segment)
SELECT n, CONCAT('Customer ', n), CONCAT('customer', n, '@example.com'),
       1 + (CRC32(CONCAT('r', n)) % 6),
       DATE '2022-01-01' + INTERVAL (CRC32(CONCAT('sd', n)) % 730) DAY,
       ELT(1 + (CRC32(CONCAT('seg', n)) % 3), 'CONSUMER', 'SMB', 'ENTERPRISE')
FROM seq WHERE n <= 50000;

INSERT INTO products (product_id, product_name, category_id, unit_price, is_active)
SELECT n, CONCAT('Product ', n),
       1 + (CRC32(CONCAT('cat', n)) % 12),
       5 + (CRC32(CONCAT('p', n)) % 49500) / 100,
       IF(n % 20 = 0, 0, 1)
FROM seq WHERE n <= 2000;

-- skew: squaring a 0..1 value makes low customer_ids much more frequent
INSERT INTO orders (order_id, customer_id, order_date, status)
SELECT n,
       1 + FLOOR(POW((CRC32(CONCAT('c', n)) % 1000000) / 1000000, 2) * 50000),
       TIMESTAMP '2024-01-01 00:00:00'
         + INTERVAL (CRC32(CONCAT('d', n)) % 1051200) MINUTE,   -- 730 days of minutes
       CASE WHEN CRC32(CONCAT('s', n)) % 100 < 80 THEN 'COMPLETED'
            WHEN CRC32(CONCAT('s', n)) % 100 < 90 THEN 'SHIPPED'
            WHEN CRC32(CONCAT('s', n)) % 100 < 96 THEN 'CANCELLED'
            ELSE 'PENDING' END
FROM seq WHERE n <= 500000;

INSERT INTO order_items (order_id, product_id, quantity, unit_price)
SELECT x.order_id, x.product_id, x.quantity, p.unit_price
FROM (
  SELECT o.order_id,
         1 + (CRC32(CONCAT('i', o.order_id, '-', k.n)) % 2000) AS product_id,
         1 + (CRC32(CONCAT('q', o.order_id, '-', k.n)) % 4)    AS quantity
  FROM orders o
  JOIN seq k ON k.n <= 1 + (CRC32(CONCAT('lines', o.order_id)) % 5)
) x
JOIN products p ON p.product_id = x.product_id;

INSERT INTO payments (order_id, paid_at, amount, method)
SELECT o.order_id, o.order_date + INTERVAL 1 HOUR, t.total,
       ELT(1 + (CRC32(CONCAT('m', o.order_id)) % 3), 'CARD', 'BANK', 'WALLET')
FROM orders o
JOIN (SELECT order_id, SUM(quantity * unit_price) AS total
      FROM order_items GROUP BY order_id) t ON t.order_id = o.order_id
WHERE o.status IN ('COMPLETED', 'SHIPPED')
  AND CRC32(CONCAT('u', o.order_id)) % 100 >= 2;      -- ~2% left unpaid on purpose

ANALYZE TABLE regions, categories, customers, products, orders, order_items, payments;
