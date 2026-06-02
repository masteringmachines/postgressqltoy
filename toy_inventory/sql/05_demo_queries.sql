-- =============================================================
-- Demo Queries  — run these to explore PostgreSQL features
-- =============================================================

-- ── 1. Full-text search (GIN + tsvector) ──────────────────
-- Find toys mentioning "robot" or "coding"
SELECT sku, name, margin_pct
FROM   toys
WHERE  search_vector @@ to_tsquery('english', 'robot | coding')
ORDER  BY ts_rank(search_vector, to_tsquery('english', 'robot | coding')) DESC;

-- ── 2. Fuzzy name search (pg_trgm) ────────────────────────
-- Tolerates typos: "puzzel" → finds "puzzle"
SELECT sku, name
FROM   toys
WHERE  name % 'puzzel'          -- similarity operator
ORDER  BY similarity(name, 'puzzel') DESC;

-- ── 3. JSONB containment & path query ─────────────────────
-- Toys where attributes contain a specific key-value pair
SELECT sku, name, attributes->>'material' AS material
FROM   toys
WHERE  attributes @> '{"material":"ABS plastic"}';

-- Pull a nested JSONB value
SELECT name, attributes #>> '{languages,0}' AS primary_language
FROM   toys
WHERE  attributes ? 'languages';

-- ── 4. Array operators ────────────────────────────────────
-- Toys tagged with BOTH 'educational' AND 'bestseller'
SELECT sku, name, tags
FROM   toys
WHERE  tags @> ARRAY['educational','bestseller'];

-- ── 5. Generated column (margin_pct auto-computed) ────────
SELECT sku, name, unit_cost, retail_price, margin_pct
FROM   toys
ORDER  BY margin_pct DESC;

-- ── 6. Window functions ───────────────────────────────────
-- Rank toys by margin within each age group
SELECT
    name,
    age_group,
    margin_pct,
    RANK() OVER (PARTITION BY age_group ORDER BY margin_pct DESC) AS margin_rank,
    AVG(margin_pct) OVER (PARTITION BY age_group)                 AS avg_group_margin
FROM toys
WHERE is_active = TRUE;

-- Running total of sales revenue per toy (time-ordered)
SELECT
    t.name,
    tx.tx_date::DATE,
    tx.total_amount,
    SUM(tx.total_amount) OVER (
        PARTITION BY tx.toy_id
        ORDER BY tx.tx_date
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS running_revenue
FROM transactions tx
JOIN toys t ON t.id = tx.toy_id
WHERE tx.tx_type = 'sale'
ORDER BY t.name, tx.tx_date;

-- ── 7. CTE + recursive query (category tree) ──────────────
WITH RECURSIVE cat_tree AS (
    -- anchor: root categories
    SELECT id, name, parent_id, 0 AS depth, name AS full_path
    FROM   categories WHERE parent_id IS NULL

    UNION ALL

    -- recursive: children
    SELECT c.id, c.name, c.parent_id, ct.depth + 1,
           ct.full_path || ' > ' || c.name
    FROM   categories c
    JOIN   cat_tree ct ON ct.id = c.parent_id
)
SELECT depth, repeat('  ', depth) || name AS indented_name, full_path
FROM   cat_tree
ORDER  BY full_path;

-- ── 8. Inventory dashboard view ───────────────────────────
SELECT toy_name, age_group, warehouse, qty_on_hand,
       qty_available, needs_reorder, margin_pct
FROM   vw_inventory_status;

-- ── 9. Low-stock alert (uses partial index) ───────────────
SELECT t.sku, t.name, w.name AS warehouse,
       i.qty_on_hand, i.reorder_point
FROM   inventory i
JOIN   toys       t ON t.id = i.toy_id
JOIN   warehouses w ON w.id = i.warehouse_id
WHERE  i.qty_on_hand <= i.reorder_point
ORDER  BY i.qty_on_hand;

-- ── 10. Monthly revenue view ──────────────────────────────
SELECT * FROM vw_monthly_revenue;

-- ── 11. Partitioned table — explain shows partition pruning
EXPLAIN (ANALYZE, BUFFERS, FORMAT TEXT)
SELECT * FROM transactions
WHERE  tx_date BETWEEN '2026-01-01' AND '2026-12-31';

-- ── 12. Call stored function (apply a sale) ───────────────
-- Sell 5 Space Ranger figures from East Warehouse
SELECT apply_transaction(
    '44444444-0000-0000-0000-000000000001',  -- toy_id
    '33333333-0000-0000-0000-000000000001',  -- warehouse_id
    'sale',
    5,
    19.99,
    'Demo sale from queries.sql'
);

-- ── 13. JSONB aggregation ─────────────────────────────────
-- Build a JSON summary of each supplier's toy catalog
SELECT
    s.name AS supplier,
    jsonb_agg(jsonb_build_object('sku', t.sku, 'name', t.name, 'price', t.retail_price))
        AS catalog
FROM   suppliers s
JOIN   toys t ON t.supplier_id = s.id
GROUP  BY s.name;

-- ── 14. Lateral join — top-selling toy per warehouse ──────
SELECT w.name AS warehouse, top.toy_name, top.total_sold
FROM   warehouses w
CROSS JOIN LATERAL (
    SELECT t.name AS toy_name, SUM(ABS(tx.qty)) AS total_sold
    FROM   transactions tx
    JOIN   toys t ON t.id = tx.toy_id
    WHERE  tx.warehouse_id = w.id
      AND  tx.tx_type = 'sale'
    GROUP  BY t.name
    ORDER  BY total_sold DESC
    LIMIT  1
) top;
