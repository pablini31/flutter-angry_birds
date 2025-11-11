# 🎮 Space Blaster - Angry Birds Style Game

Un juego estilo Angry Birds desarrollado en Flutter con Flame Engine, que incluye física realista, sistema de tienda, inventario y múltiples niveles.

![Flutter](https://img.shields.io/badge/Flutter-3.9.2-blue)
![Flame](https://img.shields.io/badge/Flame-1.29.0-orange)
![License](https://img.shields.io/badge/license-MIT-green)

## 📱 Características

### 🎯 Gameplay
- **Física Realista**: Implementado con Forge2D para simulación física precisa
- **Múltiples Niveles**: Nivel Normal y Nivel Boss desbloqueables
- **Sistema de Puntuación**: Guarda tus mejores scores en Supabase
- **Efectos Visuales**: Animaciones y efectos de partículas

### 🛒 Sistema de Tienda
- **Tienda Principal**: Accesible desde el menú principal
- **Tienda In-Game**: Compra items durante el juego sin interrumpir la partida
- **Pago con Tarjeta**: Sistema de pago simulado con validaciones
- **Inventario Persistente**: Tus compras se guardan en la nube

### 💳 Validaciones de Pago
- Tarjeta de crédito: Exactamente 16 dígitos
- Fecha de expiración: Debe ser futura (formato MM/AA)
- CVV: 3-4 dígitos
- Titular: Campo obligatorio

### 🎨 Items Disponibles
- **Tiros Extra**: +5 disparos adicionales
- **Mega Tiros**: +10 disparos adicionales
- **Multiplicador de Puntos**: x2 puntos por objetivo
- **Mega Multiplicador**: x3 puntos por objetivo

### 🔊 Audio
- Música de fondo durante el juego
- Efectos de sonido para victoria y derrota
- Control automático del audio (se detiene al salir del juego)

## 🚀 Instalación

### Requisitos Previos
- Flutter SDK 3.9.2 o superior
- Dart 3.9.2 o superior
- Android Studio / VS Code
- Cuenta de Supabase (para backend)

### Pasos de Instalación

1. **Clonar el repositorio**
```bash
git clone https://github.com/pablini31/flutter-angry_birds.git
cd flutter-angry_birds
```

2. **Instalar dependencias**
```bash
flutter pub get
```

3. **Configurar Supabase**

Crea un proyecto en [Supabase](https://supabase.com) y ejecuta el script SQL:

```sql
-- Ver archivo SETUP_BASE_DATOS.sql para el script completo
```

4. **Configurar credenciales**

Actualiza las credenciales de Supabase en `lib/main.dart`:

```dart
await Supabase.initialize(
  url: 'TU_SUPABASE_URL',
  anonKey: 'TU_SUPABASE_ANON_KEY',
);
```

5. **Ejecutar la aplicación**
```bash
flutter run
```

## 🗄️ Estructura de Base de Datos

### Tabla `pagos_tienda`
Almacena los pagos realizados por los usuarios.

```sql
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
  payment_date TIMESTAMP DEFAULT NOW()
);
```

### Tabla `inventario`
Almacena el inventario de cada usuario.

```sql
CREATE TABLE inventario (
  id BIGSERIAL PRIMARY KEY,
  device_id TEXT NOT NULL,
  item_id TEXT NOT NULL,
  quantity INTEGER DEFAULT 0,
  created_at TIMESTAMP DEFAULT NOW(),
  updated_at TIMESTAMP DEFAULT NOW(),
  UNIQUE(device_id, item_id)
);
```

### Tabla `scores_puntuaje`
Almacena los mejores puntajes.

```sql
CREATE TABLE scores_puntuaje (
  id BIGSERIAL PRIMARY KEY,
  player_name TEXT NOT NULL,
  score INTEGER NOT NULL,
  created_at TIMESTAMP DEFAULT NOW()
);
```

### Tabla `player_progress`
Almacena el progreso del jugador.

```sql
CREATE TABLE player_progress (
  easy_level_completed BOOLEAN DEFAULT FALSE,
  updated_at TIMESTAMP DEFAULT NOW()
);
```

## 📦 Dependencias Principales

```yaml
dependencies:
  flutter:
    sdk: flutter
  flame: ^1.29.0
  flame_forge2d: ^0.19.0+2
  flame_kenney_xml: ^0.1.1+12
  audioplayers: ^6.0.0
  supabase_flutter: ^2.0.0
  google_fonts: ^4.0.3
  shared_preferences: ^2.2.2
```

## 🎮 Cómo Jugar

1. **Menú Principal**
   - Selecciona "NIVEL FÁCIL" para comenzar
   - Completa el nivel fácil para desbloquear "NIVEL BOSS"
   - Accede a la "TIENDA" para comprar items
   - Revisa los "SCORES" para ver los mejores puntajes

2. **Durante el Juego**
   - Arrastra y suelta para disparar
   - Destruye todos los enemigos para ganar
   - Usa el botón "INVENTARIO" para ver tus items
   - Usa el botón "TIENDA" para comprar más items
   - Presiona "MENÚ" para volver al menú principal

3. **Sistema de Tienda**
   - Selecciona un item
   - Ingresa los datos de tu tarjeta
   - Confirma el pago
   - El item se agrega automáticamente a tu inventario

## 🏗️ Arquitectura del Proyecto

```
lib/
├── main.dart                      # Punto de entrada
├── components/
│   ├── game.dart                  # Lógica principal del juego
│   ├── player.dart                # Jugador/proyectil
│   ├── enemy.dart                 # Enemigos
│   ├── big_boss.dart              # Boss final
│   ├── brick.dart                 # Obstáculos
│   ├── ground.dart                # Suelo
│   ├── background.dart            # Fondo
│   ├── shop.dart                  # Sistema de tienda
│   ├── shop_arcade.dart           # Tienda del menú
│   └── shop_in_game.dart          # Tienda in-game
└── assets/
    ├── images/                    # Sprites y gráficos
    └── audio/                     # Música y efectos
```

## 🔧 Configuración Adicional

### Orientación de Pantalla
El juego está configurado para modo landscape:

```dart
await SystemChrome.setPreferredOrientations([
  DeviceOrientation.landscapeLeft,
  DeviceOrientation.landscapeRight,
]);
```

### Modo Inmersivo
```dart
await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersive);
```

## 📝 Documentación Adicional

- [SETUP_BASE_DATOS.sql](SETUP_BASE_DATOS.sql) - Script completo de base de datos
- [GUIA_SOLUCION_ERROR_PAGO.md](GUIA_SOLUCION_ERROR_PAGO.md) - Solución de problemas de pago
- [RESUMEN_FINAL_CORRECCIONES.md](RESUMEN_FINAL_CORRECCIONES.md) - Historial de correcciones
- [CORRECCION_OVERFLOW_TIENDA.md](CORRECCION_OVERFLOW_TIENDA.md) - Corrección de overflow

## 🐛 Solución de Problemas

### Error de Pago
Si aparece "Error al procesar el pago":
1. Verifica que las tablas tengan la columna `device_id`
2. Revisa las políticas RLS en Supabase
3. Consulta [GUIA_SOLUCION_ERROR_PAGO.md](GUIA_SOLUCION_ERROR_PAGO.md)

### Audio No Se Detiene
El audio se detiene automáticamente al salir del juego gracias al método `onRemove()`.

### Overflow en Tienda
Ya está corregido. Ver [CORRECCION_OVERFLOW_TIENDA.md](CORRECCION_OVERFLOW_TIENDA.md).

## 🤝 Contribuciones

Las contribuciones son bienvenidas. Por favor:

1. Fork el proyecto
2. Crea una rama para tu feature (`git checkout -b feature/AmazingFeature`)
3. Commit tus cambios (`git commit -m 'Add some AmazingFeature'`)
4. Push a la rama (`git push origin feature/AmazingFeature`)
5. Abre un Pull Request

## 📄 Licencia

Este proyecto está bajo la Licencia MIT. Ver el archivo `LICENSE` para más detalles.

## 👨‍💻 Autor

**Pablo** - [pablini31](https://github.com/pablini31)

## 🙏 Agradecimientos

- [Flame Engine](https://flame-engine.org/) - Motor de juego
- [Supabase](https://supabase.com/) - Backend as a Service
- [Kenney Assets](https://kenney.nl/) - Assets gráficos
- Comunidad de Flutter

## 📸 Screenshots

_Agrega aquí capturas de pantalla de tu juego_

## 🎯 Roadmap

- [ ] Más niveles
- [ ] Multijugador
- [ ] Logros y trofeos
- [ ] Más items en la tienda
- [ ] Modo historia
- [ ] Soporte para iOS

---

⭐ Si te gusta este proyecto, dale una estrella en GitHub!
