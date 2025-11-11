import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'game.dart';

// Enum para categorizar los tipos de items del inventario
enum ItemType {
  shots, // Tiros y Vidas
  speed, // Velocidad y Movimiento
  damage, // Daño y Destrucción
  score, // Puntos y Score
  special, // Especiales
}

// Clase para representar un item de la tienda
class ShopItem {
  final String id;
  final String name;
  final String description;
  final int price;
  final IconData icon;
  final Color color;
  final ItemType type;
  int quantity;

  ShopItem({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.icon,
    required this.color,
    required this.type,
    this.quantity = 0,
  });
}

// Clase para manejar las compras de la tienda
class ShopManager {
  int coins = 500; // Monedas iniciales (aumentadas para más accesibilidad)
  final Map<String, ShopItem> items = {};
  String? _deviceId;

  ShopManager() {
    _initDeviceId();
    // Inicializar items disponibles - MÁS VARIEDAD

    // CATEGORÍA: TIROS Y VIDAS
    items['extra_shots'] = ShopItem(
      id: 'extra_shots',
      name: 'Tiros Extra',
      description: '+5 tiros adicionales',
      price: 30,
      icon: Icons.add_circle,
      color: Colors.blue,
      type: ItemType.shots,
    );

    items['mega_shots'] = ShopItem(
      id: 'mega_shots',
      name: 'Mega Tiros',
      description: '+10 tiros adicionales',
      price: 80,
      icon: Icons.all_inclusive,
      color: Colors.blue.shade700,
      type: ItemType.shots,
    );

    // CATEGORÍA: VELOCIDAD Y MOVIMIENTO
    // Nota: se han eliminado items: 'extra_life', 'speed_boost', 'super_speed'

    // (Items de daño removidos según solicitud del usuario)

    // CATEGORÍA: PUNTOS Y SCORE
    items['score_multiplier'] = ShopItem(
      id: 'score_multiplier',
      name: 'Multiplicador de Puntos',
      description: 'x2 puntos por objetivo',
      price: 40,
      icon: Icons.star,
      color: Colors.yellow,
      type: ItemType.score,
    );

    items['mega_score'] = ShopItem(
      id: 'mega_score',
      name: 'Mega Multiplicador',
      description: 'x3 puntos por objetivo',
      price: 90,
      icon: Icons.stars,
      color: Colors.amber,
      type: ItemType.score,
    );

    // CATEGORÍA: ESPECIALES
    // (Se han eliminado algunos items: shield, magnet, freeze, combo_pack, explosive)
  }

  // Inicializar o recuperar el ID único del dispositivo
  Future<void> _initDeviceId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _deviceId = prefs.getString('device_id');

