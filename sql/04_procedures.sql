USE perfdb;

DELIMITER $$

-- Report procedure: wraps Q1 with parameters
CREATE PROCEDURE sp_monthly_sales_report(IN p_start DATE, IN p_end DATE)
BEGIN
  SELECT r.region_name, DATE_FORMAT(o.order_date, '%Y-%m') AS sales_month,
         COUNT(DISTINCT o.order_id) AS orders,
         SUM(oi.quantity * oi.unit_price) AS revenue
  FROM orders o
  JOIN customers c    ON c.customer_id = o.customer_id
  JOIN regions r      ON r.region_id   = c.region_id
  JOIN order_items oi ON oi.order_id   = o.order_id
  WHERE o.status = 'COMPLETED' AND o.order_date >= p_start AND o.order_date < p_end
  GROUP BY r.region_name, sales_month
  ORDER BY r.region_name, sales_month;
END$$

-- Refresh procedure: delete + insert must succeed or fail together
CREATE PROCEDURE sp_refresh_daily_sales(IN p_day DATE)
BEGIN
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;            -- re-raise so the caller sees the error
  END;

  START TRANSACTION;
    DELETE FROM daily_sales_summary WHERE sales_date = p_day;

    INSERT INTO daily_sales_summary (sales_date, region_id, order_count, revenue)
    SELECT p_day, c.region_id, COUNT(DISTINCT o.order_id),
           SUM(oi.quantity * oi.unit_price)
    FROM orders o
    JOIN customers c    ON c.customer_id = o.customer_id
    JOIN order_items oi ON oi.order_id   = o.order_id
    WHERE o.status = 'COMPLETED'
      AND o.order_date >= p_day AND o.order_date < p_day + INTERVAL 1 DAY
    GROUP BY c.region_id;
  COMMIT;
END$$

DELIMITER ;

-- test calls:
CALL sp_monthly_sales_report('2025-01-01', '2025-07-01');
CALL sp_refresh_daily_sales('2025-06-15');
