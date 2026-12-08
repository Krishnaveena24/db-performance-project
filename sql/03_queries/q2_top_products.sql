WITH product_rev AS (
  SELECT p.category_id, p.product_id, p.product_name,
         SUM(oi.quantity * oi.unit_price) AS revenue
  FROM order_items oi
  JOIN orders   o ON o.order_id   = oi.order_id
  JOIN products p ON p.product_id = oi.product_id
  WHERE o.status = 'COMPLETED'
    AND o.order_date >= '2025-10-01' AND o.order_date < '2026-01-01'
  GROUP BY p.category_id, p.product_id, p.product_name
), ranked AS (
  SELECT pr.*, RANK() OVER (PARTITION BY category_id ORDER BY revenue DESC) AS rnk
  FROM product_rev pr
)
SELECT c.category_name, ranked.product_name, ranked.revenue, ranked.rnk
FROM ranked JOIN categories c ON c.category_id = ranked.category_id
WHERE ranked.rnk <= 5
ORDER BY c.category_name, ranked.rnk;
