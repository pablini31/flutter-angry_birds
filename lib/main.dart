import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vector_math/vector_math_64.dart' as vm;

import 'components/game.dart';
import 'components/shop.dart';
import 'components/shop_arcade.dart';
import 'components/shop_in_game.dart';

import 'package:flutter/services.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersive);

  await Supabase.initialize(
    url: 'https://dftxwwgkfdqwfohhyqkh.supabase.co',
    anonKey:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImRmdHh3d2drZmRxd2ZvaGh5cWtoIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjE2NTQzNjYsImV4cCI6MjA3NzIzMDM2Nn0.GFZw_Gw2KYWWSI41DA8vEfZTc14vzi5f4YoJhkCYIjc',
  );

  runApp(MaterialApp(debugShowCheckedModeBanner: false, home: _GameWrapper()));
}

class _GameWrapper extends StatefulWidget {
  @override
  State<_GameWrapper> createState() => _GameWrapperState();
}

class _GameWrapperState extends State<_GameWrapper> {
  final ShopManager _shopManager = ShopManager();
  MyPhysicsGame? _game;
  bool _showShop = false;
  bool _showMainMenu = true;
  bool _showScores = false;
  bool _bossUnlocked = false;

  @override
  void initState() {
    super.initState();
    _shopManager.loadInventoryFromSupabase();
    _checkBossUnlocked();
  }

  Future<void> _checkBossUnlocked() async {
    try {
      final response = await Supabase.instance.client
          .from('player_progress')
          .select('easy_level_completed')
          .maybeSingle();

      if (response != null && response['easy_level_completed'] == true) {
        setState(() {
          _bossUnlocked = true;
        });
      }
    } catch (e) {
      print('Error al verificar progreso: $e');
    }
  }

