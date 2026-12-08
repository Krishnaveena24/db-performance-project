USE perfdb;
-- Undo 05_indexes.sql and return to the baseline indexes.
-- Safe to run more than once, and safe if you only created some of the indexes.
--
-- Why it is not just three DROP INDEX lines: when you create an index that starts
-- with a foreign-key column, MySQL silently drops its automatic FK index
-- (fk_oi_order on order_items.order_id, fk_ord_cust on orders.customer_id),
-- because the new index can serve the foreign key. MySQL then refuses to drop
-- the new index (ERROR 1553) until another index on that column exists.

DROP PROCEDURE IF EXISTS tmp_ensure_fk_index;
DROP PROCEDURE IF EXISTS tmp_drop_index;
DELIMITER $$
-- create a plain index on col unless an index named idx_name already exists
CREATE PROCEDURE tmp_ensure_fk_index(IN p_table VARCHAR(64), IN p_index VARCHAR(64),
                                     IN p_col VARCHAR(64))
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.statistics
                 WHERE table_schema = DATABASE() AND table_name = p_table
                   AND index_name = p_index) THEN
    SET @ddl = CONCAT('CREATE INDEX ', p_index, ' ON ', p_table, ' (', p_col, ')');
    PREPARE s FROM @ddl; EXECUTE s; DEALLOCATE PREPARE s;
  END IF;
END$$
-- drop an index only if it exists
CREATE PROCEDURE tmp_drop_index(IN p_table VARCHAR(64), IN p_index VARCHAR(64))
BEGIN
  IF EXISTS (SELECT 1 FROM information_schema.statistics
             WHERE table_schema = DATABASE() AND table_name = p_table
               AND index_name = p_index) THEN
    SET @ddl = CONCAT('DROP INDEX ', p_index, ' ON ', p_table);
    PREPARE s FROM @ddl; EXECUTE s; DEALLOCATE PREPARE s;
  END IF;
END$$
DELIMITER ;

-- restore the baseline FK indexes first, then remove the tuning indexes
CALL tmp_ensure_fk_index('order_items', 'fk_oi_order', 'order_id');
CALL tmp_ensure_fk_index('orders',      'fk_ord_cust', 'customer_id');
CALL tmp_drop_index('order_items', 'idx_oi_order_cover');
CALL tmp_drop_index('orders',      'idx_orders_cust_date');
CALL tmp_drop_index('orders',      'idx_orders_status_date');

DROP PROCEDURE tmp_ensure_fk_index;
DROP PROCEDURE tmp_drop_index;
ANALYZE TABLE orders, order_items;
