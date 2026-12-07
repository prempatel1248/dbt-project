WITH monthly_metrics AS (
    SELECT 
        YEAR(order_date) AS order_year,
        MONTH(order_date) AS order_month,
        COUNT(DISTINCT order_id) AS total_orders,
        SUM(gross_amount) AS total_gross_revenue,
        SUM(net_amount) AS total_net_revenue,
        SUM(gross_amount - net_amount) AS total_discount_given,
        AVG(discount_pct) AS avg_discount_pct
    FROM {{ref('fct_orders')}}
    WHERE payment_status = 'success'
    GROUP BY YEAR(order_date), MONTH(order_date)
),

category_revenue AS (
    SELECT
        YEAR(order_date) AS order_year,
        MONTH(order_date) AS order_month,
        category,
        SUM(net_amount) AS category_net_revenue,
        ROW_NUMBER() OVER (
            PARTITION BY YEAR(order_date), MONTH(order_date) ORDER BY SUM(net_amount) DESC, category
        ) AS category_rank
    FROM {{ ref('fct_orders') }}
    WHERE payment_status = 'success'
    GROUP BY YEAR(order_date), MONTH(order_date), category
),

channel_orders AS (
    SELECT
        YEAR(order_date) AS order_year,
        MONTH(order_date) AS order_month,
        channel,
        COUNT(DISTINCT order_id) AS channel_order_count,
        ROW_NUMBER() OVER (PARTITION BY YEAR(order_date), MONTH(order_date) ORDER BY COUNT(DISTINCT order_id) DESC, channel) AS channel_rank
    FROM {{ref('fct_orders')}}
    WHERE payment_status = 'success'
    GROUP BY YEAR(order_date), MONTH(order_date), channel
)

SELECT m.*, c.category AS top_category, ch.channel AS top_channel
FROM monthly_metrics m
LEFT JOIN category_revenue c ON m.order_year = c.order_year AND m.order_month = c.order_month AND c.category_rank = 1
LEFT JOIN channel_orders ch ON m.order_year = ch.order_year AND m.order_month = ch.order_month AND ch.channel_rank = 1