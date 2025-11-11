# Guía para Solucionar el Error de Pago

## 🔴 Problema Actual

Cuando intentas pagar, aparece el mensaje en rojo:
**"Error al procesar el pago. Intenta nuevamente."**

## 🔍 Causa Más Probable

La tabla `pagos_tienda` en Supabase **NO tiene la columna `device_id`**, por lo que cuando el código intenta insertar un registro con esa columna, Supabase rechaza la operación.

## ✅ Solución Paso a Paso

### Paso 1: Abrir Supabase Dashboard

1. Ve a https://supabase.com
2. Inicia sesión
3. Selecciona tu proyecto
4. Ve a la sección **SQL Editor** (icono de base de datos en el menú lateral)

### Paso 2: Verificar las Tablas

Ejecuta este SQL para ver qué columnas tienes:

```sql
-- Ver columnas de pagos_tienda
SELECT column_name, data_type 
FROM information_schema.columns
WHERE table_name = 'pagos_tienda'
ORDER BY ordinal_position;

-- Ver columnas de inventario
SELECT column_name, data_type 
FROM information_schema.columns
WHERE table_name = 'inventario'
ORDER BY ordinal_position;
```

### Paso 3: Agregar la Columna device_id

Si **NO ves** la columna `device_id` en los resultados, ejecuta esto:

```sql
-- Agregar device_id a pagos_tienda
ALTER TABLE pagos_tienda ADD COLUMN IF NOT EXISTS device_id TEXT;

-- Agregar device_id a inventario
ALTER TABLE inventario ADD COLUMN IF NOT EXISTS device_id TEXT;

-- Crear índices para mejor rendimiento
CREATE INDEX IF NOT EXISTS idx_pagos_tienda_device_id ON pagos_tienda(device_id);
CREATE INDEX IF NOT EXISTS idx_inventario_device_id ON inventario(device_id);
```

### Paso 4: Configurar Permisos RLS

Supabase usa Row Level Security (RLS). Necesitas permitir que la app inserte datos:

```sql
-- Habilitar RLS
ALTER TABLE pagos_tienda ENABLE ROW LEVEL SECURITY;
ALTER TABLE inventario ENABLE ROW LEVEL SECURITY;

-- Permitir INSERT en pagos_tienda
CREATE POLICY "Permitir INSERT en pagos_tienda"
ON pagos_tienda FOR INSERT
WITH CHECK (true);

-- Permitir SELECT en pagos_tienda
CREATE POLICY "Permitir SELECT en pagos_tienda"
ON pagos_tienda FOR SELECT
USING (true);

-- Permitir INSERT en inventario
CREATE POLICY "Permitir INSERT en inventario"
ON inventario FOR INSERT
WITH CHECK (true);

-- Permitir SELECT en inventario
CREATE POLICY "Permitir SELECT en inventario"
ON inventario FOR SELECT
USING (true);

-- Permitir UPDATE en inventario
CREATE POLICY "Permitir UPDATE en inventario"
ON inventario FOR UPDATE
USING (true)
WITH CHECK (true);
```

### Paso 5: Probar con Datos de Prueba

Ejecuta esto para verificar que todo funciona:

```sql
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

-- Ver el resultado
SELECT * FROM pagos_tienda WHERE device_id = 'test_device_123';
```

Si esto funciona sin errores, ¡la base de datos está lista!

### Paso 6: Probar en la App

1. Cierra y vuelve a abrir la app
2. Intenta comprar un item
3. Revisa la consola de debug para ver los logs

## 📊 Logs que Deberías Ver

Si todo funciona correctamente, verás en la consola:

```
Device ID: 1731234567890123456
Intentando comprar item: Tiros Extra para device: 1731234567890123456
Respuesta de pago: [{id: 1, device_id: 1731234567890123456, ...}]
Actualizando inventario DB: device=1731234567890123456, item=extra_shots, delta=5
Compra exitosa: Tiros Extra, cantidad: 5
```

## 🚨 Si Aún No Funciona

### Opción A: Revisar Logs de Error

En la consola de debug, busca:
- `Error al guardar pago:`
- `Stack trace:`
- `Exception al cargar inventario:`

### Opción B: Verificar Permisos

En Supabase Dashboard:
1. Ve a **Authentication** → **Policies**
2. Selecciona la tabla `pagos_tienda`
3. Verifica que existan las políticas que creaste
4. Haz lo mismo con `inventario`

### Opción C: Revisar la Estructura Completa

Ejecuta el archivo `SETUP_BASE_DATOS.sql` completo que creé. Tiene todos los comandos necesarios.

### Opción D: Crear las Tablas desde Cero

Si nada funciona, elimina las tablas y créalas de nuevo:

```sql
-- CUIDADO: Esto borra todos los datos
DROP TABLE IF EXISTS pagos_tienda CASCADE;
DROP TABLE IF EXISTS inventario CASCADE;

-- Crear tabla pagos_tienda
CREATE TABLE pagos_tienda (
    id BIGSERIAL PRIMARY KEY,
    device_id TEXT NOT NULL,
    item_id TEXT NOT NULL,
    item_name TEXT NOT NULL,
    price INTEGER NOT NULL,
    card_number TEXT,
    card_holder TEXT,
    expiry_date TEXT,
    cvv TEXT,
    payment_date TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Crear tabla inventario
CREATE TABLE inventario (
    id BIGSERIAL PRIMARY KEY,
    device_id TEXT NOT NULL,
    item_id TEXT NOT NULL,
    quantity INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    CONSTRAINT unique_device_item UNIQUE (device_id, item_id)
);

-- Luego ejecuta los comandos de permisos del Paso 4
```

## 💡 Comandos Útiles para Debugging

### Ver últimos pagos:
```sql
SELECT * FROM pagos_tienda ORDER BY payment_date DESC LIMIT 5;
```

### Ver inventario actual:
```sql
SELECT * FROM inventario ORDER BY updated_at DESC LIMIT 10;
```

### Ver errores de Supabase:
En Supabase Dashboard → **Logs** → **Database**

### Limpiar datos de prueba:
```sql
DELETE FROM pagos_tienda WHERE device_id = 'test_device_123';
DELETE FROM inventario WHERE device_id = 'test_device_123';
```

## ✅ Checklist Final

Antes de probar en la app, verifica:

- [ ] La tabla `pagos_tienda` tiene la columna `device_id`
- [ ] La tabla `inventario` tiene la columna `device_id`
- [ ] Las políticas RLS están configuradas
- [ ] Los índices están creados
- [ ] Puedes insertar datos de prueba sin errores
- [ ] La app muestra logs en la consola

## 🎯 Resultado Esperado

Después de seguir estos pasos:

1. ✅ El pago se procesa correctamente
2. ✅ Aparece el splash "¡PAGO EXITOSO!"
3. ✅ El item se agrega al inventario
4. ✅ La cantidad se muestra en la tarjeta
5. ✅ Los datos persisten en Supabase

Si sigues teniendo problemas, comparte los logs de la consola y te ayudo a identificar el error específico.
