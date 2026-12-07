{% macro clean_amount(col) %}
    CAST(
        REGEXP_REPLACE(
            TRIM(TO_VARCHAR({{col}})),
            '[$₹,[:space:]]',
            ''
        )
        AS DECIMAL(12,2)
    )
{% endmacro %}