{% snapshot customer_tier_snapshot %}

{{
    config(
        target_schema='snapshots',
        unique_key='customer_id',
        strategy='timestamp',
        updated_at='_loaded_at'
    )
}}

SELECT
    DATA:customer:id::STRING AS customer_id,
    DATA:customer:tier::STRING AS customer_tier,
    DATA:customer:address:city::STRING AS city,
    _LOADED_AT AS _loaded_at
FROM {{ source('raw_streamcart', 'raw_orders') }}
WHERE DATA:customer:id IS NOT NULL
QUALIFY ROW_NUMBER() OVER (PARTITION BY DATA:customer:id::STRING ORDER BY _LOADED_AT DESC) = 1

{% endsnapshot %}