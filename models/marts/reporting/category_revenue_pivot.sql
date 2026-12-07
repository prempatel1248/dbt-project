{% set categories = ['Electronics', 'Apparel', 'Home Goods'] %}

SELECT 
    o.customer_id,
    {% for cat in categories %}
        SUM(
            CASE
                WHEN p.category = '{{cat}}' THEN o.net_amount
                ELSE 0
            END
        ) AS {{cat | lower | replace(' ', '_')}}_revenue
        {% if not loop.last %},{% endif %}
    {% endfor %}
FROM {{ ref('stg_orders') }} o
LEFT JOIN {{ ref('stg_products') }} p ON o.product_id=p.product_id
GROUP BY o.customer_id