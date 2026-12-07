SELECT 
    c.customer_id, c.customer_name, c.email, c.phone, c.customer_tier, c.city, 
    c.country_code, cc.country_name, cc.region, cc.currency_default,
    total_orders, total_net_revenue, {{dbt_utils.safe_divide('total_net_revenue', 'total_orders')}} AS avg_order_value, customer_segment, days_since_last_order

FROM {{ref('int_customer_summary')}} c
LEFT JOIN {{ref('country_config')}} cc ON c.country_code=cc.country_code