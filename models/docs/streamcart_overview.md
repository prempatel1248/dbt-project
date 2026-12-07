
{% docs streamcart_pipeline %}

# StreamCart dbt Pipeline

The StreamCart dbt project transforms raw e-commerce data into clean, reliable analytics models.

## Layers

### 1. Staging
Cleans raw orders and product data, standardises values, handles duplicates and prepares structured records.

### 2. Intermediate
Combines order and product information and calculates customer-level metrics.

### 3. Marts
Provides business-ready models for customer analysis, order reporting, product performance, revenue and sales-channel analysis.

## Owner

Data Engineering

{% enddocs %}
