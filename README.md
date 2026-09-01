# Enterprise Inventory & PPV Reconciliation Engine

![Dashboard Preview](dashboard_preview.png)

## Executive Summary
This project delivers a cross-system data reconciliation engine and operational audit dashboard designed to resolve inventory count discrepancies and cost variances across disparate enterprise software systems. By uniting ERP ledger master data, physical Warehouse Management System (WMS) receiving logs, and Accounts Payable (AP) supplier invoices, this model automatically surfaces 3-way match failures, physical shrinkage, and Purchase Price Variances (PPV).

##Problem

Enterprise manufacturing and supply chain environments struggled to track financial exposure caused by purchase price variances (PPV), inventory count mismatches, and unbilled freight SLA penalties. Disjointed data across ERP, WMS, and finance systems made 3-way matching slow and prone to undetected margin leaks across high-volume suppliers.

##Impact

Engineered an automated 3-way matching logic pipeline capable of processing multi-line purchase order mismatches. Successfully proved automated detection of price variances and unlinked freight credits, eliminating manual spreadsheet audit steps in simulated production scenarios.

## Project Files & Documentation
* 📄 **[View Reconciliation Dashboard (PDF)](dashboard_preview.pdf)** — High-resolution static report preview.
* 📊 **[Download Power BI Dashboard (.pbix)](enterprise_reconciliation_dashboard.pbix)** — Interactive data model and DAX exception rules.
* 🗄️ **[SQL Reconciliation Engine Script (.sql)](reconciliation_engine_view.sql)** — PostgreSQL view and `FULL OUTER JOIN` logic.
* 📁 **[Mock Data Directory](Mock_data/)** — Raw ERP, WMS, and AP source CSVs.

## Core Operational Problem
Enterprise organizations frequently operate with siloed software systems:
- **ERP System:** Maintains expected purchase order quantities and baseline standard costs.
- **WMS System:** Captures actual physical receiving counts at the loading dock.
- **AP Ledger:** Records supplier invoices submitted for payment.

Discrepancies across these systems result in ghost receipts, unrecorded shrinkage, and margin erosion due to unvetted supplier price increases.

## Tech Stack & Architecture
* **Database Engine:** PostgreSQL
* **Query & Data Transformation:** SQL (`FULL OUTER JOIN`, `COALESCE`, `CASE` exception flagging, ratio calculations)
* **Visual Analytics & UI:** Power BI, DAX, Dynamic Conditional Formatting Rules
* **Workflow Modeling:** Mermaid.js Process Diagrams & SOP Documentation

---

## Technical Implementation & SQL Architecture

The underlying database engine relies on a unified SQL View (`v_erp_wms_reconciliation`) utilizing `FULL OUTER JOIN` logic to catch orphans across systems without losing line items.

```sql
CREATE OR REPLACE VIEW v_erp_wms_reconciliation AS
SELECT 
    COALESCE(e.sku, w.sku, i.sku) AS sku,
    e.item_description,
    e.category,
    i.vendor_name,
    
    -- Quantities & Variances
    COALESCE(e.erp_expected_qty, 0) AS erp_qty,
    COALESCE(w.wms_counted_qty, 0) AS wms_qty,
    COALESCE(i.invoiced_qty, 0) AS invoiced_qty,
    (COALESCE(w.wms_counted_qty, 0) - COALESCE(e.erp_expected_qty, 0)) AS qty_variance_wms_vs_erp,
    
    -- Pricing & Financial Valuations
    COALESCE(e.standard_cost_usd, 0) AS standard_cost_usd,
    COALESCE(i.invoiced_unit_price_usd, 0) AS invoiced_unit_price_usd,
    (COALESCE(e.erp_expected_qty, 0) * COALESCE(e.standard_cost_usd, 0)) AS total_erp_valuation_usd,
    (COALESCE(w.wms_counted_qty, 0) * COALESCE(e.standard_cost_usd, 0)) AS total_actual_wms_valuation_usd,
    
    -- Purchase Price Variance (PPV)
    ((COALESCE(i.invoiced_unit_price_usd, 0) - COALESCE(e.standard_cost_usd, 0)) * COALESCE(i.invoiced_qty, 0)) AS purchase_price_variance_usd,
    
    -- Operational Exception Rules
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
```
## Process Mapping & Operational SOP
### 3-Way Match & Reconciliation Workflow
```mermaid
graph TD
    A[ERP Purchase Order Issued] --> B[Physical Delivery Received at WMS Dock]
    B --> C{WMS Physical Count Match ERP?}
    C -- Matched --> D[Update Inventory On-Hand Ledger]
    C -- Quantity Mismatch --> E[Flag Inventory Shrinkage / Receiving Discrepancy]
    
    D --> F[AP Supplier Invoice Received]
    F --> G{3-Way Match Audit: PO vs WMS vs Invoice}
    G -- Matched --> H[Approve Invoice for Payment]
    G -- Unit Price > Std Cost --> I[Flag Unfavorable PPV Exception]
    G -- Zero WMS Receipt Count --> J[Hold Invoice & Escalate to Procurement]
```
### Standard Operating Procedure (SOP-FIN-042: Exception Resolution Protocol)

| Exception Status | Primary Risk | Responsible Party | Immediate Action Protocol |
| :--- | :--- | :--- | :--- |
| **`CRITICAL`** <br>*(Zero WMS Receipt)* | Financial Leakage / Overpayment | Accounts Payable & Receiving Lead | Accounts Payable immediately places an automated hold on the invoice. Receiving Lead must audit physical dock receiving logs within 12 hours to verify if stock arrived without being scanned. |
| **`WARNING`** <br>*(Physical Shrinkage)* | Inventory Distortion | Warehouse Supervisor | Conduct a physical cycle count within 24 hours. If stock is unlocated, log an inventory adjustment write-off against shrinkage cost centers. |
| **`WARNING`** <br>*(Unfavorable PPV)* | Margin Erosion | Procurement Agent | Review supplier master contract terms. If the price increase was unauthorized, issue a formal vendor dispute and request a revised credit memo. |
| **`NOTICE`** <br>*(Favorable PPV)* | Cost Savings / Audit Check | Purchasing Analyst | Verify if price drop is due to temporary promotional tiering or permanent standard cost updates. |
