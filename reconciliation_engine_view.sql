DROP VIEW IF EXISTS v_erp_wms_reconciliation;

CREATE VIEW v_erp_wms_reconciliation AS
SELECT 
    COALESCE(e.sku, w.sku, i.sku) AS sku,
    e.item_description,
    e.category,
    i.vendor_name,
    
    -- Quantities
    COALESCE(e.erp_expected_qty, 0) AS erp_qty,
    COALESCE(w.wms_counted_qty, 0) AS wms_qty,
    COALESCE(i.invoiced_qty, 0) AS invoiced_qty,
    
    -- Quantity Variances
    (COALESCE(w.wms_counted_qty, 0) - COALESCE(e.erp_expected_qty, 0)) AS qty_variance_wms_vs_erp,
    
    -- Pricing
    COALESCE(e.standard_cost_usd, 0) AS standard_cost_usd,
    COALESCE(i.invoiced_unit_price_usd, 0) AS invoiced_unit_price_usd,
    
    -- Financial Valuations
    (COALESCE(e.erp_expected_qty, 0) * COALESCE(e.standard_cost_usd, 0)) AS total_erp_valuation_usd,
    (COALESCE(w.wms_counted_qty, 0) * COALESCE(e.standard_cost_usd, 0)) AS total_actual_wms_valuation_usd,
    (COALESCE(i.invoiced_qty, 0) * COALESCE(i.invoiced_unit_price_usd, 0)) AS total_invoiced_cost_usd,
    
    -- Purchase Price Variance (PPV) Calculation
    ((COALESCE(i.invoiced_unit_price_usd, 0) - COALESCE(e.standard_cost_usd, 0)) * COALESCE(i.invoiced_qty, 0)) AS purchase_price_variance_usd,
    
    -- PPV Percentage
    CASE 
        WHEN COALESCE(e.standard_cost_usd, 0) > 0 
        THEN ((COALESCE(i.invoiced_unit_price_usd, 0) - COALESCE(e.standard_cost_usd, 0)) / e.standard_cost_usd) * 100.0
        ELSE 0.0 
    END AS price_variance_pct,
    
    -- Operational Exception Flags
    CASE 
        WHEN COALESCE(w.wms_counted_qty, 0) = 0 AND COALESCE(i.invoiced_qty, 0) > 0 THEN 'CRITICAL: Invoiced But Zero WMS Receipt'
        WHEN COALESCE(w.wms_counted_qty, 0) < COALESCE(e.erp_expected_qty, 0) THEN 'WARNING: Physical Shrinkage Discrepancy'
        WHEN COALESCE(i.invoiced_unit_price_usd, 0) > COALESCE(e.standard_cost_usd, 0) THEN 'WARNING: Unfavorable PPV'
        WHEN COALESCE(i.invoiced_unit_price_usd, 0) < COALESCE(e.standard_cost_usd, 0) THEN 'NOTICE: Favorable PPV'
        ELSE 'OK: Reconciled'
    END AS reconciliation_status

FROM erp_standard_costs e
FULL OUTER JOIN wms_inventory_counts w ON e.sku = w.sku
FULL OUTER JOIN ap_supplier_invoices i ON e.sku = i.sku;