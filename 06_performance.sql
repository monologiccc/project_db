SET search_path = shop;
ANALYZE;

EXPLAIN ANALYZE
SELECT * FROM order_items WHERE product_id = 2;

BEGIN;
DROP INDEX order_items_product_idx;
EXPLAIN ANALYZE
SELECT * FROM order_items WHERE product_id = 2;
ROLLBACK;
