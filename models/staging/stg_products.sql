
{{ config(materialized='view') }}

WITH source_data AS (
    SELECT {{ dbt_utils.star(
        from=source('raw_streamcart', 'raw_products'),
        except=['_LOADED_AT', '_SOURCE']
    )}},
    _LOADED_AT
    FROM {{ source('raw_streamcart', 'raw_products') }}
),

extracted AS (
    SELECT
        TRIM(data:product_id::STRING) AS product_id,
        data,
        _LOADED_AT,
        ROW_NUMBER() OVER (PARTITION BY TRIM(data:product_id::STRING) ORDER BY _LOADED_AT DESC) AS rn
    FROM source_data
    WHERE data IS NOT NULL
),

deduplicated AS (
    SELECT * FROM extracted WHERE rn = 1
),

tags_aggregated AS (
    SELECT
        d.product_id,
        LISTAGG(tag.value::STRING,',') WITHIN GROUP (ORDER BY tag.index) AS tags
    FROM deduplicated d,
    LATERAL FLATTEN(INPUT => d.data:tags) tag
    GROUP BY d.product_id
),

cleaned AS (
    SELECT
        d.product_id,
        TRIM(d.data:name::STRING) AS product_name,
        INITCAP(LOWER(TRIM(d.data:category::STRING))) AS category,
        LOWER(TRIM(d.data:sub_category::STRING)) AS sub_category,
        INITCAP(LOWER(TRIM(d.data:brand::STRING))) AS brand,
        CASE
            WHEN UPPER(TRIM(d.data:is_available::STRING)) IN ('1', 'YES', 'TRUE') THEN TRUE
            ELSE FALSE
        END AS is_available,
        t.tags,
        TRY_TO_DOUBLE(d.data:specs:weight_kg::STRING) AS weight_kg,
        TRY_TO_NUMBER(d.data:specs:warranty_yr::STRING) AS warranty_years,
        TRY_TO_DOUBLE(d.data:pricing:cost_price::STRING) AS cost_price,
        TRY_TO_DOUBLE(d.data:pricing:list_price::STRING) AS list_price,
        TRY_TO_NUMBER(d.data:stock:qty_on_hand::STRING) AS qty_on_hand,
        TRY_TO_NUMBER(d.data:stock:reorder_lvl::STRING) AS reorder_level,
        UPPER(TRIM(d.data:stock:warehouse::STRING)) AS warehouse_code
    FROM deduplicated d
    LEFT JOIN tags_aggregated t ON d.product_id = t.product_id

),

final AS (
    SELECT
        product_id, product_name, category, sub_category, brand, is_available, tags, weight_kg, warranty_years, cost_price, list_price, qty_on_hand, reorder_level, warehouse_code,
        ROUND((list_price - cost_price)/ NULLIF(list_price, 0) * 100,2) AS margin_pct,
        CASE
            WHEN qty_on_hand <= reorder_level THEN TRUE
            ELSE FALSE
        END AS is_low_stock
    FROM cleaned
)

SELECT * FROM final