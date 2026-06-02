-- =============================================================
-- Functions & Triggers
-- PostgreSQL features: PL/pgSQL, triggers, NOTIFY, CTEs
-- =============================================================

-- ── Auto-update updated_at ─────────────────────────────────
CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    NEW.updated_at = now();
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_toys_updated_at
    BEFORE UPDATE ON toys
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_inventory_updated_at
    BEFORE UPDATE ON inventory
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- ── Inventory ledger: apply transaction → update stock ─────
-- Demonstrates: PL/pgSQL, advisory locks, RAISE, NOTIFY
CREATE OR REPLACE FUNCTION apply_transaction(
    p_toy_id       UUID,
    p_warehouse_id UUID,
    p_tx_type      tx_type,
    p_qty          INT,       -- always positive; direction derived from type
    p_unit_price   NUMERIC,
    p_notes        TEXT DEFAULT NULL
)
RETURNS UUID LANGUAGE plpgsql AS $$
DECLARE
    v_delta   INT;
    v_tx_id   UUID;
    v_new_qty INT;
BEGIN
    -- Direction: purchases/returns add stock; sales/write_offs remove it
    v_delta := CASE p_tx_type
        WHEN 'purchase'   THEN  p_qty
        WHEN 'return'     THEN  p_qty
        WHEN 'sale'       THEN -p_qty
        WHEN 'write_off'  THEN -p_qty
        ELSE 0  -- 'adjustment' handled separately
    END;

    -- Advisory lock per toy+warehouse to prevent race conditions
    PERFORM pg_advisory_xact_lock(hashtext(p_toy_id::text || p_warehouse_id::text));

    -- Upsert inventory row
    INSERT INTO inventory (toy_id, warehouse_id, qty_on_hand)
    VALUES (p_toy_id, p_warehouse_id, GREATEST(0, v_delta))
    ON CONFLICT (toy_id, warehouse_id) DO UPDATE
        SET qty_on_hand = inventory.qty_on_hand + v_delta;

    -- Guard against negative stock
    SELECT qty_on_hand INTO v_new_qty
    FROM inventory WHERE toy_id = p_toy_id AND warehouse_id = p_warehouse_id;

    IF v_new_qty < 0 THEN
        RAISE EXCEPTION 'Insufficient stock: toy_id=%, warehouse_id=%', p_toy_id, p_warehouse_id
            USING ERRCODE = 'check_violation';
    END IF;

    -- Record transaction
    INSERT INTO transactions (toy_id, warehouse_id, tx_type, qty, unit_price, notes)
    VALUES (p_toy_id, p_warehouse_id, p_tx_type, v_delta, p_unit_price, p_notes)
    RETURNING id INTO v_tx_id;

    -- Async notification for low-stock alert (listen with LISTEN low_stock)
    IF v_new_qty <= (SELECT reorder_point FROM inventory
                     WHERE toy_id = p_toy_id AND warehouse_id = p_warehouse_id) THEN
        PERFORM pg_notify('low_stock', json_build_object(
            'toy_id',       p_toy_id,
            'warehouse_id', p_warehouse_id,
            'qty_on_hand',  v_new_qty
        )::text);
    END IF;

    RETURN v_tx_id;
END;
$$;

-- ── Bulk restock procedure ─────────────────────────────────
CREATE OR REPLACE PROCEDURE restock_low_inventory(
    p_warehouse_id UUID,
    p_multiplier   INT DEFAULT 3   -- order qty = reorder_point × multiplier
)
LANGUAGE plpgsql AS $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT i.toy_id, i.reorder_point, t.unit_cost
        FROM   inventory i
        JOIN   toys t ON t.id = i.toy_id
        WHERE  i.warehouse_id = p_warehouse_id
          AND  i.qty_on_hand  <= i.reorder_point
          AND  t.is_active = TRUE
    LOOP
        PERFORM apply_transaction(
            r.toy_id, p_warehouse_id, 'purchase',
            r.reorder_point * p_multiplier,
            r.unit_cost,
            'Auto-restock via restock_low_inventory()'
        );
        RAISE NOTICE 'Restocked toy_id=% qty=%', r.toy_id, r.reorder_point * p_multiplier;
    END LOOP;
END;
$$;

-- ── View: inventory dashboard with CTE ────────────────────
CREATE OR REPLACE VIEW vw_inventory_status AS
WITH stock AS (
    SELECT
        i.toy_id,
        i.warehouse_id,
        i.qty_on_hand,
        i.qty_reserved,
        i.qty_available,
        i.reorder_point,
        (i.qty_on_hand <= i.reorder_point) AS needs_reorder
    FROM inventory i
)
SELECT
    t.sku,
    t.name                               AS toy_name,
    t.age_group,
    t.condition,
    t.retail_price,
    t.margin_pct,
    w.name                               AS warehouse,
    s.qty_on_hand,
    s.qty_available,
    s.needs_reorder,
    t.tags,
    t.attributes
FROM stock s
JOIN toys       t ON t.id = s.toy_id
JOIN warehouses w ON w.id = s.warehouse_id
ORDER BY s.needs_reorder DESC, t.name;

-- ── View: monthly revenue summary ─────────────────────────
CREATE OR REPLACE VIEW vw_monthly_revenue AS
SELECT
    date_trunc('month', tx.tx_date)::DATE   AS month,
    t.name                                   AS toy_name,
    c.name                                   AS category,
    SUM(tx.total_amount) FILTER (WHERE tx.tx_type = 'sale')     AS revenue,
    SUM(tx.qty)          FILTER (WHERE tx.tx_type = 'sale')     AS units_sold,
    SUM(tx.total_amount) FILTER (WHERE tx.tx_type = 'purchase') AS cost
FROM transactions tx
JOIN toys       t ON t.id = tx.toy_id
JOIN categories c ON c.id = t.category_id
WHERE tx.tx_type IN ('sale','purchase')
GROUP BY 1, 2, 3
ORDER BY 1 DESC, revenue DESC NULLS LAST;
