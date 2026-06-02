# 🧸 Toy Inventory — PostgreSQL Showcase Project

A beginner-friendly PostgreSQL project that models a toy warehouse inventory system while demonstrating the database's most powerful features.

---

## PostgreSQL Features Demonstrated

| Feature | Where Used |
|---|---|
| **Custom ENUMs** | `toy_condition`, `toy_age_group`, `tx_type` types |
| **Generated Columns** | `margin_pct` (computed from price), `qty_available`, `search_vector`, `total_amount` |
| **JSONB** | `attributes`, `contact_json` — GIN-indexed for fast querying |
| **Array Type** | `tags TEXT[]` with GIN index and `@>` operator queries |
| **Full-Text Search** | `tsvector` generated column + `GIN` index + `ts_rank` scoring |
| **Trigram Search** | `pg_trgm` extension for fuzzy/typo-tolerant name search |
| **Declarative Partitioning** | `transactions` partitioned by year (`RANGE`) |
| **Partial Indexes** | Active-only toy index, low-stock inventory index |
| **Covering Indexes** | `INCLUDE` clause for index-only scans |
| **BRIN Index** | Time-ordered transactions (cheap, bulk-friendly) |
| **PL/pgSQL Functions** | `apply_transaction()` with advisory locks and `NOTIFY` |
| **Stored Procedures** | `restock_low_inventory()` for batch operations |
| **Triggers** | Auto-updating `updated_at` timestamps |
| **Advisory Locks** | Race-condition prevention in `apply_transaction()` |
| **LISTEN / NOTIFY** | Low-stock async events via `pg_notify('low_stock', ...)` |
| **Window Functions** | `RANK()`, `AVG()OVER()`, running totals |
| **Recursive CTEs** | Category tree traversal |
| **LATERAL Joins** | Top-selling toy per warehouse |
| **ON CONFLICT (Upsert)** | Inventory row creation in `apply_transaction()` |
| **CHECK Constraints** | Non-negative prices, stock, qty guards |
| **Views** | `vw_inventory_status`, `vw_monthly_revenue` |

---

## Project Structure

```
toy_inventory/
├── sql/
│   ├── 01_schema.sql            # Tables, types, partitions
│   ├── 02_indexes.sql           # GIN, BRIN, partial, covering indexes
│   ├── 03_functions_triggers.sql# PL/pgSQL functions, triggers, views
│   ├── 04_seed_data.sql         # Demo data
│   └── 05_demo_queries.sql      # 14 annotated showcase queries
├── scripts/
│   ├── setup.sh                 # One-command DB setup
│   └── teardown.sh              # Drop DB
├── docker-compose.yml           # Zero-config local Postgres
└── README.md
```

---

## Quick Start

### Option A — Docker (recommended, zero install)

```bash
docker compose up -d
# Wait ~5 seconds for init scripts to run
docker compose exec db psql -U toy_user -d toy_inventory
```

### Option B — Local PostgreSQL

```bash
# Requires psql and createdb on your PATH
chmod +x scripts/setup.sh
./scripts/setup.sh

# Then connect
psql -d toy_inventory
```

---

## Running the Demo Queries

```bash
# All 14 showcase queries at once:
psql -d toy_inventory -f sql/05_demo_queries.sql

# Or interactively:
psql -d toy_inventory
\i sql/05_demo_queries.sql
```

---

## Key Concepts Explained

### Generated Columns
`margin_pct` is never manually set — PostgreSQL keeps it in sync automatically:
```sql
margin_pct NUMERIC(5,2) GENERATED ALWAYS AS (
    ROUND(((retail_price - unit_cost) / NULLIF(retail_price, 0)) * 100, 2)
) STORED
```

### JSONB + GIN Index
`attributes` stores flexible per-toy data. The GIN index makes JSON queries fast:
```sql
-- Find all toys made of "ABS plastic"
SELECT name FROM toys WHERE attributes @> '{"material":"ABS plastic"}';
```

### Partitioned Transactions
`transactions` is split into yearly partitions. PostgreSQL only scans the relevant partition (partition pruning):
```sql
EXPLAIN SELECT * FROM transactions WHERE tx_date BETWEEN '2026-01-01' AND '2026-12-31';
-- → only scans transactions_2026
```

### Advisory Locks for Inventory Safety
`apply_transaction()` takes a session-level lock per toy+warehouse before modifying stock, preventing race conditions without table-level locking.

### LISTEN / NOTIFY for Real-Time Alerts
In one `psql` session:
```sql
LISTEN low_stock;
```
In another, trigger a sale that drops stock below reorder point — you'll see a JSON payload arrive instantly.

---

## Entity Relationship Overview

```
categories (tree)
    └── toys ──── suppliers
                    │
                inventory (toy × warehouse)
                    │
              transactions (partitioned by year)
warehouses ──────────┘
```

---

## Requirements

- PostgreSQL 14+ (generated columns, declarative partitioning)
- Extensions: `pgcrypto`, `pg_trgm` (both included in standard Postgres)

---

## Learning Resources

- [PostgreSQL Docs — Table Partitioning](https://www.postgresql.org/docs/current/ddl-partitioning.html)
- [PostgreSQL Docs — Full Text Search](https://www.postgresql.org/docs/current/textsearch.html)
- [PostgreSQL Docs — JSONB](https://www.postgresql.org/docs/current/datatype-json.html)
- [PostgreSQL Docs — Window Functions](https://www.postgresql.org/docs/current/tutorial-window.html)
