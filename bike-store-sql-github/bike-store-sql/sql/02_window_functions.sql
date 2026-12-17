SET search_path = shop;

WITH monthly AS (
    SELECT date_trunc('month', o.order_date)::date AS month,
           SUM(oi.quantity * oi.list_price * (1 - oi.discount)) AS revenue
    FROM orders o
    JOIN order_items oi USING (order_id)
    WHERE o.order_date <= DATE '2018-03-31'
    GROUP BY 1
)
SELECT month,
       ROUND(revenue, 2) AS revenue,
       ROUND(SUM(revenue) OVER (ORDER BY month), 2) AS running_total,
       ROUND(100 * (revenue - LAG(revenue) OVER (ORDER BY month))
             / LAG(revenue) OVER (ORDER BY month), 1) AS mom_growth_pct
FROM monthly
ORDER BY month;

WITH sales AS (
    SELECT p.category_id, p.product_id, p.product_name,
           SUM(oi.quantity * oi.list_price * (1 - oi.discount)) AS revenue
    FROM order_items oi
    JOIN products p USING (product_id)
    GROUP BY p.product_id
), ranked AS (
    SELECT *, DENSE_RANK() OVER (PARTITION BY category_id ORDER BY revenue DESC) AS place
    FROM sales
)
SELECT c.category_name, r.place, r.product_name, ROUND(r.revenue, 2) AS revenue
FROM ranked r
JOIN categories c USING (category_id)
WHERE r.place <= 3
ORDER BY c.category_name, r.place;