  Future<void> _markEasyLevelCompleted() async {
    try {
      await Supabase.instance.client.from('player_progress').upsert({
        'easy_level_completed': true,
        'updated_at': DateTime.now().toIso8601String(),
      });

      setState(() {
        _bossUnlocked = true;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('¡Nivel Boss desbloqueado!'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      print('Error al guardar progreso: $e');
    }
  }

  void _startGame(LevelType levelType) {
    if (levelType == LevelType.bigBoss && !_bossUnlocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('¡Debes completar el nivel fácil primero!'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    setState(() {
      _showShop = false;
      _showMainMenu = false;
      _showScores = false;
      _game = MyPhysicsGame(
        shopManager: _shopManager,
        levelType: levelType,
        onEasyLevelCompleted: levelType == LevelType.normal
            ? _markEasyLevelCompleted
            : null,
      );
    });
  }

  void _returnToShop() {
    _shopManager.resetItemsForNewTurn();
    setState(() {
      _showShop = true;
      _game = null;
    });
  }

  void _goToMainMenu() {
    _shopManager.resetItemsForNewTurn();
    setState(() {
      _showMainMenu = true;
      _showShop = false;
      _game = null;
    });
  }

  void _openScores() {
    setState(() {
      _showScores = true;
      _showMainMenu = false;
      _showShop = false;
      _game = null;
    });
  }

  void _closeScores() {
    setState(() {
      _showScores = false;
      _showMainMenu = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_showMainMenu) {
      return MainMenuScreen(
        shopManager: _shopManager,
        bossUnlocked: _bossUnlocked,
        onOpenShop: () {
          setState(() {
            _showMainMenu = false;
            _showShop = true;
          });
        },
        onOpenScores: _openScores,
        onStartGame: _startGame,
      );
    }

    if (_showScores) {
      return ScoresScreen(onBack: _closeScores);
    }

    if (_showShop) {
      return ArcadeShopScreen(
        shopManager: _shopManager,
        onStartGame: _startGame,
        onReturnToMenu: _goToMainMenu,
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          GameWidget.controlled(
            gameFactory: () => _game!,
            overlayBuilderMap: {
              'dialog': (context, game) {
                return _SaveScoreDialog(
                  game: game as MyPhysicsGame,
                  onReturnToShop: _returnToShop,
                );
              },
              'inventory': (context, game) {
                return _InventoryOverlay(game: game as MyPhysicsGame);
              },
            },
          ),
          Positioned(
            top: 10,
            left: 10,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  _game?.overlays.add('inventory');
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade700,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 4,
                        offset: Offset(2, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.inventory_2, color: Colors.white, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'INVENTARIO',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 10,
            left: 170,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  try {
                    _game?.pauseEngine();
                  } catch (_) {}

                  showDialog(
                    context: context,
                    barrierDismissible: false,
                    builder: (ctx) => InGameShopOverlay(
                      shopManager: _shopManager,
                      onClose: () {
                        Navigator.of(ctx).pop();
                        try {
                          _game?.resumeEngine();
                        } catch (_) {}
                      },
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: Color(0xFFFFAA00).withOpacity(0.9),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Color(0xFFFFAA00), width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: Color(0xFFFFAA00).withOpacity(0.5),
                        blurRadius: 10,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.shopping_bag, color: Colors.black, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'TIENDA',
                        style: TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Botón volver al menú (abajo a la izquierda)
          Positioned(
            bottom: 10,
            left: 10,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  showDialog(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      backgroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Color(0xFFFF0055), width: 2),
                      ),
                      title: Text(
                        '¿SALIR AL MENÚ?',
                        style: GoogleFonts.orbitron(
                          color: Color(0xFFFF0055),
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      content: Text(
                        'Perderás el progreso actual',
                        style: GoogleFonts.orbitron(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: Text(
                            'CANCELAR',
                            style: GoogleFonts.orbitron(
                              color: Colors.white70,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            _goToMainMenu();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Color(0xFFFF0055),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Text(
                            'SALIR',
                            style: GoogleFonts.orbitron(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: Color(0xFFFF0055).withOpacity(0.9),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Color(0xFFFF0055), width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: Color(0xFFFF0055).withOpacity(0.5),
                        blurRadius: 10,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.home, color: Colors.white, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'MENÚ',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SaveScoreDialog extends StatefulWidget {
  const _SaveScoreDialog({required this.game, this.onReturnToShop});

  final MyPhysicsGame game;
  final VoidCallback? onReturnToShop;

  @override
  State<_SaveScoreDialog> createState() => _SaveScoreDialogState();
}

class _SaveScoreDialogState extends State<_SaveScoreDialog> {
  final _textController = TextEditingController();
  bool _scoreSaved = false; // Evitar guardar múltiples veces

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final won = widget.game.playerWon;
    final score = widget.game.score;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: 400,
        padding: EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(20),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: won ? Colors.green.shade100 : Colors.red.shade100,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  won ? Icons.emoji_events : Icons.sentiment_dissatisfied,
                  size: 64,
                  color: won ? Colors.green.shade700 : Colors.red.shade700,
                ),
              ),
              SizedBox(height: 16),

              Text(
                won ? '¡VICTORIA!' : '¡JUEGO TERMINADO!',
                style: GoogleFonts.pressStart2p(
                  textStyle: TextStyle(
                    fontSize: 20,
                    color: won ? Colors.green.shade400 : Colors.red.shade400,
                  ),
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 8),

              Container(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white10,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.star, color: Colors.amber, size: 24),
                    SizedBox(width: 8),
                    Text(
                      'TU SCORE: $score',
                      style: GoogleFonts.pressStart2p(
                        textStyle: TextStyle(
                          fontSize: 14,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 24),

              Text(
                'INGRESA TU NOMBRE PARA GUARDAR TU SCORE',
                style: GoogleFonts.pressStart2p(
                  textStyle: TextStyle(fontSize: 10, color: Colors.white70),
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 12),

              TextField(
                controller: _textController,
                style: GoogleFonts.pressStart2p(
                  textStyle: TextStyle(color: Colors.white, fontSize: 12),
                ),
                cursorColor: Colors.white,
                decoration: InputDecoration(
                  labelText: 'NOMBRE DEL JUGADOR',
                  labelStyle: GoogleFonts.pressStart2p(
                    textStyle: TextStyle(color: Colors.white70, fontSize: 10),
                  ),
                  hintStyle: GoogleFonts.pressStart2p(
                    textStyle: TextStyle(color: Colors.white54, fontSize: 10),
                  ),
                  prefixIcon: Icon(Icons.person, color: Colors.white70),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.white24),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.white24),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.blueAccent),
                  ),
                  filled: true,
                  fillColor: Colors.white.withOpacity(0.06),
                ),
              ),
              SizedBox(height: 24),

              Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _scoreSaved
                          ? null
                          : () async {
                              if (_textController.text.isNotEmpty) {
                                setState(() {
                                  _scoreSaved = true;
                                });
                                try {
                                  await widget.game.saveScore(
                                    _textController.text,
                                  );
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Score guardado exitosamente',
                                        ),
                                        backgroundColor: Colors.green,
                                        duration: Duration(seconds: 2),
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Error al guardar score: $e',
                                        ),
                                        backgroundColor: Colors.red,
                                        duration: Duration(seconds: 3),
                                      ),
                                    );
                                  }
                                }
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Por favor ingresa tu nombre',
                                    ),
                                    backgroundColor: Colors.orange,
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                              }
                            },
                      icon: Icon(Icons.save),
                      label: Text(
                        'GUARDAR SCORE',
                        style: GoogleFonts.pressStart2p(
                          textStyle: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue.shade600,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 12),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        widget.game.overlays.remove('dialog');
                        await widget.game.reset();
                      },
                      icon: Icon(Icons.refresh),
                      label: Text(
                        'NUEVA RONDA',
                        style: GoogleFonts.pressStart2p(
                          textStyle: TextStyle(
                            color: Colors.blue.shade700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.grey.shade200,
                        foregroundColor: Colors.blue.shade700,
                        padding: EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 12),

                  if (widget.onReturnToShop != null)
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          widget.game.overlays.remove('dialog');
                          widget.onReturnToShop!();
                        },
                        icon: Icon(Icons.shopping_cart),
                        label: Text(
                          'VOLVER A TIENDA',
                          style: GoogleFonts.pressStart2p(
                            textStyle: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue.shade700,
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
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

class _InventoryOverlay extends StatefulWidget {
  final MyPhysicsGame game;

  const _InventoryOverlay({required this.game});

  @override
  State<_InventoryOverlay> createState() => _InventoryOverlayState();
}

class _InventoryOverlayState extends State<_InventoryOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _glowController;

  @override
  void initState() {
    super.initState();
    _glowController = AnimationController(
      duration: Duration(milliseconds: 2000),
      vsync: this,
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _glowController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shopManager = widget.game.shopManager;
    if (shopManager == null) {
      return SizedBox.shrink();
    }

    final inventoryItems = shopManager.getInventoryItems();

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withOpacity(0.85),
            Color(0xFF0A0E27).withOpacity(0.95),
          ],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            // Header estilo arcade
            Container(
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: Color(0xFF00F0FF), width: 2),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Color(0xFF00F0FF).withOpacity(0.3),
                    blurRadius: 10,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Color(0xFF00F0FF).withOpacity(0.2),
                      border: Border.all(color: Color(0xFF00F0FF), width: 2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Icon(
                      Icons.inventory_2,
                      color: Color(0xFF00F0FF),
                      size: 24,
                    ),
                  ),
                  SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      'ARSENAL',
                      style: GoogleFonts.orbitron(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF00F0FF),
                        letterSpacing: 4,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => widget.game.overlays.remove('inventory'),
                    child: Container(
                      padding: EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Color(0xFFFF0055).withOpacity(0.2),
                        border: Border.all(color: Color(0xFFFF0055), width: 2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Icon(
                        Icons.close,
                        color: Color(0xFFFF0055),
                        size: 24,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Contenido
            Expanded(
              child: inventoryItems.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedBuilder(
                            animation: _glowController,
                            builder: (context, child) {
                              return Container(
                                padding: EdgeInsets.all(30),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: Color(0xFF555555).withOpacity(
                                      0.5 + _glowController.value * 0.3,
                                    ),
                                    width: 2,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  Icons.inventory_2_outlined,
                                  size: 80,
                                  color: Color(0xFF555555),
                                ),
                              );
                            },
                          ),
                          SizedBox(height: 24),
                          Text(
                            'ARSENAL VACÍO',
                            style: GoogleFonts.orbitron(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF555555),
                              letterSpacing: 2,
                            ),
                          ),
                          SizedBox(height: 12),
                          Text(
                            'Visita la tienda para equiparte',
                            style: GoogleFonts.orbitron(
                              fontSize: 14,
                              color: Color(0xFF888888),
                            ),
                          ),
                        ],
                      ),
                    )
                  : GridView.builder(
                      padding: EdgeInsets.all(20),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        childAspectRatio: 1.1,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                      ),
                      itemCount: inventoryItems.length,
                      itemBuilder: (context, index) {
                        final item = inventoryItems[index];
                        return _ArcadeInventoryCard(
                          item: item,
                          onUse: () async {
                            final ok = await widget.game.useItem(item.id);
                            if (ok) {
                              setState(() {});
                              widget.game.overlays.remove('inventory');
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '${item.name} ACTIVADO',
                                    style: GoogleFonts.orbitron(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  backgroundColor: item.color,
                                  duration: Duration(seconds: 1),
                                ),
                              );
                            }
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArcadeInventoryCard extends StatefulWidget {
  final ShopItem item;
  final VoidCallback onUse;

  const _ArcadeInventoryCard({required this.item, required this.onUse});

  @override
  State<_ArcadeInventoryCard> createState() => _ArcadeInventoryCardState();
}

class _ArcadeInventoryCardState extends State<_ArcadeInventoryCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) {
        setState(() => _isPressed = false);
        if (widget.item.quantity > 0) widget.onUse();
      },
      onTapCancel: () => setState(() => _isPressed = false),
      child: AnimatedBuilder(
        animation: _pulseController,
        builder: (context, child) {
          return AnimatedContainer(
            duration: Duration(milliseconds: 100),
            transform: vm.Matrix4.identity()..scale(_isPressed ? 0.95 : 1.0),
            decoration: BoxDecoration(
              color: Colors.black,
              border: Border.all(
                color: widget.item.color.withOpacity(
                  0.6 + _pulseController.value * 0.4,
                ),
                width: 3,
              ),
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: widget.item.color.withOpacity(
                    0.3 + _pulseController.value * 0.2,
                  ),
                  blurRadius: 15,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Stack(
              children: [
                // Barra lateral de color
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: 6,
                  child: Container(
                    decoration: BoxDecoration(
                      color: widget.item.color,
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(5),
                        bottomLeft: Radius.circular(5),
                      ),
                    ),
                  ),
                ),

                // Badge de cantidad
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: widget.item.color,
                      borderRadius: BorderRadius.circular(4),
                      boxShadow: [
                        BoxShadow(
                          color: widget.item.color.withOpacity(0.5),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                    child: Text(
                      'x${widget.item.quantity}',
                      style: GoogleFonts.orbitron(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
                      ),
                    ),
                  ),
                ),

                // Contenido principal
                Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Icono
                      Container(
                        padding: EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: widget.item.color.withOpacity(0.15),
                          border: Border.all(
                            color: widget.item.color.withOpacity(0.5),
                            width: 2,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          widget.item.icon,
                          color: widget.item.color,
                          size: 40,
                        ),
                      ),

                      SizedBox(height: 12),

                      // Nombre
                      Text(
                        widget.item.name.toUpperCase(),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.orbitron(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: widget.item.color,
                          letterSpacing: 1,
                        ),
                      ),

                      SizedBox(height: 8),

                      // Botón de uso
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: widget.item.quantity > 0
                              ? widget.item.color.withOpacity(0.2)
                              : Colors.grey.withOpacity(0.1),
                          border: Border.all(
                            color: widget.item.quantity > 0
                                ? widget.item.color
                                : Colors.grey,
                            width: 2,
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.flash_on,
                              color: widget.item.quantity > 0
                                  ? widget.item.color
                                  : Colors.grey,
                              size: 16,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'USAR',
                              style: GoogleFonts.orbitron(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: widget.item.quantity > 0
                                    ? widget.item.color
                                    : Colors.grey,
                                letterSpacing: 2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class MainMenuScreen extends StatefulWidget {
  final ShopManager shopManager;
  final bool bossUnlocked;
  final VoidCallback onOpenShop;
  final VoidCallback onOpenScores;
  final Function(LevelType) onStartGame;

  const MainMenuScreen({
    Key? key,
    required this.shopManager,
    required this.bossUnlocked,
    required this.onOpenShop,
    required this.onOpenScores,
    required this.onStartGame,
  }) : super(key: key);

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.08).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0A0E27), Color(0xFF1A1F3A), Color(0xFF0F1419)],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(child: CustomPaint(painter: ArcadeGridPainter())),

              Center(
                child: SingleChildScrollView(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ScaleTransition(
                          scale: _pulseAnimation,
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 32,
                              vertical: 16,
                            ),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: Color(0xFF00F0FF),
                                width: 3,
                              ),
                              borderRadius: BorderRadius.circular(8),
                              boxShadow: [
                                BoxShadow(
                                  color: Color(0xFF00F0FF).withOpacity(0.5),
                                  blurRadius: 20,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            child: Text(
                              'SPACE\nBLASTER',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.orbitron(
                                fontSize: 42,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF00F0FF),
                                height: 1.1,
                                shadows: [
                                  Shadow(
                                    color: Color(0xFF00F0FF),
                                    blurRadius: 10,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        SizedBox(height: 60),

                        _buildArcadeButton(
                          label: 'NIVEL FÁCIL',
                          icon: Icons.play_arrow_rounded,
                          color: Color(0xFF00FF88),
                          onPressed: () => widget.onStartGame(LevelType.normal),
                        ),

                        SizedBox(height: 20),

                        _buildArcadeButton(
                          label: widget.bossUnlocked
                              ? 'NIVEL BOSS'
                              : 'BLOQUEADO',
                          icon: widget.bossUnlocked
                              ? Icons.flash_on
                              : Icons.lock,
                          color: widget.bossUnlocked
                              ? Color(0xFFFF0055)
                              : Color(0xFF555555),
                          onPressed: widget.bossUnlocked
                              ? () => widget.onStartGame(LevelType.bigBoss)
                              : null,
                          locked: !widget.bossUnlocked,
                        ),

                        SizedBox(height: 40),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _buildSmallButton(
                              label: 'TIENDA',
                              icon: Icons.shopping_bag,
                              onPressed: widget.onOpenShop,
                            ),
                            SizedBox(width: 16),
                            _buildSmallButton(
                              label: 'SCORES',
                              icon: Icons.emoji_events,
                              onPressed: widget.onOpenScores,
                            ),
                          ],
                        ),
                        SizedBox(height: 20),
                      ],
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

  Widget _buildArcadeButton({
    required String label,
    required IconData icon,
    required Color color,
    VoidCallback? onPressed,
    bool locked = false,
  }) {
    return GestureDetector(
      onTap: onPressed,
      child: AnimatedContainer(
        duration: Duration(milliseconds: 200),
        width: 320,
        height: 70,
        decoration: BoxDecoration(
          color: Colors.black,
          border: Border.all(
            color: onPressed != null ? color : Color(0xFF333333),
            width: 3,
          ),
          borderRadius: BorderRadius.circular(4),
          boxShadow: onPressed != null
              ? [
                  BoxShadow(
                    color: color.withOpacity(0.6),
                    blurRadius: 15,
                    spreadRadius: 1,
                  ),
                ]
              : [],
        ),
        child: Stack(
          children: [
            if (onPressed != null)
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: 8,
                child: Container(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(2),
                      bottomLeft: Radius.circular(2),
                    ),
                  ),
                ),
              ),

            Center(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    color: onPressed != null ? color : Color(0xFF555555),
                    size: 32,
                  ),
                  SizedBox(width: 16),
                  Text(
                    label,
                    style: GoogleFonts.orbitron(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: onPressed != null ? color : Color(0xFF555555),
                      letterSpacing: 2,
                    ),
                  ),
                  if (locked) ...[
                    SizedBox(width: 12),
                    Icon(
                      Icons.info_outline,
                      color: Color(0xFF888888),
                      size: 20,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSmallButton({
    required String label,
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: 150,
        height: 50,
        decoration: BoxDecoration(
          color: Colors.black,
          border: Border.all(color: Color(0xFFFFAA00), width: 2),
          borderRadius: BorderRadius.circular(4),
          boxShadow: [
            BoxShadow(
              color: Color(0xFFFFAA00).withOpacity(0.4),
              blurRadius: 10,
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Color(0xFFFFAA00), size: 20),
            SizedBox(width: 8),
            Text(
              label,
              style: GoogleFonts.orbitron(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Color(0xFFFFAA00),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ArcadeGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Color(0xFF00F0FF).withOpacity(0.05)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    for (double x = 0; x < size.width; x += 40) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    for (double y = 0; y < size.height; y += 40) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class ScoresScreen extends StatefulWidget {
  final VoidCallback onBack;

  const ScoresScreen({Key? key, required this.onBack}) : super(key: key);

  @override
  State<ScoresScreen> createState() => _ScoresScreenState();
}

class _ScoresScreenState extends State<ScoresScreen> {
  List<Map<String, dynamic>> _scores = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadScores();
  }

  Future<void> _loadScores() async {
    try {
      final response = await Supabase.instance.client
          .from('scores_puntuaje')
          .select()
          .order('score', ascending: false)
          .limit(10);

      setState(() {
        _scores = List<Map<String, dynamic>>.from(response);
        _loading = false;
      });
    } catch (e) {
      print('Error al cargar scores: $e');
      setState(() {
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0A0E27), Color(0xFF1A1F3A), Color(0xFF0F1419)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.all(16),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(Icons.arrow_back, color: Color(0xFF00F0FF)),
                      onPressed: widget.onBack,
                    ),
                    SizedBox(width: 16),
                    Text(
                      'TOP SCORES',
                      style: GoogleFonts.orbitron(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF00F0FF),
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: _loading
                    ? Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF00F0FF),
                        ),
                      )
                    : _scores.isEmpty
                    ? Center(
                        child: Text(
                          'No hay scores aún',
                          style: GoogleFonts.orbitron(
                            fontSize: 18,
                            color: Colors.white54,
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: EdgeInsets.all(16),
                        itemCount: _scores.length,
                        itemBuilder: (context, index) {
                          final score = _scores[index];
                          return _buildScoreCard(
                            rank: index + 1,
                            name: score['player_name'] ?? 'Unknown',
                            score: score['score'] ?? 0,
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScoreCard({
    required int rank,
    required String name,
    required int score,
  }) {
    Color rankColor;
    if (rank == 1) {
      rankColor = Color(0xFFFFD700);
    } else if (rank == 2) {
      rankColor = Color(0xFFC0C0C0);
    } else if (rank == 3) {
      rankColor = Color(0xFFCD7F32);
    } else {
      rankColor = Color(0xFF00F0FF);
    }

    return Container(
      margin: EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.5),
        border: Border.all(color: rankColor.withOpacity(0.5), width: 2),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: rankColor.withOpacity(0.2),
              border: Border.all(color: rankColor, width: 2),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Center(
              child: Text(
                '#$rank',
                style: GoogleFonts.orbitron(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: rankColor,
                ),
              ),
            ),
          ),

          SizedBox(width: 16),

          Expanded(
            child: Text(
              name,
              style: GoogleFonts.orbitron(fontSize: 18, color: Colors.white),
            ),
          ),

          Text(
            '$score',
            style: GoogleFonts.orbitron(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: rankColor,
            ),
          ),
        ],
      ),
    );
  }
}
