SELECT o.order_id, o.order_date, o.status,
       (SELECT SUM(oi.quantity * oi.unit_price)
        FROM order_items oi WHERE oi.order_id = o.order_id) AS order_total
FROM orders o
WHERE o.customer_id = 42
ORDER BY o.order_date DESC LIMIT 20;
