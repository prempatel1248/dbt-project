WITH channel_metrics AS (
    SELECT 
        order_date, channel,
        COUNT(DISTINCT order_id) AS total_orders,
        COUNT(DISTINCT CASE WHEN payment_status='success' THEN order_id END) AS successful_orders,
        COUNT(DISTINCT CASE WHEN payment_status='cancelled' THEN order_id END) AS cancelled_orders,
        SUM(CASE WHEN payment_status = 'success' THEN gross_amount ELSE 0 END) AS total_gross_revenue,
        SUM(CASE WHEN payment_status = 'success' THEN net_amount ELSE 0 END) AS total_net_revenue
    FROM {{ref('fct_orders')}}
    GROUP BY order_date, channel
),

payment_methods AS (
    SELECT
        order_date, channel, payment_method, COUNT(*) AS method_count,
        ROW_NUMBER() OVER (PARTITION BY order_date, channel ORDER BY COUNT(*) DESC, payment_method) AS method_rank
    FROM {{ref('fct_orders')}}
    GROUP BY order_date, channel, payment_method
)

SELECT 
    c.order_date, c.channel, c.total_orders, c.successful_orders, c.cancelled_orders,
    ROUND(c.successful_orders*100.0/NULLIF(c.total_orders, 0),2) AS success_rate_pct,
    c.total_gross_revenue,
    c.total_net_revenue,
    ROUND(c.total_net_revenue/NULLIF(c.successful_orders,0),2) AS avg_order_value,
    p.payment_method AS most_used_payment_method
FROM channel_metrics c
LEFT JOIN payment_methods p ON c.order_date=p.order_date AND c.channel=p.channel AND p.method_rank=1