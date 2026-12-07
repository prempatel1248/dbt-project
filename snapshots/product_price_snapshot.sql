{% snapshot product_price_snapshot %}

{{
    config(
        target_schema='snapshots',
        unique_key='product_id',
        strategy='check',
        check_cols=['list_price', 'is_available']
    )
}}

WITH parsed_products AS (
    SELECT TRY_PARSE_JSON(TO_VARCHAR(DATA), 'd') AS product_data, _LOADED_AT
    FROM {{ source('raw_streamcart', 'raw_products') }}
),

cleaned_products AS (
    SELECT
        product_data:product_id::STRING AS product_id,
        TRY_TO_DECIMAL(REGEXP_REPLACE(product_data:list_price::STRING,'[$₹,[:space:]]',''),12,2) AS list_price,
        CASE
            WHEN LOWER(product_data:is_available::STRING) IN ('true', '1', 'yes', 'y') THEN TRUE
            ELSE FALSE
        END AS is_available,
        _LOADED_AT
    FROM parsed_products
    WHERE product_data:product_id IS NOT NULL
)

SELECT product_id, list_price, is_available
FROM cleaned_products
QUALIFY ROW_NUMBER() OVER (PARTITION BY product_id ORDER BY _LOADED_AT DESC) = 1

{% endsnapshot %}