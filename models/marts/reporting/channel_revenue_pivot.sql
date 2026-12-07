{{ config(materialized='table') }}

SELECT 
    customer_id,
    {{dbt_utils.pivot(
        'channel',
        ['mobile_app', 'web', 'partner_api'],
        agg='sum',
        then_value='net_amount',
        else_value=0
    ) }}
FROM {{ref('fct_orders')}}
WHERE payment_status = 'success'
GROUP BY customer_id