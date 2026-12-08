SELECT COUNT(*) AS orders
FROM orders
WHERE YEAR(order_date) = 2025 AND status = 'COMPLETED';
