SET search_path = shop;

SELECT p.product_name, b.brand_name, c.category_name, p.list_price
FROM products p, brands b, categories c
WHERE p.brand_id = b.brand_id
  AND p.category_id = c.category_id
  AND b.brand_name = 'Trek'
ORDER BY p.list_price DESC
LIMIT 10;

SELECT cu.customer_id, cu.first_name, cu.last_name
FROM customers cu
WHERE cu.customer_id IN (
    SELECT o.customer_id
    FROM orders o
    WHERE o.order_id IN (
        SELECT oi.order_id
        FROM order_items oi
        JOIN products p USING (product_id)
        JOIN categories c USING (category_id)
        WHERE c.category_name = 'Electric Bikes'))
ORDER BY cu.customer_id;

WITH pairs AS (
    SELECT a.product_id AS product_1, b.product_id AS product_2, COUNT(*) AS times
    FROM order_items a
    JOIN order_items b ON a.order_id = b.order_id AND a.product_id < b.product_id
    GROUP BY a.product_id, b.product_id
)
SELECT p1.product_name AS product_1, p2.product_name AS product_2, pairs.times
FROM pairs
JOIN products p1 ON p1.product_id = pairs.product_1
JOIN products p2 ON p2.product_id = pairs.product_2
ORDER BY pairs.times DESC, product_1, product_2
LIMIT 10;

SELECT s.store_name,
    ROUND(SUM(oi.quantity * oi.list_price * (1 - oi.discount))
          FILTER (WHERE c.category_name = 'Mountain Bikes'), 0) AS mountain_bikes,
    ROUND(SUM(oi.quantity * oi.list_price * (1 - oi.discount))
          FILTER (WHERE c.category_name = 'Road Bikes'), 0) AS road_bikes,
    ROUND(SUM(oi.quantity * oi.list_price * (1 - oi.discount))
          FILTER (WHERE c.category_name = 'Cruisers Bicycles'), 0) AS cruisers,
    ROUND(SUM(oi.quantity * oi.list_price * (1 - oi.discount)), 0) AS total_revenue
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
JOIN products p     ON p.product_id = oi.product_id
JOIN categories c   ON c.category_id = p.category_id
JOIN stores s       ON s.store_id = o.store_id
GROUP BY s.store_name
ORDER BY total_revenue DESC;

SELECT p.product_id, p.product_name, p.model_year, p.list_price
FROM products p
LEFT JOIN order_items oi ON oi.product_id = p.product_id
WHERE oi.product_id IS NULL
ORDER BY p.list_price DESC;

SELECT b.brand_name, SUM(oi.quantity) AS units_sold
FROM order_items oi
JOIN products p USING (product_id)
JOIN brands b USING (brand_id)
GROUP BY b.brand_name
ORDER BY units_sold DESC;

SELECT s.store_name,
       COUNT(DISTINCT o.order_id)    AS orders_count,
       COUNT(DISTINCT o.customer_id) AS customers_count,
       ROUND(SUM(oi.quantity * oi.list_price * (1 - oi.discount)), 2) AS revenue,
       ROUND(SUM(oi.quantity * oi.list_price * (1 - oi.discount))
             / COUNT(DISTINCT o.order_id), 2) AS avg_check
FROM stores s
JOIN orders o USING (store_id)
JOIN order_items oi USING (order_id)
GROUP BY s.store_name
ORDER BY revenue DESC;

SELECT p.product_name, p.category_id, p.list_price
FROM products p
WHERE p.list_price > (
    SELECT AVG(p2.list_price) FROM products p2 WHERE p2.category_id = p.category_id)
ORDER BY p.category_id, p.list_price DESC;

SELECT cu.customer_id, cu.first_name, cu.last_name,
       COUNT(DISTINCT o.order_id) AS orders_count,
       ROUND(SUM(oi.quantity * oi.list_price * (1 - oi.discount)), 2) AS total_spent
FROM customers cu
JOIN orders o USING (customer_id)
JOIN order_items oi USING (order_id)
GROUP BY cu.customer_id
HAVING COUNT(DISTINCT o.order_id) >= 3
ORDER BY total_spent DESC
LIMIT 20;