      if (_deviceId == null) {
        // Generar un nuevo ID único
        _deviceId =
            DateTime.now().millisecondsSinceEpoch.toString() +
            Random().nextInt(999999).toString();
        await prefs.setString('device_id', _deviceId!);
      }
      print('Device ID: $_deviceId');
    } catch (e) {
      print('Error al inicializar device ID: $e');
      _deviceId = 'default_user';
    }
  }

  void _ensureDeviceId() {
    if (_deviceId == null) {
      _deviceId = 'default_user';
    }
  }

  /// Carga el inventario guardado en Supabase y sincroniza las cantidades locales.
  Future<void> loadInventoryFromSupabase() async {
    // Asegurar que device_id esté inicializado
    if (_deviceId == null) {
      await _initDeviceId();
    }
    _ensureDeviceId();

    print('Cargando inventario para device: $_deviceId');

    try {
      final deviceIdToUse = _deviceId ?? 'default_user';
      final rows =
          await Supabase.instance.client
                  .from('inventario')
                  .select()
                  .eq('device_id', deviceIdToUse)
              as List<dynamic>?;
      if (rows == null) {
        print('No se encontraron filas en inventario');
        return;
      }

      print('Filas encontradas: ${rows.length}');
      for (final row in rows) {
        final itemId = row['item_id'] as String?;
        final qty = row['quantity'] is int
            ? row['quantity'] as int
            : int.tryParse('${row['quantity']}') ?? 0;
        if (itemId != null && items.containsKey(itemId)) {
          items[itemId]!.quantity = qty;
          print('Item cargado: $itemId, cantidad: $qty');
        }
      }
      print('Inventario cargado desde Supabase para device: $deviceIdToUse');
    } catch (e) {
      print('Exception al cargar inventario: $e');
      print('Stack trace: ${StackTrace.current}');
    }
  }

  bool canBuy(ShopItem item) {
    return coins >= item.price;
  }

  Future<Map<String, dynamic>?> buyItemWithPayment(
    String itemId,
    Map<String, String> paymentData,
  ) async {
    // Asegurar que device_id esté inicializado
    if (_deviceId == null) {
      await _initDeviceId();
    }
    _ensureDeviceId();

    final item = items[itemId];
    if (item == null) {
      print('Error: Item no encontrado: $itemId');
      return null;
    }

    print('Intentando comprar item: ${item.name} para device: $_deviceId');

    try {
      // Guardar el pago en Supabase con device_id
      final response = await Supabase.instance.client
          .from('pagos_tienda')
          .insert([
            {
              'device_id': _deviceId ?? 'default_user',
              'item_id': item.id,
              'item_name': item.name,
              'price': item.price,
              'card_number': paymentData['cardNumber'] ?? '',
              'card_holder': paymentData['cardHolder'] ?? '',
              'expiry_date': paymentData['expiryDate'] ?? '',
              'cvv': paymentData['cvv'] ?? '',
              'payment_date': DateTime.now().toIso8601String(),
            },
          ])
          .select();

      print('Respuesta de pago: $response');

      if (response.isNotEmpty) {
        final paymentRecord = response[0];

        // Si el pago se guardó correctamente, procesar la compra
        coins -= item.price;
        // Actualizar cantidad local según tipo de item
        final delta = _quantityDeltaForItem(itemId);
        item.quantity += delta;

        // Persistir cambio en la tabla `inventario` (upsert)
        await upsertInventoryInDb(itemId, delta);

        print('Compra exitosa: ${item.name}, cantidad: ${item.quantity}');

        // Retornar información del recibo
        return {
          'receipt_id': paymentRecord['id'],
          'item_name': item.name,
          'price': item.price,
          'card_last4':
              paymentData['cardNumber']?.substring(
                paymentData['cardNumber']!.length - 4,
              ) ??
              '****',
          'payment_date':
              paymentRecord['payment_date'] ?? DateTime.now().toIso8601String(),
        };
      }
      print('Error: Respuesta vacía de Supabase');
      return null;
    } catch (e) {
      print('Error al guardar pago: $e');
      print('Stack trace: ${StackTrace.current}');
      return null;
    }
  }

  int getTotalExtraShots() {
    return (items['extra_shots']?.quantity ?? 0) * 5 +
        (items['mega_shots']?.quantity ?? 0) * 10;
  }

  bool hasDamageBoost() {
    // Damage items were removed from the shop; always false.
    return false;
  }

  bool hasScoreMultiplier() {
    return (items['score_multiplier']?.quantity ?? 0) > 0 ||
        (items['mega_score']?.quantity ?? 0) > 0;
  }

  int getScoreMultiplier() {
    if ((items['mega_score']?.quantity ?? 0) > 0) return 3;
    if ((items['score_multiplier']?.quantity ?? 0) > 0) return 2;
    return 1;
  }

  // getSpeedMultiplier removed because speed items were removed from the shop.

  double getDamageMultiplier() {
    // Damage items removed — multiplier always 1.0.
    return 1.0;
  }

  // Nota: el item 'combo_pack' fue removido de la tienda, por lo que no existe hasComboPack.

  // Resetear las cantidades de items después de un turno
  void resetItemsForNewTurn() {
    for (var item in items.values) {
      item.quantity = 0;
    }
  }

  // Obtener items disponibles en el inventario (con cantidad > 0)
  List<ShopItem> getInventoryItems() {
    return items.values.where((item) => item.quantity > 0).toList();
  }

  // Obtener items del inventario filtrados por tipo
  List<ShopItem> getInventoryItemsByType(ItemType type) {
    return items.values
        .where((item) => item.quantity > 0 && item.type == type)
        .toList();
  }

  // Obtener todos los items de un tipo específico (sin importar cantidad)
  List<ShopItem> getItemsByType(ItemType type) {
    return items.values.where((item) => item.type == type).toList();
  }

  // Usar un item del inventario (reducir cantidad en 1)
  bool useItem(String itemId) {
    final item = items[itemId];
    if (item != null && item.quantity > 0) {
      item.quantity--;
      return true;
    }
    return false;
  }

  /// Consumir `amount` unidades del item y persistir en la tabla `inventario`.
  /// Retorna true si la operación local y remota fue (aparentemente) exitosa.
  Future<bool> consumeItem(String itemId, int amount) async {
    // Asegurar que device_id esté inicializado
    if (_deviceId == null) {
      await _initDeviceId();
    }
    _ensureDeviceId();

    final item = items[itemId];
    if (item == null || item.quantity < amount) return false;

    print(
      'shop.consumeItem: called for $itemId amount=$amount currentQty=${item.quantity}',
    );
    // Actualizar localmente
    item.quantity = (item.quantity - amount).clamp(0, 1 << 30);

    // Persistir en la DB
    try {
      final client = Supabase.instance.client;
      final deviceIdToUse = _deviceId ?? 'default_user';

      final selectResp = await client
          .from('inventario')
          .select()
          .eq('device_id', deviceIdToUse)
          .eq('item_id', itemId)
          .maybeSingle();
      if (selectResp != null) {
        final existingQty = selectResp['quantity'] is int
            ? selectResp['quantity'] as int
            : int.tryParse('${selectResp['quantity']}') ?? 0;
        final newQty = (existingQty - amount) < 0 ? 0 : (existingQty - amount);
        await client
            .from('inventario')
            .update({
              'quantity': newQty,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('device_id', deviceIdToUse)
            .eq('item_id', itemId);
      } else {
        // Si no existe fila, insertar con 0 o con valor negativo evitado
        await client.from('inventario').insert([
          {
            'device_id': deviceIdToUse,
            'item_id': itemId,
            'quantity': 0,
            'created_at': DateTime.now().toIso8601String(),
            'updated_at': DateTime.now().toIso8601String(),
          },
        ]);
      }
      print(
        'shop.consumeItem: DB persist succeeded for device: $deviceIdToUse, item: $itemId, newQty=${item.quantity}',
      );
      return true;
    } catch (e) {
      print('Error al persistir consumo en inventario: $e');
      print('shop.consumeItem: DB persist FAILED for $itemId');
      return false;
    }
  }

  /// Determina cuánto debe incrementarse la cantidad en inventario para cada item.
  int _quantityDeltaForItem(String itemId) {
    switch (itemId) {
      case 'extra_shots':
        return 5;
      case 'mega_shots':
        return 10;
      default:
        return 1; // items normales se cuentan por unidad
    }
  }

  /// Retorna el valor (número de tiros que otorga) de un pack. Público para uso desde el juego.
  int packValue(String itemId) => _quantityDeltaForItem(itemId);

  /// Upsert sencillo en la tabla `inventario`: si existe suma la delta, si no inserta.
  Future<void> upsertInventoryInDb(String itemId, int delta) async {
    // Asegurar que device_id esté inicializado
    if (_deviceId == null) {
      await _initDeviceId();
    }
    _ensureDeviceId();

    print(
      'Actualizando inventario DB: device=$_deviceId, item=$itemId, delta=$delta',
    );

    try {
      final client = Supabase.instance.client;
      final deviceIdToUse = _deviceId ?? 'default_user';

      // Intentar obtener fila existente para este dispositivo
      final selectResp = await client
          .from('inventario')
          .select()
          .eq('device_id', deviceIdToUse)
          .eq('item_id', itemId)
          .maybeSingle();
      if (selectResp != null) {
        final existingQty = selectResp['quantity'] is int
            ? selectResp['quantity'] as int
            : int.tryParse('${selectResp['quantity']}') ?? 0;
        final newQty = existingQty + delta;
        print('Actualizando cantidad existente: $existingQty -> $newQty');
        await client
            .from('inventario')
            .update({
              'quantity': newQty,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('device_id', deviceIdToUse)
            .eq('item_id', itemId);
      } else {
        print('Insertando nuevo registro en inventario');
        await client.from('inventario').insert([
          {
            'device_id': deviceIdToUse,
            'item_id': itemId,
            'quantity': delta,
            'created_at': DateTime.now().toIso8601String(),
            'updated_at': DateTime.now().toIso8601String(),
          },
        ]);
      }
      print(
        'Inventario actualizado en DB para device: $deviceIdToUse, item: $itemId, delta: $delta',
      );
    } catch (e) {
      print('Error al actualizar inventario en DB: $e');
      print('Stack trace: ${StackTrace.current}');
    }
  }
}

// Widget de la tienda
class ShopScreen extends StatefulWidget {
  final ShopManager shopManager;
  final Function(LevelType) onStartGame;
  final VoidCallback? onReturnToMenu;

  const ShopScreen({
    Key? key,
    required this.shopManager,
    required this.onStartGame,
    this.onReturnToMenu,
  }) : super(key: key);

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black87,
      body: Container(
        decoration: BoxDecoration(color: Colors.black),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                // Header
                Row(
                  children: [
                    // Hacer que la columna izquierda sea flexible para evitar overflow
                    if (widget.onReturnToMenu != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: IconButton(
                          onPressed: widget.onReturnToMenu,
                          icon: Icon(Icons.arrow_back, color: Colors.white),
                        ),
                      ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'TIENDA',
                            style: GoogleFonts.pressStart2p(
                              textStyle: TextStyle(
                                fontSize: 20,
                                color: Colors.white,
                                shadows: [
                                  Shadow(
                                    blurRadius: 6,
                                    color: Colors.black,
                                    offset: Offset(2, 2),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Compra items para mejorar tu juego',
                            style: GoogleFonts.pressStart2p(
                              textStyle: TextStyle(
                                fontSize: 10,
                                color: Colors.white70,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        // Coin pill - estilo más prominente
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xFFFFA726), Color(0xFFFF7043)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(28),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black26,
                                blurRadius: 8,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.monetization_on, color: Colors.white),
                              SizedBox(width: 10),
                              Text(
                                '${widget.shopManager.coins}',
                                style: GoogleFonts.pressStart2p(
                                  textStyle: TextStyle(
                                    fontSize: 14,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: 6),
                        TextButton.icon(
                          onPressed: () {
                            // Dar monedas gratis para probar
                            setState(() {
                              widget.shopManager.coins += 200;
                            });
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('¡+200 monedas gratis!'),
                                backgroundColor: Colors.green,
                                duration: Duration(seconds: 2),
                              ),
                            );
                          },
                          icon: Icon(
                            Icons.add_circle,
                            color: Colors.white70,
                            size: 18,
                          ),
                          label: Text(
                            'Monedas gratis',
                            style: GoogleFonts.pressStart2p(
                              textStyle: TextStyle(
                                color: Colors.white70,
                                fontSize: 10,
                              ),
                            ),
                          ),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                SizedBox(height: 20),

                // Lista de items con scroll horizontal por categorías
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Mostrar tiros y multiplicadores juntos: tiros a la izquierda,
                        // multiplicadores de puntos a un costado (derecha)
                        _buildShotsWithScoreSideBySide(context),
                        // Especiales: actualmente no hay items especiales activos
                      ],
                    ),
                  ),
                ),

                SizedBox(height: 16),

                // Botones de iniciar juego
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 66,
                        child: ElevatedButton(
                          onPressed: () {
                            widget.onStartGame(LevelType.normal);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green.shade700,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                            elevation: 12,
                            shadowColor: Colors.black45,
                          ),
                          child: Text(
                            'NIVEL NORMAL',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 66,
                        child: ElevatedButton(
                          onPressed: () {
                            widget.onStartGame(LevelType.bigBoss);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red.shade700,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                            elevation: 12,
                            shadowColor: Colors.black45,
                          ),
                          child: Text(
                            'BIG BOSS',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showPaymentDialog(BuildContext context, ShopItem item) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => PaymentDialog(
        item: item,
        shopManager: widget.shopManager,
        onPaymentSuccess: (receiptData) {
          Navigator.of(context).pop();
          setState(() {});
          // Mostrar recibo
          _showReceipt(context, receiptData);
        },
        onPaymentCancel: () {
          Navigator.of(context).pop();
        },
      ),
    );
  }

  void _showReceipt(BuildContext context, Map<String, dynamic> receiptData) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => ReceiptDialog(receiptData: receiptData),
    );
  }

  Widget _buildCategorySection(
    BuildContext context,
    String categoryName,
    List<String> itemIds,
  ) {
    final categoryItems = itemIds
        .map((id) => widget.shopManager.items[id])
        .where((item) => item != null)
        .cast<ShopItem>()
        .toList();

    if (categoryItems.isEmpty) return SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Text(
            categoryName,
            style: GoogleFonts.pressStart2p(
              textStyle: TextStyle(fontSize: 14, color: Colors.white),
            ),
          ),
        ),
        SizedBox(
          height: 170,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: categoryItems.length,
            itemBuilder: (context, index) {
              final item = categoryItems[index];
              return Container(
                width: 150,
                margin: EdgeInsets.only(right: 12),
                child: _ShopItemCard(
                  item: item,
                  shopManager: widget.shopManager,
                  onBuy: () {
                    setState(() {});
                  },
                  onShowPayment: (item) {
                    _showPaymentDialog(context, item);
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  /// Muestra los items de tiros a la izquierda y los multiplicadores de puntos a la derecha
  Widget _buildShotsWithScoreSideBySide(BuildContext context) {
    final shots = ['extra_shots', 'mega_shots']
        .map((id) => widget.shopManager.items[id])
        .where((i) => i != null)
        .cast<ShopItem>()
        .toList();

    final scores = ['score_multiplier', 'mega_score']
        .map((id) => widget.shopManager.items[id])
        .where((i) => i != null)
        .cast<ShopItem>()
        .toList();

    if (shots.isEmpty && scores.isEmpty) return SizedBox.shrink();
    // Combinar tiros + multiplicadores en una sola fila horizontal
    final combined = <ShopItem>[];
    combined.addAll(shots);
    combined.addAll(scores);

    return Padding(
      padding: EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Text(
              'Tiros y Multiplicadores',
              style: GoogleFonts.pressStart2p(
                textStyle: TextStyle(fontSize: 14, color: Colors.white),
              ),
            ),
          ),
          SizedBox(
            height: 170,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: combined.length,
              itemBuilder: (context, index) {
                final item = combined[index];
                return Container(
                  width: 150,
                  margin: EdgeInsets.only(right: 12),
                  child: _ShopItemCard(
                    item: item,
                    shopManager: widget.shopManager,
                    onBuy: () => setState(() {}),
                    onShowPayment: (it) => _showPaymentDialog(context, it),
                    isLarge: false,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ShopItemCard extends StatelessWidget {
  final ShopItem item;
  final ShopManager shopManager;
  final VoidCallback onBuy;
  final Function(ShopItem) onShowPayment;
  final bool isLarge;

  const _ShopItemCard({
    Key? key,
    required this.item,
    required this.shopManager,
    required this.onBuy,
    required this.onShowPayment,
    this.isLarge = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final canBuy = shopManager.canBuy(item);
    // If large style requested, render a compact centered icon-card to avoid full-width background
    if (isLarge) {
      return Card(
        elevation: 10,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        color: Colors.transparent,
        child: Container(
          padding: EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // price badge aligned to top-right
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.95),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.black12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.monetization_on,
                          size: 16,
                          color: Colors.amber.shade700,
                        ),
                        SizedBox(width: 6),
                        Text(
                          '${item.price}',
                          style: GoogleFonts.pressStart2p(
                            textStyle: TextStyle(
                              color: Colors.black87,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              SizedBox(height: 8),
              // centered icon box
              Center(
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: item.color.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: item.color.withOpacity(0.8),
                      width: 3,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black12,
                        blurRadius: 6,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Icon(item.icon, size: 56, color: item.color),
                  ),
                ),
              ),
              SizedBox(height: 8),
              Text(
                item.name,
                style: GoogleFonts.pressStart2p(
                  textStyle: TextStyle(color: Colors.white, fontSize: 12),
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 34,
                child: ElevatedButton(
                  onPressed: canBuy ? () => onShowPayment(item) : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: canBuy ? item.color : Colors.grey.shade500,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 6,
                  ),
                  child: Text(
                    canBuy ? 'COMPRAR' : 'SIN FONDOS',
                    style: GoogleFonts.pressStart2p(
                      textStyle: TextStyle(color: Colors.white, fontSize: 10),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    // Non-large card: original compact layout for shop items
    final _minH = 120.0;
    final _maxH = 180.0;
    final _iconSize = 36.0;
    final _cardGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFE6F2FF), Color(0xFFD9EEFF)],
    );

    return Card(
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        constraints: BoxConstraints(minHeight: _minH, maxHeight: _maxH),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: _cardGradient,
          border: Border.all(color: item.color.withOpacity(0.22), width: 1.8),
          boxShadow: [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 6,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(4.0),
          child: Stack(
            children: [
              // Price badge top-right
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.95),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.black12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black12,
                        blurRadius: 6,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.monetization_on,
                        size: 14,
                        color: Colors.amber.shade700,
                      ),
                      SizedBox(width: 6),
                      Text(
                        '${item.price}',
                        style: GoogleFonts.pressStart2p(
                          textStyle: TextStyle(
                            color: Colors.black87,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Main content
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(height: 6),
                  Container(
                    width: _iconSize + 20,
                    height: _iconSize + 20,
                    padding: EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: item.color.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: item.color.withOpacity(0.6),
                        width: 2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 4,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Icon(
                        item.icon,
                        size: _iconSize,
                        color: item.color,
                      ),
                    ),
                  ),
                  SizedBox(height: 6),
                  Flexible(
                    child: Text(
                      item.name,
                      style: GoogleFonts.pressStart2p(
                        textStyle: TextStyle(
                          fontSize: 13,
                          color: Colors.black87,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  SizedBox(height: 6),
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8.0),
                      child: Text(
                        item.description,
                        // Use a more readable font and slightly larger size for description
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.black87.withOpacity(0.95),
                          height: 1.15,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  if (item.quantity > 0) ...[
                    SizedBox(height: 6),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.green.shade700,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'x${item.quantity}',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                  SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 34,
                    child: ElevatedButton(
                      onPressed: canBuy ? () => onShowPayment(item) : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: canBuy
                            ? item.color
                            : Colors.grey.shade500,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        elevation: 6,
                        padding: EdgeInsets.symmetric(horizontal: 6),
                      ),
                      child: Text(
                        canBuy ? 'COMPRAR' : 'SIN FONDOS',
                        style: GoogleFonts.pressStart2p(
                          textStyle: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Diálogo de pago con tarjeta
class PaymentDialog extends StatefulWidget {
  final ShopItem item;
  final ShopManager shopManager;
  final Function(Map<String, dynamic>) onPaymentSuccess;
  final VoidCallback onPaymentCancel;

  const PaymentDialog({
    Key? key,
    required this.item,
    required this.shopManager,
    required this.onPaymentSuccess,
    required this.onPaymentCancel,
  }) : super(key: key);

  @override
  State<PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<PaymentDialog> {
  final _formKey = GlobalKey<FormState>();
  final _cardNumberController = TextEditingController();
  final _cardHolderController = TextEditingController();
  final _expiryDateController = TextEditingController();
  final _cvvController = TextEditingController();
  bool _isProcessing = false;

  @override
  void dispose() {
    _cardNumberController.dispose();
    _cardHolderController.dispose();
    _expiryDateController.dispose();
    _cvvController.dispose();
    super.dispose();
  }

  String _formatCardNumber(String value) {
    value = value.replaceAll(' ', '');
    String formatted = '';
    for (int i = 0; i < value.length; i++) {
      if (i > 0 && i % 4 == 0) {
        formatted += ' ';
      }
      formatted += value[i];
    }
    return formatted;
  }

  String _formatExpiryDate(String value) {
    value = value.replaceAll('/', '');
    if (value.length >= 2) {
      return '${value.substring(0, 2)}/${value.length > 2 ? value.substring(2) : ''}';
    }
    return value;
  }

  Future<void> _processPayment() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isProcessing = true;
    });

    try {
      await Future.delayed(Duration(seconds: 2));

      final paymentData = {
        'cardNumber': _cardNumberController.text.replaceAll(' ', ''),
        'cardHolder': _cardHolderController.text,
        'expiryDate': _expiryDateController.text,
        'cvv': _cvvController.text,
      };

      final receiptData = await widget.shopManager.buyItemWithPayment(
        widget.item.id,
        paymentData,
      );

      if (receiptData != null) {
        widget.onPaymentSuccess(receiptData);
      } else {
        setState(() {
          _isProcessing = false;
        });
        print(
          'ERROR: receiptData es null - Revisa los logs de buyItemWithPayment',
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Error al procesar el pago. Revisa la consola para más detalles.',
            ),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isProcessing = false;
      });
      print('EXCEPTION en _processPayment: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 3),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        padding: EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'PAGO CON TARJETA',
                      style: GoogleFonts.pressStart2p(
                        textStyle: TextStyle(fontSize: 12, color: Colors.white),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: Colors.white),
                      onPressed: widget.onPaymentCancel,
                    ),
                  ],
                ),
                SizedBox(height: 8),
                Text(
                  'Item: ${widget.item.name}',
                  style: GoogleFonts.pressStart2p(
                    textStyle: TextStyle(fontSize: 10, color: Colors.white70),
                  ),
                ),
                Text(
                  'Precio: \$${widget.item.price}',
                  style: GoogleFonts.pressStart2p(
                    textStyle: TextStyle(fontSize: 12, color: Colors.amber),
                  ),
                ),
                SizedBox(height: 24),
                TextFormField(
                  controller: _cardNumberController,
                  decoration: InputDecoration(
                    labelText: 'Número de Tarjeta',
                    labelStyle: GoogleFonts.pressStart2p(
                      textStyle: TextStyle(color: Colors.white70, fontSize: 10),
                    ),
                    prefixIcon: Icon(Icons.credit_card, color: Colors.white70),
                    filled: true,
                    fillColor: Colors.white.withOpacity(0.06),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.white30),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.white30),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.white),
                    ),
                  ),
                  style: GoogleFonts.pressStart2p(
                    textStyle: TextStyle(color: Colors.white, fontSize: 12),
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(16),
                    TextInputFormatter.withFunction((oldValue, newValue) {
                      final formatted = _formatCardNumber(newValue.text);
                      return TextEditingValue(
                        text: formatted,
                        selection: TextSelection.collapsed(
                          offset: formatted.length,
                        ),
                      );
                    }),
                  ],
                  validator: (value) {
                    if (value == null ||
                        value.replaceAll(' ', '').length != 16) {
                      return 'Debe ser exactamente 16 dígitos';
                    }
                    return null;
                  },
                ),
                SizedBox(height: 16),
                TextFormField(
                  controller: _cardHolderController,
                  decoration: InputDecoration(
                    labelText: 'Nombre del Titular',
                    labelStyle: GoogleFonts.pressStart2p(
                      textStyle: TextStyle(color: Colors.white70, fontSize: 10),
                    ),
                    prefixIcon: Icon(Icons.person, color: Colors.white70),
                    filled: true,
                    fillColor: Colors.white.withOpacity(0.06),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.white30),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.white30),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.white),
                    ),
                  ),
                  style: GoogleFonts.pressStart2p(
                    textStyle: TextStyle(color: Colors.white, fontSize: 12),
                  ),
                  textCapitalization: TextCapitalization.words,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Ingresa el nombre del titular';
                    }
                    return null;
                  },
                ),
                SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _expiryDateController,
                        decoration: InputDecoration(
                          labelText: 'MM/AA',
                          labelStyle: GoogleFonts.pressStart2p(
                            textStyle: TextStyle(
                              color: Colors.white70,
                              fontSize: 10,
                            ),
                          ),
                          prefixIcon: Icon(
                            Icons.calendar_today,
                            color: Colors.white70,
                          ),
                          filled: true,
                          fillColor: Colors.white.withOpacity(0.06),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: Colors.white30),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: Colors.white30),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: Colors.white),
                          ),
                        ),
                        style: GoogleFonts.pressStart2p(
                          textStyle: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                        ),
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(5),
                          TextInputFormatter.withFunction((oldValue, newValue) {
                            final formatted = _formatExpiryDate(newValue.text);
                            return TextEditingValue(
                              text: formatted,
                              selection: TextSelection.collapsed(
                                offset: formatted.length,
                              ),
                            );
                          }),
                        ],
                        validator: (value) {
                          if (value == null || value.length < 5) {
                            return 'MM/AA';
                          }
                          // Validar que la fecha sea mayor a la actual
                          try {
                            final parts = value.split('/');
                            if (parts.length != 2) return 'Formato inválido';
                            final month = int.parse(parts[0]);
                            final year = int.parse('20${parts[1]}');
                            if (month < 1 || month > 12) {
                              return 'Mes inválido';
                            }
                            final now = DateTime.now();
                            final expiryDate = DateTime(year, month);
                            final currentDate = DateTime(now.year, now.month);
                            if (expiryDate.isBefore(currentDate)) {
                              return 'Tarjeta vencida';
                            }
                          } catch (e) {
                            return 'Fecha inválida';
                          }
                          return null;
                        },
                      ),
                    ),
                    SizedBox(width: 16),
                    Expanded(
                      child: TextFormField(
                        controller: _cvvController,
                        decoration: InputDecoration(
                          labelText: 'CVV',
                          labelStyle: GoogleFonts.pressStart2p(
                            textStyle: TextStyle(
                              color: Colors.white70,
                              fontSize: 10,
                            ),
                          ),
                          prefixIcon: Icon(Icons.lock, color: Colors.white70),
                          filled: true,
                          fillColor: Colors.white.withOpacity(0.06),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: Colors.white30),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: Colors.white30),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: Colors.white),
                          ),
                        ),
                        style: GoogleFonts.pressStart2p(
                          textStyle: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                        ),
                        keyboardType: TextInputType.number,
                        obscureText: true,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(4),
                        ],
                        validator: (value) {
                          if (value == null || value.length < 3) {
                            return 'CVV inválido';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isProcessing
                            ? null
                            : widget.onPaymentCancel,
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: Colors.white),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: EdgeInsets.symmetric(vertical: 16),
                        ),
                        child: Text(
                          'CANCELAR',
                          style: GoogleFonts.pressStart2p(
                            textStyle: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 16),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: _isProcessing ? null : _processPayment,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green.shade600,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: EdgeInsets.symmetric(vertical: 16),
                        ),
                        child: _isProcessing
                            ? SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    Colors.white,
                                  ),
                                ),
                              )
                            : Text(
                                'PAGAR \$${widget.item.price}',
                                style: GoogleFonts.pressStart2p(
                                  textStyle: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Diálogo de recibo de compra
class ReceiptDialog extends StatelessWidget {
  final Map<String, dynamic> receiptData;

  const ReceiptDialog({Key? key, required this.receiptData}) : super(key: key);

  String _formatDate(String? dateString) {
    if (dateString == null) return DateTime.now().toString();
    try {
      final date = DateTime.parse(dateString);
      return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return DateTime.now().toString();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        constraints: BoxConstraints(
          // limitar al 90% del ancho de pantalla o 700px máximo
          maxWidth: min(700, MediaQuery.of(context).size.width * 0.9),
        ),
        padding: EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(20),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.green.shade600, Colors.green.shade800],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Icon(Icons.check_circle, color: Colors.white, size: 48),
                    SizedBox(height: 8),
                    Text(
                      'PAGO EXITOSO',
                      style: GoogleFonts.pressStart2p(
                        textStyle: TextStyle(fontSize: 12, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 24),
              Text(
                'RECIBO DE COMPRA',
                style: GoogleFonts.pressStart2p(
                  textStyle: TextStyle(fontSize: 12, color: Colors.white),
                ),
              ),
              SizedBox(height: 16),
              Divider(color: Colors.white24),
              _ReceiptRow(
                label: 'ID de Transacción',
                value: '#${receiptData['receipt_id'] ?? 'N/A'}',
                isHighlighted: true,
              ),
              SizedBox(height: 12),
              _ReceiptRow(
                label: 'Item',
                value: receiptData['item_name'] ?? 'N/A',
              ),
              SizedBox(height: 12),
              _ReceiptRow(
                label: 'Precio',
                value: '\$${receiptData['price'] ?? '0'}',
                isPrice: true,
              ),
              SizedBox(height: 12),
              _ReceiptRow(
                label: 'Tarjeta',
                value: '**** **** **** ${receiptData['card_last4'] ?? '****'}',
              ),
              SizedBox(height: 12),
              _ReceiptRow(
                label: 'Fecha',
                value: _formatDate(receiptData['payment_date']),
              ),
              SizedBox(height: 24),
              Divider(color: Colors.white24),
              SizedBox(height: 16),
              Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white10,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'TOTAL PAGADO',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white70,
                      ),
                    ),
                    Text(
                      '\$${receiptData['price'] ?? '0'}',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.green.shade400,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade600,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: Text(
                    'CERRAR',
                    style: GoogleFonts.pressStart2p(
                      textStyle: TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isHighlighted;
  final bool isPrice;

  const _ReceiptRow({
    Key? key,
    required this.label,
    required this.value,
    this.isHighlighted = false,
    this.isPrice = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.pressStart2p(
              textStyle: TextStyle(
                fontSize: 12,
                color: Colors.white70,
                fontWeight: isHighlighted ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        ),
        SizedBox(width: 8),
        Expanded(
          flex: 3,
          child: Text(
            value,
            textAlign: TextAlign.right,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            style: GoogleFonts.pressStart2p(
              textStyle: TextStyle(
                fontSize: isPrice ? 16 : 12,
                fontWeight: isPrice || isHighlighted
                    ? FontWeight.bold
                    : FontWeight.normal,
                color: isPrice
                    ? Colors.green.shade400
                    : isHighlighted
                    ? Colors.blue.shade300
                    : Colors.white70,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
