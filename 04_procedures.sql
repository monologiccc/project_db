SET search_path = shop;

CREATE PROCEDURE create_order(
    p_customer_id integer,
    p_staff_id    integer,
    p_required    date,
    p_items       jsonb,
    INOUT p_order_id integer DEFAULT NULL
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = shop, pg_temp
AS $$
DECLARE
    v_store  integer;
    v_item   record;
    v_stock  integer;
    v_price  numeric(10,2);
    v_line   integer := 0;
BEGIN
    IF p_items IS NULL OR jsonb_typeof(p_items) <> 'array' OR jsonb_array_length(p_items) = 0 THEN
        RAISE EXCEPTION 'Заказ должен содержать хотя бы одну позицию' USING ERRCODE = 'BS003';
    END IF;
    IF p_required IS NULL OR p_required < CURRENT_DATE THEN
        RAISE EXCEPTION 'Желаемая дата не может быть в прошлом' USING ERRCODE = 'BS003';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM customers WHERE customer_id = p_customer_id) THEN
        RAISE EXCEPTION 'Клиент % не найден', p_customer_id USING ERRCODE = 'BS002';
    END IF;
    SELECT store_id INTO v_store FROM staffs WHERE staff_id = p_staff_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Сотрудник % не найден', p_staff_id USING ERRCODE = 'BS002';
    END IF;

    INSERT INTO orders (customer_id, required_date, store_id, staff_id, stock_reserved)
    VALUES (p_customer_id, p_required, v_store, p_staff_id, true)
    RETURNING order_id INTO p_order_id;

    FOR v_item IN
        SELECT * FROM jsonb_to_recordset(p_items)
            AS x(product_id integer, quantity integer, discount numeric)
        ORDER BY product_id
    LOOP
        IF v_item.product_id IS NULL OR v_item.quantity IS NULL OR v_item.quantity <= 0
           OR coalesce(v_item.discount, 0) NOT BETWEEN 0 AND 0.5 THEN
            RAISE EXCEPTION 'Неверная позиция: нужны product_id, quantity > 0 и скидка от 0 до 0.5'
                USING ERRCODE = 'BS003';
        END IF;

        SELECT list_price INTO v_price FROM products WHERE product_id = v_item.product_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'Товар % не найден', v_item.product_id USING ERRCODE = 'BS002';
        END IF;

        SELECT quantity INTO v_stock FROM stocks
         WHERE store_id = v_store AND product_id = v_item.product_id
           FOR UPDATE;
        IF coalesce(v_stock, 0) < v_item.quantity THEN
            RAISE EXCEPTION 'Недостаточно товара %: в наличии %, нужно %',
                v_item.product_id, coalesce(v_stock, 0), v_item.quantity
                USING ERRCODE = 'BS001';
        END IF;

        UPDATE stocks SET quantity = quantity - v_item.quantity
         WHERE store_id = v_store AND product_id = v_item.product_id;

        v_line := v_line + 1;
        INSERT INTO order_items (order_id, item_id, product_id, quantity, list_price, discount)
        VALUES (p_order_id, v_line, v_item.product_id, v_item.quantity,
                v_price, coalesce(v_item.discount, 0));
    END LOOP;
END;
$$;

CREATE PROCEDURE set_order_status(p_order_id integer, p_status smallint)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = shop, pg_temp
AS $$
DECLARE
    v_order orders%ROWTYPE;
BEGIN
    SELECT * INTO v_order FROM orders WHERE order_id = p_order_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Заказ % не найден', p_order_id USING ERRCODE = 'BS002';
    END IF;
    IF v_order.status_id = p_status THEN
        RAISE EXCEPTION 'Заказ % уже в этом статусе', p_order_id USING ERRCODE = 'BS004';
    END IF;

    UPDATE orders
       SET status_id    = p_status,
           shipped_date = CASE WHEN p_status = 4 THEN CURRENT_DATE END
     WHERE order_id = p_order_id;

    IF p_status = 3 AND v_order.stock_reserved THEN
        UPDATE stocks s SET quantity = s.quantity + i.quantity
          FROM order_items i
         WHERE i.order_id = p_order_id
           AND s.store_id = v_order.store_id
           AND s.product_id = i.product_id;
        UPDATE orders SET stock_reserved = false WHERE order_id = p_order_id;
    END IF;
END;
$$;
