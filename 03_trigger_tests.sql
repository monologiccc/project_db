\set ON_ERROR_STOP on
SET search_path = shop;
BEGIN;
DO $$
DECLARE
    v_id integer;
    v_cnt integer;
BEGIN
    SELECT order_id INTO v_id FROM orders WHERE status_id = 1 ORDER BY order_id LIMIT 1;

    BEGIN
        UPDATE orders SET status_id = 4, shipped_date = CURRENT_DATE WHERE order_id = v_id;
        RAISE EXCEPTION 'ТЕСТ 1 ПРОВАЛЕН';
    EXCEPTION WHEN SQLSTATE 'BS004' THEN
        RAISE NOTICE 'Тест 1 пройден: Pending -> Completed запрещён';
    END;

    UPDATE orders SET status_id = 2 WHERE order_id = v_id;
    UPDATE orders SET status_id = 4, shipped_date = CURRENT_DATE WHERE order_id = v_id;
    SELECT COUNT(*) INTO v_cnt FROM order_status_history WHERE order_id = v_id;
    ASSERT v_cnt = 2, 'ТЕСТ 2 ПРОВАЛЕН';
    RAISE NOTICE 'Тест 2 пройден: в истории 2 записи';

    BEGIN
        UPDATE orders SET status_id = 1, shipped_date = NULL WHERE order_id = v_id;
        RAISE EXCEPTION 'ТЕСТ 3 ПРОВАЛЕН';
    EXCEPTION WHEN SQLSTATE 'BS004' THEN
        RAISE NOTICE 'Тест 3 пройден: Completed — конечный статус';
    END;

    UPDATE orders SET status_id = 4 WHERE order_id = v_id;
    SELECT COUNT(*) INTO v_cnt FROM order_status_history WHERE order_id = v_id;
    ASSERT v_cnt = 2, 'ТЕСТ 4 ПРОВАЛЕН';
    RAISE NOTICE 'Тест 4 пройден';
END $$;
ROLLBACK;
