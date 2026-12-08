USE perfdb;
-- Apply ONE block at a time, then re-capture plans and re-run the benchmark.
-- Before each step, record the current indexes (see docs/benchmark_notes.md).
-- Note: creating index 2 or 4 makes MySQL drop the automatic FK index on the
-- same leading column (fk_ord_cust / fk_oi_order). Record that in your notes.
-- (After you have run 06_rollback.sql once, those FK indexes are explicit and stay;
--  check sys.schema_redundant_indexes and decide whether to drop them.)

-- index 1: equality on status + range on order_date (Q1, Q2, Q4B, Q5)
CREATE INDEX idx_orders_status_date ON orders (status, order_date);
ANALYZE TABLE orders;

-- index 2: customer lookup sorted by date (Q3)
CREATE INDEX idx_orders_cust_date ON orders (customer_id, order_date);
ANALYZE TABLE orders;

-- index 4: covering index for order_items (Q1, Q2, Q3) - must earn its size
CREATE INDEX idx_oi_order_cover ON order_items (order_id, product_id, quantity, unit_price);
ANALYZE TABLE order_items;
