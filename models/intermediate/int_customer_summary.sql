WITH customer_metrics AS (
    SELECT
        customer_id,
        COUNT(DISTINCT CASE  WHEN payment_status = 'success' THEN order_id END) AS total_orders,
        SUM(CASE WHEN payment_status = 'success' THEN net_amount ELSE 0 END) AS total_net_revenue,
        MAX(CASE WHEN payment_status = 'success' THEN order_date END) AS last_order_date
    FROM {{ref('int_orders_enriched')}}
    GROUP BY customer_id
),

customer_details AS (
    SELECT customer_id, customer_name, email, phone, customer_tier, city, country_code
    FROM {{ref('int_orders_enriched')}}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY order_date DESC, occurred_at DESC) = 1
),

combined AS (
    SELECT 
        d.customer_id, d.customer_name, d.email, d.phone, d.customer_tier, d.city, d.country_code, m.total_orders, m.total_net_revenue,
        ROUND(m.total_net_revenue/NULLIF(m.total_orders, 0),2) AS avg_order_value,
        DATEDIFF('day', m.last_order_date, CURRENT_DATE()) AS days_since_last_order
    FROM customer_details d
    JOIN customer_metrics m ON d.customer_id=m.customer_id
)

SELECT 
    *,
    CASE
        WHEN total_orders >= 10 THEN 'Platinum'
        WHEN total_orders >= 5 THEN 'Gold'
        WHEN total_orders >= 2 THEN 'Silver'
        ELSE 'Bronze'
    END AS customer_segment
FROM combined