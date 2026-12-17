SET search_path = shop;

BEGIN;
SELECT product_id, quantity FROM stocks WHERE store_id = 1 AND product_id IN (2, 3) ORDER BY 1;
CALL create_order(1, 2, CURRENT_DATE + 3, '[{"product_id": 2, "quantity": 1}]', NULL);
SELECT product_id, quantity FROM stocks WHERE store_id = 1 AND product_id IN (2, 3) ORDER BY 1;
ROLLBACK;

SELECT (SELECT COUNT(*) FROM orders) AS orders_before,
       (SELECT quantity FROM stocks WHERE store_id = 1 AND product_id = 2) AS stock_before;

BEGIN;

CALL create_order(1, 2, CURRENT_DATE + 3,
    '[{"product_id": 2, "quantity": 1}, {"product_id": 3, "quantity": 1000}]', NULL);

ROLLBACK;

SELECT (SELECT COUNT(*) FROM orders) AS orders_after,
       (SELECT quantity FROM stocks WHERE store_id = 1 AND product_id = 2) AS stock_after;
