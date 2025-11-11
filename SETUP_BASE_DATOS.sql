-- ============================================
-- SCRIPT DE CONFIGURACIÓN DE BASE DE DATOS
-- Para el sistema de tienda del juego
-- ============================================

-- 1. VERIFICAR TABLAS EXISTENTES
-- Ejecuta esto primero para ver qué tablas tienes
SELECT table_name 
FROM information_schema.tables 
WHERE table_schema = 'public' 
AND table_name IN ('pagos_tienda', 'inventario');

-- 2. VERIFICAR COLUMNAS DE PAGOS_TIENDA
-- Esto te mostrará todas las columnas de la tabla
SELECT column_name, data_type, is_nullable
FROM information_schema.columns
WHERE table_name = 'pagos_tienda'
ORDER BY ordinal_position;

-- 3. VERIFICAR COLUMNAS DE INVENTARIO
SELECT column_name, data_type, is_nullable
FROM information_schema.columns
WHERE table_name = 'inventario'
ORDER BY ordinal_position;

-- ============================================
-- OPCIÓN A: SI LAS TABLAS YA EXISTEN
-- Ejecuta estos comandos para agregar la columna device_id
-- ============================================

-- Agregar device_id a pagos_tienda si no existe
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'pagos_tienda' AND column_name = 'device_id'
    ) THEN
        ALTER TABLE pagos_tienda ADD COLUMN device_id TEXT;
        RAISE NOTICE 'Columna device_id agregada a pagos_tienda';
    ELSE
        RAISE NOTICE 'Columna device_id ya existe en pagos_tienda';
    END IF;
END $$;

-- Agregar device_id a inventario si no existe
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'inventario' AND column_name = 'device_id'
    ) THEN
        ALTER TABLE inventario ADD COLUMN device_id TEXT;
        RAISE NOTICE 'Columna device_id agregada a inventario';
    ELSE
        RAISE NOTICE 'Columna device_id ya existe en inventario';
    END IF;
END $$;

-- Crear índices para mejor rendimiento
CREATE INDEX IF NOT EXISTS idx_pagos_tienda_device_id ON pagos_tienda(device_id);
CREATE INDEX IF NOT EXISTS idx_inventario_device_id ON inventario(device_id);
CREATE INDEX IF NOT EXISTS idx_inventario_device_item ON inventario(device_id, item_id);

-- ============================================
-- OPCIÓN B: SI LAS TABLAS NO EXISTEN
-- Crea las tablas desde cero con todas las columnas
-- ============================================

