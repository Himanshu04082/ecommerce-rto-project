-- E-commerce RTO Analysis Queries
USE ecommerce_rto;

-- Check: row counts in all tables
SELECT 'customers' AS table_name, COUNT(*) AS total_rows FROM customers
UNION ALL
SELECT 'products', COUNT(*) FROM products
UNION ALL
SELECT 'orders', COUNT(*) FROM orders;

-- Q1: How many orders are RTO?
SELECT COUNT(*) AS rto_orders
FROM orders
WHERE order_status = 'RTO';

-- Q2: What is the overall RTO rate?
SELECT
    COUNT(*) AS shipped_orders,
    SUM(CASE WHEN order_status = 'RTO' THEN 1 ELSE 0 END) AS rto_orders,
    ROUND(100 * SUM(CASE WHEN order_status = 'RTO' THEN 1 ELSE 0 END)
          / COUNT(*), 2) AS rto_rate_pct
FROM orders
WHERE order_status IN ('Delivered', 'Returned', 'RTO');

-- Q3: What is the RTO rate for each payment mode?
SELECT
    payment_mode,
    COUNT(*) AS shipped_orders,
    SUM(CASE WHEN order_status = 'RTO' THEN 1 ELSE 0 END) AS rto_orders,
    ROUND(100 * SUM(CASE WHEN order_status = 'RTO' THEN 1 ELSE 0 END)
          / COUNT(*), 2) AS rto_rate_pct
FROM orders
WHERE order_status IN ('Delivered', 'Returned', 'RTO')
GROUP BY payment_mode
ORDER BY rto_rate_pct DESC;

-- Q4: Which product categories have the highest return rate?
SELECT
    p.category,
    COUNT(*) AS reached_orders,
    SUM(CASE WHEN o.order_status = 'Returned' THEN 1 ELSE 0 END) AS returned_orders,
    ROUND(100 * SUM(CASE WHEN o.order_status = 'Returned' THEN 1 ELSE 0 END)
          / COUNT(*), 2) AS return_rate_pct
FROM orders AS o
INNER JOIN products AS p
    ON o.product_id = p.product_id
WHERE o.order_status IN ('Delivered', 'Returned')
GROUP BY p.category
ORDER BY return_rate_pct DESC;

-- Q5: How many customers have never placed an order?
SELECT COUNT(*) AS customers_without_orders
FROM customers AS c
LEFT JOIN orders AS o
    ON c.customer_id = o.customer_id
WHERE o.order_id IS NULL;

-- Q6: Which cities have a COD RTO rate above 15%?
SELECT
    ship_city,
    COUNT(*) AS cod_orders,
    ROUND(100 * SUM(CASE WHEN order_status = 'RTO' THEN 1 ELSE 0 END)
          / COUNT(*), 2) AS rto_rate_pct
FROM orders
WHERE payment_mode = 'COD'
  AND order_status IN ('Delivered', 'Returned', 'RTO')
GROUP BY ship_city
HAVING rto_rate_pct > 15
ORDER BY rto_rate_pct DESC;

-- Q7: Which cities are above the overall COD RTO rate?
SELECT
    ship_city,
    COUNT(*) AS cod_orders,
    ROUND(100 * SUM(CASE WHEN order_status = 'RTO' THEN 1 ELSE 0 END)
          / COUNT(*), 2) AS rto_rate_pct
FROM orders
WHERE payment_mode = 'COD'
  AND order_status IN ('Delivered', 'Returned', 'RTO')
GROUP BY ship_city
HAVING rto_rate_pct > (
    SELECT ROUND(100 * SUM(CASE WHEN order_status = 'RTO' THEN 1 ELSE 0 END)
                 / COUNT(*), 2)
    FROM orders
    WHERE payment_mode = 'COD'
      AND order_status IN ('Delivered', 'Returned', 'RTO')
)
ORDER BY rto_rate_pct DESC;

-- Q8: How far above the overall COD RTO rate is each risky city?
WITH cod AS (
    SELECT
        ship_city,
        CASE WHEN order_status = 'RTO' THEN 1 ELSE 0 END AS is_rto
    FROM orders
    WHERE payment_mode = 'COD'
      AND order_status IN ('Delivered', 'Returned', 'RTO')
),
city_rates AS (
    SELECT
        ship_city,
        COUNT(*) AS cod_orders,
        ROUND(100 * AVG(is_rto), 2) AS rto_rate_pct
    FROM cod
    GROUP BY ship_city
),
overall AS (
    SELECT ROUND(100 * AVG(is_rto), 2) AS overall_rate_pct
    FROM cod
)
SELECT
    c.ship_city,
    c.cod_orders,
    c.rto_rate_pct,
    o.overall_rate_pct,
    ROUND(c.rto_rate_pct - o.overall_rate_pct, 2) AS gap_points
FROM city_rates AS c
CROSS JOIN overall AS o
WHERE c.rto_rate_pct > o.overall_rate_pct
ORDER BY gap_points DESC;

-- Q9: How did the RTO rate change from the previous month?
WITH monthly AS (
    SELECT
        DATE_FORMAT(order_date, '%Y-%m') AS order_month,
        COUNT(*) AS shipped_orders,
        ROUND(100 * SUM(CASE WHEN order_status = 'RTO' THEN 1 ELSE 0 END)
              / COUNT(*), 2) AS rto_rate_pct
    FROM orders
    WHERE order_status IN ('Delivered', 'Returned', 'RTO')
    GROUP BY order_month
)
SELECT
    order_month,
    shipped_orders,
    rto_rate_pct,
    LAG(rto_rate_pct) OVER (ORDER BY order_month) AS previous_rate_pct,
    ROUND(rto_rate_pct - LAG(rto_rate_pct) OVER (ORDER BY order_month), 2)
        AS change_points
FROM monthly
ORDER BY order_month;

-- Q10: Rank couriers by COD RTO rate within each city tier
WITH cod AS (
    SELECT
        CASE
            WHEN ship_city IN ('Alwar', 'Gorakhpur', 'Muzaffarpur') THEN 'Tier 3'
            WHEN ship_city IN ('Jaipur', 'Lucknow', 'Indore', 'Patna', 'Surat') THEN 'Tier 2'
            ELSE 'Tier 1'
        END AS city_tier,
        courier_partner,
        CASE WHEN order_status = 'RTO' THEN 1 ELSE 0 END AS is_rto
    FROM orders
    WHERE payment_mode = 'COD'
      AND order_status IN ('Delivered', 'Returned', 'RTO')
      AND courier_partner <> 'Unknown'
),
courier_rates AS (
    SELECT
        city_tier,
        courier_partner,
        COUNT(*) AS cod_orders,
        ROUND(100 * AVG(is_rto), 2) AS rto_rate_pct
    FROM cod
    GROUP BY city_tier, courier_partner
)
SELECT
    city_tier,
    courier_partner,
    cod_orders,
    rto_rate_pct,
    RANK() OVER (PARTITION BY city_tier ORDER BY rto_rate_pct DESC) AS risk_rank
FROM courier_rates
ORDER BY city_tier, risk_rank;