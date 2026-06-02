-- =============================================================
-- Indexes — performance & search
-- =============================================================

-- GIN index for full-text search
CREATE INDEX idx_toys_search   ON toys USING GIN (search_vector);

-- GIN index for JSONB attributes (supports @>, ?, ?| operators)
CREATE INDEX idx_toys_attrs    ON toys USING GIN (attributes);

-- GIN index on tags array
CREATE INDEX idx_toys_tags     ON toys USING GIN (tags);

-- Trigram index for LIKE/ILIKE on toy name (pg_trgm)
CREATE INDEX idx_toys_name_trgm ON toys USING GIN (name gin_trgm_ops);

-- Partial index: only active toys (common query pattern)
CREATE INDEX idx_toys_active   ON toys (category_id, age_group)
    WHERE is_active = TRUE;

-- BRIN index on transactions (time-ordered, very cheap)
CREATE INDEX idx_tx_date_brin  ON transactions USING BRIN (tx_date);

-- Inventory low-stock partial index
CREATE INDEX idx_inv_low_stock ON inventory (toy_id, warehouse_id)
    WHERE qty_on_hand <= reorder_point;

-- Covering index (index-only scan for price lookups)
CREATE INDEX idx_toys_sku_price ON toys (sku) INCLUDE (retail_price, margin_pct);
