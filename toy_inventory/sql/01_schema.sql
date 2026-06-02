-- =============================================================
-- Toy Inventory DB - Schema
-- PostgreSQL features: ENUMs, CHECK constraints, generated columns,
-- JSONB, full-text search, table inheritance, partitioning
-- =============================================================

-- ── Extensions ─────────────────────────────────────────────
CREATE EXTENSION IF NOT EXISTS pgcrypto;   -- gen_random_uuid()
CREATE EXTENSION IF NOT EXISTS pg_trgm;    -- fuzzy search

-- ── Custom Types (ENUM) ────────────────────────────────────
CREATE TYPE toy_condition  AS ENUM ('new', 'like_new', 'good', 'fair', 'poor');
CREATE TYPE toy_age_group  AS ENUM ('infant', 'toddler', 'preschool', 'school_age', 'teen', 'adult');
CREATE TYPE tx_type        AS ENUM ('purchase', 'sale', 'return', 'adjustment', 'write_off');

-- ── Categories (closure-table for tree) ───────────────────
CREATE TABLE categories (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name        VARCHAR(100) NOT NULL,
    parent_id   UUID REFERENCES categories(id) ON DELETE RESTRICT,
    path        TEXT NOT NULL DEFAULT '',          -- materialized path e.g. "toys/action"
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT  uq_category_path UNIQUE (path)
);

-- ── Suppliers ─────────────────────────────────────────────
CREATE TABLE suppliers (
    id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name         VARCHAR(150) NOT NULL,
    contact_json JSONB,                            -- flexible contact info
    is_active    BOOLEAN NOT NULL DEFAULT TRUE,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ── Toys (main entity) ────────────────────────────────────
CREATE TABLE toys (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    sku             VARCHAR(50) NOT NULL UNIQUE,
    name            VARCHAR(200) NOT NULL,
    description     TEXT,
    category_id     UUID NOT NULL REFERENCES categories(id),
    supplier_id     UUID REFERENCES suppliers(id),
    age_group       toy_age_group NOT NULL,
    condition       toy_condition NOT NULL DEFAULT 'new',
    unit_cost       NUMERIC(10,2) NOT NULL CHECK (unit_cost >= 0),
    retail_price    NUMERIC(10,2) NOT NULL CHECK (retail_price >= 0),
    -- GENERATED COLUMN: margin calculated automatically
    margin_pct      NUMERIC(5,2) GENERATED ALWAYS AS (
                        ROUND(((retail_price - unit_cost) / NULLIF(retail_price, 0)) * 100, 2)
                    ) STORED,
    attributes      JSONB,                         -- e.g. {"color":"red","material":"plastic"}
    tags            TEXT[],                        -- array type
    is_active       BOOLEAN NOT NULL DEFAULT TRUE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    -- full-text search vector (updated by trigger)
    search_vector   TSVECTOR GENERATED ALWAYS AS (
                        to_tsvector('english', coalesce(name,'') || ' ' || coalesce(description,''))
                    ) STORED,
    CONSTRAINT chk_price_gte_cost CHECK (retail_price >= unit_cost)
);

-- ── Warehouses ────────────────────────────────────────────
CREATE TABLE warehouses (
    id       UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name     VARCHAR(100) NOT NULL,
    location VARCHAR(200),
    capacity INT CHECK (capacity > 0)
);

-- ── Inventory (current stock per toy per warehouse) ───────
CREATE TABLE inventory (
    toy_id        UUID NOT NULL REFERENCES toys(id) ON DELETE CASCADE,
    warehouse_id  UUID NOT NULL REFERENCES warehouses(id) ON DELETE CASCADE,
    qty_on_hand   INT NOT NULL DEFAULT 0 CHECK (qty_on_hand >= 0),
    qty_reserved  INT NOT NULL DEFAULT 0 CHECK (qty_reserved >= 0),
    reorder_point INT NOT NULL DEFAULT 5,
    -- GENERATED COLUMN: available qty
    qty_available INT GENERATED ALWAYS AS (qty_on_hand - qty_reserved) STORED,
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (toy_id, warehouse_id)
);

-- ── Transactions (partitioned by year) ────────────────────
-- Demonstrates declarative table partitioning
CREATE TABLE transactions (
    id           UUID NOT NULL DEFAULT gen_random_uuid(),
    toy_id       UUID NOT NULL REFERENCES toys(id),
    warehouse_id UUID NOT NULL REFERENCES warehouses(id),
    tx_type      tx_type NOT NULL,
    qty          INT NOT NULL,                     -- positive = stock in, negative = out
    unit_price   NUMERIC(10,2) NOT NULL CHECK (unit_price >= 0),
    total_amount NUMERIC(12,2) GENERATED ALWAYS AS (qty * unit_price) STORED,
    notes        TEXT,
    tx_date      TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id, tx_date)
) PARTITION BY RANGE (tx_date);

-- Create two year partitions
CREATE TABLE transactions_2024
    PARTITION OF transactions
    FOR VALUES FROM ('2024-01-01') TO ('2025-01-01');

CREATE TABLE transactions_2025
    PARTITION OF transactions
    FOR VALUES FROM ('2025-01-01') TO ('2026-01-01');

CREATE TABLE transactions_2026
    PARTITION OF transactions
    FOR VALUES FROM ('2026-01-01') TO ('2027-01-01');
