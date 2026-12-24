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

-- Q11: Top 3 most returned products in each category
WITH product_returns AS (
    SELECT
        p.category,
        p.product_id,
        p.product_name,
        COUNT(*) AS reached_orders,
        SUM(CASE WHEN o.order_status = 'Returned' THEN 1 ELSE 0 END) AS returned_orders
    FROM orders AS o
    INNER JOIN products AS p
        ON o.product_id = p.product_id
    WHERE o.order_status IN ('Delivered', 'Returned')
    GROUP BY p.category, p.product_id, p.product_name
),
ranked AS (
    SELECT
        category,
        product_id,
        product_name,
        reached_orders,
        returned_orders,
        ROUND(100 * returned_orders / reached_orders, 2) AS return_rate_pct,
        ROW_NUMBER() OVER (
            PARTITION BY category
            ORDER BY returned_orders DESC, product_id
        ) AS row_num
    FROM product_returns
)
SELECT *
FROM ranked
WHERE row_num <= 3
ORDER BY category, row_num;

-- Q12: What is the running total of RTO shipping loss by month?
WITH monthly_loss AS (
    SELECT
        DATE_FORMAT(order_date, '%Y-%m') AS order_month,
        SUM(forward_shipping_cost + return_shipping_cost) AS shipping_loss
    FROM orders
    WHERE order_status = 'RTO'
    GROUP BY order_month
)
SELECT
    order_month,
    shipping_loss,
    SUM(shipping_loss) OVER (ORDER BY order_month) AS running_loss
FROM monthly_loss
ORDER BY order_month;

-- Q13: What is the gross profit after shipping for each category?
SELECT
    p.category,
    ROUND(SUM(CASE WHEN o.order_status = 'Delivered'
                   THEN o.order_value ELSE 0 END), 2) AS delivered_revenue,
    ROUND(SUM(CASE WHEN o.order_status = 'Delivered'
                   THEN o.quantity * p.cost_price ELSE 0 END), 2) AS product_cost,
    ROUND(SUM(COALESCE(o.forward_shipping_cost, 0)
              + o.return_shipping_cost), 2) AS shipping_cost,
    ROUND(SUM(CASE WHEN o.order_status = 'Delivered'
                   THEN o.order_value - o.quantity * p.cost_price ELSE 0 END)
          - SUM(COALESCE(o.forward_shipping_cost, 0)
                + o.return_shipping_cost), 2) AS profit_after_shipping
FROM orders AS o
INNER JOIN products AS p
    ON o.product_id = p.product_id
WHERE o.order_status IN ('Delivered', 'Returned', 'RTO')
GROUP BY p.category
ORDER BY profit_after_shipping DESC;

-- Q14: What is the on-time delivery percentage of each courier?
SELECT
    courier_partner,
    COUNT(*) AS delivered_parcels,
    ROUND(AVG(DATEDIFF(delivery_date, order_date)), 2) AS avg_delivery_days,
    ROUND(AVG(promised_delivery_days), 2) AS avg_promised_days,
    ROUND(100 * AVG(CASE WHEN DATEDIFF(delivery_date, order_date)
                              <= promised_delivery_days
                         THEN 1 ELSE 0 END), 2) AS on_time_pct
FROM orders
WHERE order_status IN ('Delivered', 'Returned')
  AND delivery_date IS NOT NULL
GROUP BY courier_partner
ORDER BY on_time_pct DESC;

-- Q15: Is RTO rate higher for customers with an earlier RTO?
-- Assumption: an order's result is known 15 days after it is placed.
WITH history AS (
    SELECT
        order_id,
        order_status,
        COALESCE(SUM(order_status = 'RTO') OVER (
            PARTITION BY customer_id
            ORDER BY order_date
            RANGE BETWEEN UNBOUNDED PRECEDING
                      AND INTERVAL 15 DAY PRECEDING
        ), 0) AS past_rto
    FROM orders
)
SELECT
    CASE WHEN past_rto = 0 THEN 'No earlier RTO'
         ELSE 'Had earlier RTO' END AS customer_history,
    COUNT(*) AS shipped_orders,
    ROUND(100 * AVG(order_status = 'RTO'), 2) AS rto_rate_pct
FROM history
WHERE order_status IN ('Delivered', 'Returned', 'RTO')
GROUP BY customer_history;

-- Q16: Who are the top 10 customers by delivered revenue?
WITH customer_revenue AS (
    SELECT
        customer_id,
        COUNT(*) AS delivered_orders,
        SUM(order_value) AS delivered_revenue
    FROM orders
    WHERE order_status = 'Delivered'
    GROUP BY customer_id
),
ranked AS (
    SELECT
        customer_id,
        delivered_orders,
        delivered_revenue,
        DENSE_RANK() OVER (ORDER BY delivered_revenue DESC) AS revenue_rank
    FROM customer_revenue
)
SELECT *
FROM ranked
WHERE revenue_rank <= 10
ORDER BY revenue_rank;

-- Q17: What is the RTO rate in each order value band?
SELECT
    CASE
        WHEN order_value IS NULL THEN 'Unknown'
        WHEN order_value < 1000 THEN '1. Below 1000'
        WHEN order_value < 2500 THEN '2. 1000 to 2499'
        WHEN order_value < 5000 THEN '3. 2500 to 4999'
        ELSE '4. 5000 and above'
    END AS value_band,
    COUNT(*) AS shipped_orders,
    SUM(order_status = 'RTO') AS rto_orders,
    ROUND(100 * AVG(order_status = 'RTO'), 2) AS rto_rate_pct
