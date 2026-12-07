WITH product_metrics AS (
    SELECT
        product_id, product_name, category, sub_category, brand, margin_pct, is_low_stock,
        SUM(CASE WHEN payment_status = 'success' THEN quantity ELSE 0 END) AS total_units_sold,
        SUM(CASE WHEN payment_status = 'success' THEN net_amount ELSE 0 END) AS total_net_revenue,
        AVG(CASE WHEN payment_status = 'success' THEN discount_pct END) AS avg_discount_pct
    FROM {{ref('fct_orders')}}
    GROUP BY product_id, product_name, category, sub_category, brand, margin_pct, is_low_stock
),


ranked_products AS (
    SELECT
        *,
        RANK() OVER(PARTITION BY category ORDER BY total_net_revenue DESC) AS revenue_rank
    FROM product_metrics
)

SELECT r.*, p.qty_on_hand, p.reorder_level, p.warehouse_code 
FROM ranked_products r
LEFT JOIN {{ref('stg_products')}} p ON r.product_id=p.product_id
