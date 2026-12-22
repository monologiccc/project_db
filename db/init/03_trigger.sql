SET search_path = shop;

CREATE FUNCTION check_order_status() RETURNS trigger
LANGUAGE plpgsql
SET search_path = shop, pg_temp
AS $$
BEGIN
    IF NOT ((OLD.status_id = 1 AND NEW.status_id IN (2, 3)) OR
            (OLD.status_id = 2 AND NEW.status_id IN (3, 4))) THEN
        RAISE EXCEPTION 'Недопустимый переход статуса заказа %: % -> %',
            OLD.order_id, OLD.status_id, NEW.status_id
            USING ERRCODE = 'BS004';
    END IF;

    INSERT INTO order_status_history (order_id, old_status_id, new_status_id)
    VALUES (OLD.order_id, OLD.status_id, NEW.status_id);
    RETURN NEW;
END;
$$;

CREATE TRIGGER orders_status_guard
BEFORE UPDATE OF status_id ON orders
FOR EACH ROW
WHEN (OLD.status_id IS DISTINCT FROM NEW.status_id)
EXECUTE FUNCTION check_order_status();
