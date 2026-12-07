{% macro standard_boolean(col) %}
    CASE 
        WHEN LOWER(TRIM(TO_VARCHAR({{col}}))) IN ('true', '1', 'yes', 'y') THEN TRUE
        ELSE FALSE
    END
{% endmacro %}