FROM orders
WHERE order_status IN ('Delivered', 'Returned', 'RTO')
GROUP BY value_band
ORDER BY value_band;

-- Q18: How many 2025 customers did not order again in 2026?
SELECT COUNT(DISTINCT o.customer_id) AS inactive_customers
FROM orders AS o
WHERE o.order_status = 'Delivered'
  AND o.order_date >= '2025-01-01'
  AND o.order_date <  '2026-01-01'
  AND NOT EXISTS (
      SELECT 1
      FROM orders AS n
      WHERE n.customer_id = o.customer_id
        AND n.order_date >= '2026-01-01'
  );
  
  -- Q19: Compare January to October of 2025 and 2026
SELECT
    YEAR(order_date) AS order_year,
    COUNT(*) AS shipped_orders,
    ROUND(SUM(CASE WHEN order_status = 'Delivered'
                   THEN order_value ELSE 0 END), 2) AS delivered_revenue,
    ROUND(100 * AVG(order_status = 'RTO'), 2) AS rto_rate_pct
FROM orders
WHERE order_status IN ('Delivered', 'Returned', 'RTO')
  AND MONTH(order_date) BETWEEN 1 AND 10
GROUP BY order_year
ORDER BY order_year;

-- Q20: Create a reusable view and check the RTO rate by sales channel
CREATE OR REPLACE VIEW vw_shipped_orders AS
SELECT
    order_id, order_date, customer_id, product_id,
    payment_mode, sales_channel, ship_city, courier_partner, order_value,
    CASE WHEN order_status = 'RTO' THEN 1 ELSE 0 END AS is_rto
FROM orders
WHERE order_status IN ('Delivered', 'Returned', 'RTO');

SELECT
    sales_channel,
    COUNT(*) AS shipped_orders,
    ROUND(100 * AVG(is_rto), 2) AS rto_rate_pct
FROM vw_shipped_orders
GROUP BY sales_channel
ORDER BY rto_rate_pct DESC;

-- Q21: What is the RTO rate by age group, and how many products did each group buy?
SELECT
    CASE
        WHEN c.age IS NULL THEN 'Unknown'
        WHEN c.age < 25 THEN '18-24'
        WHEN c.age < 35 THEN '25-34'
        WHEN c.age < 45 THEN '35-44'
        ELSE '45+'
    END AS age_group,
    COUNT(*) AS shipped_orders,
    COUNT(DISTINCT p.product_id) AS different_products,
    ROUND(100 * AVG(v.is_rto), 2) AS rto_rate_pct
FROM vw_shipped_orders AS v
INNER JOIN customers AS c
    ON v.customer_id = c.customer_id
INNER JOIN products AS p
    ON v.product_id = p.product_id
GROUP BY age_group
ORDER BY age_group;

-- Q22: What share of delivered revenue comes from each 20% group of customers?
WITH customer_revenue AS (
    SELECT customer_id, SUM(order_value) AS revenue
    FROM orders
    WHERE order_status = 'Delivered'
    GROUP BY customer_id
),
grouped AS (
    SELECT
        customer_id,
        revenue,
        NTILE(5) OVER (ORDER BY revenue DESC, customer_id) AS customer_group
    FROM customer_revenue
)
SELECT
    customer_group,
    COUNT(*) AS customers,
    ROUND(SUM(revenue), 2) AS total_revenue,
    ROUND(100 * SUM(revenue) / SUM(SUM(revenue)) OVER (), 2) AS revenue_share_pct
FROM grouped
GROUP BY customer_group
ORDER BY customer_group;

-- Q23: How many days pass between a customer's delivered orders?
WITH gaps AS (
    SELECT
        customer_id,
        DATEDIFF(
            order_date,
            LAG(order_date) OVER (
                PARTITION BY customer_id
                ORDER BY order_date, order_id
            )
        ) AS days_gap
    FROM orders
    WHERE order_status = 'Delivered'
)
SELECT
    COUNT(*) AS repeat_purchases,
    ROUND(AVG(days_gap), 1) AS avg_days_gap,
    ROUND(100 * AVG(days_gap <= 30), 2) AS within_30_days_pct,
    ROUND(100 * AVG(days_gap <= 90), 2) AS within_90_days_pct
FROM gaps
WHERE days_gap IS NOT NULL;

-- Q24: What is the 3-month moving average of the RTO rate?
WITH monthly AS (
    SELECT
        DATE_FORMAT(order_date, '%Y-%m') AS order_month,
        ROUND(100 * AVG(is_rto), 2) AS rto_rate_pct
    FROM vw_shipped_orders
    GROUP BY order_month
)
SELECT
    order_month,
    rto_rate_pct,
    ROUND(AVG(rto_rate_pct) OVER (
        ORDER BY order_month
        ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
    ), 2) AS moving_avg_3m
FROM monthly
ORDER BY order_month;

-- Q25: Data quality report for the orders table
SELECT
    COUNT(*) AS total_orders,
    COUNT(*) - COUNT(DISTINCT order_id) AS duplicate_ids,
    SUM(quantity IS NULL) AS missing_quantity,
    SUM(discount_pct IS NULL) AS missing_discount,
    SUM(pincode IS NULL) AS missing_pincode,
    SUM(courier_partner = 'Unknown') AS unknown_courier,
    SUM(forward_shipping_cost IS NULL) AS missing_forward_cost,
    SUM(delivery_date_invalid) AS flagged_delivery_dates,
    SUM(delivery_date < order_date) AS delivery_before_order
FROM orders;