-- Crear tabla pagos_tienda
CREATE TABLE IF NOT EXISTS pagos_tienda (
    id BIGSERIAL PRIMARY KEY,
    device_id TEXT NOT NULL,
    item_id TEXT NOT NULL,
    item_name TEXT NOT NULL,
    price INTEGER NOT NULL,
    card_number TEXT,
    card_holder TEXT,
    expiry_date TEXT,
    cvv TEXT,
    payment_date TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Crear tabla inventario
CREATE TABLE IF NOT EXISTS inventario (
    id BIGSERIAL PRIMARY KEY,
    device_id TEXT NOT NULL,
    item_id TEXT NOT NULL,
    quantity INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    CONSTRAINT unique_device_item UNIQUE (device_id, item_id)
);

-- Crear índices
CREATE INDEX IF NOT EXISTS idx_pagos_tienda_device_id ON pagos_tienda(device_id);
CREATE INDEX IF NOT EXISTS idx_pagos_tienda_payment_date ON pagos_tienda(payment_date DESC);
CREATE INDEX IF NOT EXISTS idx_inventario_device_id ON inventario(device_id);
CREATE INDEX IF NOT EXISTS idx_inventario_device_item ON inventario(device_id, item_id);

-- ============================================
-- CONFIGURAR POLÍTICAS RLS (Row Level Security)
-- IMPORTANTE: Esto permite que la app inserte y lea datos
-- ============================================

-- Habilitar RLS en las tablas
ALTER TABLE pagos_tienda ENABLE ROW LEVEL SECURITY;
ALTER TABLE inventario ENABLE ROW LEVEL SECURITY;

-- Política para permitir INSERT en pagos_tienda (cualquiera puede insertar)
DROP POLICY IF EXISTS "Permitir INSERT en pagos_tienda" ON pagos_tienda;
CREATE POLICY "Permitir INSERT en pagos_tienda"
ON pagos_tienda FOR INSERT
WITH CHECK (true);

-- Política para permitir SELECT en pagos_tienda (cualquiera puede leer)
DROP POLICY IF EXISTS "Permitir SELECT en pagos_tienda" ON pagos_tienda;
CREATE POLICY "Permitir SELECT en pagos_tienda"
ON pagos_tienda FOR SELECT
USING (true);

-- Política para permitir INSERT en inventario
DROP POLICY IF EXISTS "Permitir INSERT en inventario" ON inventario;
CREATE POLICY "Permitir INSERT en inventario"
ON inventario FOR INSERT
WITH CHECK (true);

-- Política para permitir SELECT en inventario
DROP POLICY IF EXISTS "Permitir SELECT en inventario" ON inventario;
CREATE POLICY "Permitir SELECT en inventario"
ON inventario FOR SELECT
USING (true);

-- Política para permitir UPDATE en inventario
DROP POLICY IF EXISTS "Permitir UPDATE en inventario" ON inventario;
CREATE POLICY "Permitir UPDATE en inventario"
ON inventario FOR UPDATE
USING (true)
WITH CHECK (true);

-- ============================================
-- VERIFICACIÓN FINAL
-- Ejecuta esto para confirmar que todo está bien
-- ============================================

-- Ver estructura de pagos_tienda
SELECT 
    column_name,
    data_type,
    is_nullable,
    column_default
FROM information_schema.columns
WHERE table_name = 'pagos_tienda'
ORDER BY ordinal_position;

-- Ver estructura de inventario
SELECT 
    column_name,
    data_type,
    is_nullable,
    column_default
FROM information_schema.columns
WHERE table_name = 'inventario'
ORDER BY ordinal_position;

-- Ver políticas RLS
SELECT 
    schemaname,
    tablename,
    policyname,
    permissive,
    roles,
    cmd,
    qual,
    with_check
FROM pg_policies
WHERE tablename IN ('pagos_tienda', 'inventario');

-- Ver índices
SELECT 
    tablename,
    indexname,
    indexdef
FROM pg_indexes
WHERE tablename IN ('pagos_tienda', 'inventario')
ORDER BY tablename, indexname;

-- ============================================
-- DATOS DE PRUEBA (OPCIONAL)
-- Para verificar que todo funciona
-- ============================================

-- Insertar un pago de prueba
INSERT INTO pagos_tienda (
    device_id,
    item_id,
    item_name,
    price,
    card_number,
    card_holder,
    expiry_date,
    cvv
) VALUES (
    'test_device_123',
    'extra_shots',
    'Tiros Extra',
    30,
    '1234567890123456',
    'Test User',
    '12/25',
    '123'
);

-- Insertar un item en inventario de prueba
INSERT INTO inventario (
    device_id,
    item_id,
    quantity
) VALUES (
    'test_device_123',
    'extra_shots',
    5
)
ON CONFLICT (device_id, item_id) 
DO UPDATE SET 
    quantity = inventario.quantity + 5,
    updated_at = NOW();

-- Ver los datos de prueba
SELECT * FROM pagos_tienda WHERE device_id = 'test_device_123';
SELECT * FROM inventario WHERE device_id = 'test_device_123';

-- Limpiar datos de prueba (opcional)
-- DELETE FROM pagos_tienda WHERE device_id = 'test_device_123';
-- DELETE FROM inventario WHERE device_id = 'test_device_123';
