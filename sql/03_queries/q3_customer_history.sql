SELECT o.order_id, o.order_date, o.status,
       SUM(oi.quantity * oi.unit_price) AS order_total
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.customer_id = 42                -- a 'heavy' customer because of the skew
GROUP BY o.order_id, o.order_date, o.status
ORDER BY o.order_date DESC
LIMIT 20;
