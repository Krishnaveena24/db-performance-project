SELECT r.region_name,
       DATE_FORMAT(o.order_date, '%Y-%m')      AS sales_month,
       COUNT(DISTINCT o.order_id)              AS orders,
       SUM(oi.quantity * oi.unit_price)        AS revenue
FROM orders o
JOIN customers   c  ON c.customer_id = o.customer_id
JOIN regions     r  ON r.region_id   = c.region_id
JOIN order_items oi ON oi.order_id   = o.order_id
WHERE o.status = 'COMPLETED'
  AND o.order_date >= '2025-01-01' AND o.order_date < '2025-07-01'
GROUP BY r.region_name, sales_month
ORDER BY r.region_name, sales_month;
