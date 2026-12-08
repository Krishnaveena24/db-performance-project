SELECT o.order_id, o.customer_id, o.order_date
FROM orders o
WHERE o.status = 'COMPLETED'
  AND o.order_date >= '2025-10-01'
  AND NOT EXISTS (SELECT 1 FROM payments p WHERE p.order_id = o.order_id)
ORDER BY o.order_date;
