SET search_path = shop;
CREATE INDEX orders_customer_idx   ON orders (customer_id);
CREATE INDEX orders_order_date_idx ON orders (order_date);
CREATE INDEX orders_store_idx      ON orders (store_id);
CREATE INDEX order_items_product_idx ON order_items (product_id);
CREATE INDEX products_brand_idx    ON products (brand_id);
CREATE INDEX products_category_idx ON products (category_id);
CREATE INDEX history_order_idx     ON order_status_history (order_id);
