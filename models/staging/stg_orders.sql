{{
    config(
        materialized='incremental',
        unique_key='event_id',
        incremental_strategy='merge'
    )
}}

WITH source_data AS (
    SELECT DATA, _LOADED_AT, _SOURCE,
        TRIM(DATA:event_id::STRING) AS event_id,
        ROW_NUMBER() OVER (PARTITION BY TRIM(DATA:event_id::STRING) ORDER BY _LOADED_AT DESC) AS rn
    FROM {{ source('raw_streamcart', 'raw_orders') }}
    -- {% if var('lookback_days', none) is not none %}
    --     WHERE _LOADED_AT >= DATEADD('day', -{{var('lookback_days')}}, CURRENT_TIMESTAMP())
    -- {% endif %}
    {% if is_incremental() %}
    WHERE _LOADED_AT > (SELECT MAX(_LOADED_AT) FROM {{ this }})
    {% endif %}
),

deduplicated AS (
    SELECT * FROM source_data WHERE rn = 1
),

filtered_orders AS (
    SELECT * FROM deduplicated
    WHERE LOWER(TRIM(DATA:metadata:is_test_event::STRING)) != 'true' 
        OR DATA:metadata:is_test_event IS NULL
),

extracted AS (
    SELECT
        event_id,
        LOWER(TRIM(DATA:event_type::STRING)) AS event_type,
        COALESCE(
            TRY_TO_TIMESTAMP_NTZ(
                DATA:occurred_at::STRING,
                'DD/MM/YYYY HH24:MI:SS'
            ),
            TRY_TO_TIMESTAMP_NTZ(
                DATA:occurred_at::STRING,
                'YYYY-MM-DD HH24:MI:SS'
            )
        ) AS occurred_at,
        TRIM(DATA:customer.id::STRING) AS customer_id,

        {% if target.name=='prod' %}
            INITCAP(TRIM(DATA:customer.name::STRING)) AS customer_name,
            LOWER(TRIM(DATA:customer.email::STRING)) AS email,
        {% else %}
            'Customer_' || TRIM(DATA:customer.id::STRING) AS customer_name,
            MD5(LOWER(TRIM(DATA:customer.email::STRING))) AS email,
        {% endif %}


        RIGHT(REGEXP_REPLACE(DATA:customer.phone::STRING, '[^0-9]',''), 10) AS phone,
        COALESCE(INITCAP(LOWER(TRIM(DATA:customer.tier::STRING))), 'Standard') AS customer_tier,
        INITCAP(LOWER(TRIM(DATA:customer.address.city::STRING))) AS city,
        UPPER(TRIM(DATA:customer.address.country::STRING)) AS country_code,
        TRIM(DATA:order.order_id::STRING) AS order_id,
        LOWER(REPLACE(TRIM(DATA:order.channel::STRING), ' ', '_')) AS channel,
        {{parse_date_flexible('DATA:order.placed_at::STRING','DD/MM/YYYY', 'YYYY-MM-DD')}} AS order_date,
        UPPER(TRIM(DATA:order.currency::STRING)) AS currency_code,
        {{clean_amount('DATA:order.total_amount::STRING')}} AS order_total,
        DATA:order.items AS items_array,
        LOWER(REPLACE(TRIM(DATA:order.payment.method::STRING),' ', '_')) AS payment_method,
        LOWER(TRIM(DATA:order.payment.status::STRING)) AS payment_status
    FROM filtered_orders
),

flattened_orders AS (
    SELECT 
        e.event_id, e.event_type, e.occurred_at, e.customer_id, e.customer_name, e.email, e.phone, e.customer_tier, e.city, e.       country_code, e.order_id, e.channel, e.order_date, e.currency_code, e.order_total, 
        TRIM(item.value:product_id::STRING) AS product_id,
        TRY_TO_NUMBER(NULLIF(TRIM(item.value:qty::STRING), '0')) AS quantity,
        {{clean_amount('item.value:unit_price::STRING')}} AS unit_price,
        CASE
            WHEN TRY_TO_DOUBLE(item.value:discount_pct::STRING) > 60 THEN NULL
            ELSE TRY_TO_DOUBLE(item.value:discount_pct::STRING)
        END AS discount_pct,
        e.payment_method,
        e.payment_status
    FROM extracted e,
    LATERAL FLATTEN(INPUT => e.items_array) item
),

gross_amount AS (
    SELECT *, 
        quantity*unit_price AS gross_amount 
    FROM flattened_orders
),

final AS (
    SELECT *,
        {{safe_net_amount('gross_amount', 'discount_pct')}} AS net_amount
    FROM gross_amount
)

SELECT * FROM final