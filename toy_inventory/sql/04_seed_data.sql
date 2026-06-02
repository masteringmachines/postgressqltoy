-- =============================================================
-- Seed Data
-- =============================================================

-- Categories (hierarchy via materialized path)
INSERT INTO categories (id, name, parent_id, path) VALUES
    ('11111111-0000-0000-0000-000000000001', 'Toys',        NULL,                                   'toys'),
    ('11111111-0000-0000-0000-000000000002', 'Action',      '11111111-0000-0000-0000-000000000001', 'toys/action'),
    ('11111111-0000-0000-0000-000000000003', 'Puzzles',     '11111111-0000-0000-0000-000000000001', 'toys/puzzles'),
    ('11111111-0000-0000-0000-000000000004', 'Educational', '11111111-0000-0000-0000-000000000001', 'toys/educational'),
    ('11111111-0000-0000-0000-000000000005', 'Outdoor',     '11111111-0000-0000-0000-000000000001', 'toys/outdoor'),
    ('11111111-0000-0000-0000-000000000006', 'STEM',        '11111111-0000-0000-0000-000000000004', 'toys/educational/stem');

-- Suppliers
INSERT INTO suppliers (id, name, contact_json, is_active) VALUES
    ('22222222-0000-0000-0000-000000000001', 'BrightPlay Inc.',  '{"email":"orders@brightplay.com","phone":"555-0101"}', TRUE),
    ('22222222-0000-0000-0000-000000000002', 'KidCraft Co.',     '{"email":"sales@kidcraft.com","phone":"555-0202","rep":"Alice"}', TRUE),
    ('22222222-0000-0000-0000-000000000003', 'EduToys Ltd.',     '{"email":"info@edutoys.com","portal":"https://edutoys.com/orders"}', TRUE);

-- Warehouses
INSERT INTO warehouses (id, name, location, capacity) VALUES
    ('33333333-0000-0000-0000-000000000001', 'East Warehouse',  'Newark, NJ',    50000),
    ('33333333-0000-0000-0000-000000000002', 'West Warehouse',  'Los Angeles, CA', 40000),
    ('33333333-0000-0000-0000-000000000003', 'Central Hub',     'Chicago, IL',   60000);

-- Toys (note: margin_pct and search_vector are generated automatically)
INSERT INTO toys (id, sku, name, description, category_id, supplier_id, age_group, condition, unit_cost, retail_price, attributes, tags) VALUES
    ('44444444-0000-0000-0000-000000000001', 'ACT-001', 'Space Ranger Action Figure',
     'Detailed 12-inch action figure with articulated joints and accessories.',
     '11111111-0000-0000-0000-000000000002', '22222222-0000-0000-0000-000000000001',
     'school_age', 'new', 8.50, 19.99,
     '{"color":"blue","material":"ABS plastic","height_cm":30}',
     ARRAY['action','space','figure','bestseller']),

    ('44444444-0000-0000-0000-000000000002', 'PUZ-001', '500-Piece Dinosaur Puzzle',
     'Challenging jigsaw puzzle featuring Jurassic-era dinosaurs.',
     '11111111-0000-0000-0000-000000000003', '22222222-0000-0000-0000-000000000002',
     'school_age', 'new', 5.00, 14.99,
     '{"pieces":500,"dimensions_cm":"60x45","theme":"dinosaur"}',
     ARRAY['puzzle','dinosaur','family']),

    ('44444444-0000-0000-0000-000000000003', 'STM-001', 'Junior Robotics Kit',
     'Build and program a simple robot. Teaches basic coding and engineering.',
     '11111111-0000-0000-0000-000000000006', '22222222-0000-0000-0000-000000000003',
     'school_age', 'new', 22.00, 49.99,
     '{"pieces":120,"battery":"4xAA","app_required":false}',
     ARRAY['stem','robotics','coding','educational']),

    ('44444444-0000-0000-0000-000000000004', 'OUT-001', 'Foam Rocket Launcher',
     'Pump-action launcher shoots foam rockets up to 30 feet. Safe for outdoor play.',
     '11111111-0000-0000-0000-000000000005', '22222222-0000-0000-0000-000000000001',
     'preschool', 'new', 6.00, 15.99,
     '{"range_ft":30,"rockets_included":3,"color":"orange"}',
     ARRAY['outdoor','active','launch']),

    ('44444444-0000-0000-0000-000000000005', 'EDU-001', 'Alphabet Learning Tablet',
     'Interactive tablet with 26 letter buttons, songs, and games for early learners.',
     '11111111-0000-0000-0000-000000000004', '22222222-0000-0000-0000-000000000003',
     'toddler', 'new', 9.00, 24.99,
     '{"battery":"3xAAA","languages":["English","Spanish"],"songs":12}',
     ARRAY['educational','alphabet','toddler','bestseller']);

-- Inventory (initial stock via direct insert for seeding)
INSERT INTO inventory (toy_id, warehouse_id, qty_on_hand, qty_reserved, reorder_point) VALUES
    ('44444444-0000-0000-0000-000000000001', '33333333-0000-0000-0000-000000000001', 200, 10, 30),
    ('44444444-0000-0000-0000-000000000001', '33333333-0000-0000-0000-000000000002',  80,  5, 20),
    ('44444444-0000-0000-0000-000000000002', '33333333-0000-0000-0000-000000000001', 150,  0, 25),
    ('44444444-0000-0000-0000-000000000003', '33333333-0000-0000-0000-000000000003',  45,  2, 10),
    ('44444444-0000-0000-0000-000000000004', '33333333-0000-0000-0000-000000000002',   8,  0,  5), -- near reorder
    ('44444444-0000-0000-0000-000000000005', '33333333-0000-0000-0000-000000000001', 300, 20, 40),
    ('44444444-0000-0000-0000-000000000005', '33333333-0000-0000-0000-000000000003', 120,  5, 30);

-- Sample transactions (2025 & 2026 to span partitions)
INSERT INTO transactions (toy_id, warehouse_id, tx_type, qty, unit_price, notes, tx_date) VALUES
    ('44444444-0000-0000-0000-000000000001','33333333-0000-0000-0000-000000000001','purchase', 200, 8.50,'Initial stock',           '2025-01-10'),
    ('44444444-0000-0000-0000-000000000001','33333333-0000-0000-0000-000000000001','sale',     -40, 19.99,'Q1 retail sales',         '2025-02-14'),
    ('44444444-0000-0000-0000-000000000003','33333333-0000-0000-0000-000000000003','purchase',  50, 22.00,'Spring order',            '2025-03-01'),
    ('44444444-0000-0000-0000-000000000003','33333333-0000-0000-0000-000000000003','sale',      -5, 49.99,'Online orders',           '2025-03-20'),
    ('44444444-0000-0000-0000-000000000005','33333333-0000-0000-0000-000000000001','purchase', 300, 9.00, 'Bulk order',              '2026-01-05'),
    ('44444444-0000-0000-0000-000000000005','33333333-0000-0000-0000-000000000001','sale',     -80, 24.99,'Holiday clearance',       '2026-01-18'),
    ('44444444-0000-0000-0000-000000000004','33333333-0000-0000-0000-000000000002','sale',      -2, 15.99,'Walk-in customer',        '2026-02-03');
