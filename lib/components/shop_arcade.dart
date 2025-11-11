import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'shop.dart';
import 'game.dart';

/// Pantalla de tienda con diseño arcade único
class ArcadeShopScreen extends StatefulWidget {
  final ShopManager shopManager;
  final Function(LevelType) onStartGame;
  final VoidCallback? onReturnToMenu;

  const ArcadeShopScreen({
    Key? key,
    required this.shopManager,
    required this.onStartGame,
    this.onReturnToMenu,
  }) : super(key: key);

  @override
  State<ArcadeShopScreen> createState() => _ArcadeShopScreenState();
}

class _ArcadeShopScreenState extends State<ArcadeShopScreen>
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
    final allItems = widget.shopManager.items.values.toList();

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
              // Header arcade
              _buildHeader(),

              // Grid de items
              Expanded(
                child: GridView.builder(
                  padding: EdgeInsets.all(20),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.75,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                  ),
                  itemCount: allItems.length,
                  itemBuilder: (context, index) {
                    final item = allItems[index];
                    return _ArcadeShopCard(
                      item: item,
                      canBuy: widget.shopManager.canBuy(item),
                      onBuy: () => _buyItem(item),
                      glowAnimation: _glowController,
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

  Widget _buildHeader() {
    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFFFAA00), width: 2)),
        boxShadow: [
          BoxShadow(
            color: Color(0xFFFFAA00).withOpacity(0.3),
            blurRadius: 10,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Row(
        children: [
          // Botón volver
          if (widget.onReturnToMenu != null)
            GestureDetector(
              onTap: widget.onReturnToMenu,
              child: Container(
                padding: EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Color(0xFFFFAA00).withOpacity(0.2),
                  border: Border.all(color: Color(0xFFFFAA00), width: 2),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Icon(
                  Icons.arrow_back,
                  color: Color(0xFFFFAA00),
                  size: 24,
                ),
              ),
            ),

          SizedBox(width: 16),

          // Título
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ARMERÍA',
                  style: GoogleFonts.orbitron(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFFFAA00),
                    letterSpacing: 4,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'EQUIPA TU ARSENAL',
                  style: GoogleFonts.orbitron(
                    fontSize: 12,
                    color: Color(0xFFFFAA00).withOpacity(0.7),
                    letterSpacing: 2,
                  ),
                ),
              ],
            ),
          ),

          // Contador de monedas
          AnimatedBuilder(
            animation: _glowController,
            builder: (context, child) {
              return Container(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.black,
                  border: Border.all(
                    color: Color(
                      0xFFFFAA00,
                    ).withOpacity(0.6 + _glowController.value * 0.4),
                    width: 2,
                  ),
                  borderRadius: BorderRadius.circular(4),
                  boxShadow: [
                    BoxShadow(
                      color: Color(
                        0xFFFFAA00,
                      ).withOpacity(0.3 + _glowController.value * 0.2),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.monetization_on,
                      color: Color(0xFFFFAA00),
                      size: 24,
                    ),
                    SizedBox(width: 8),
                    Text(
                      '${widget.shopManager.coins}',
                      style: GoogleFonts.orbitron(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFFFAA00),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),

          SizedBox(width: 12),

          // Botón monedas gratis
          GestureDetector(
            onTap: () {
              setState(() {
                widget.shopManager.coins += 200;
              });
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    '+200 CRÉDITOS',
                    style: GoogleFonts.orbitron(fontWeight: FontWeight.bold),
                  ),
                  backgroundColor: Color(0xFF00FF88),
                  duration: Duration(seconds: 1),
                ),
              );
            },
            child: Container(
              padding: EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Color(0xFF00FF88).withOpacity(0.2),
                border: Border.all(color: Color(0xFF00FF88), width: 2),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Icon(Icons.add_circle, color: Color(0xFF00FF88), size: 24),
            ),
          ),
        ],
      ),
    );
  }

  void _buyItem(ShopItem item) async {
    if (!widget.shopManager.canBuy(item)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'CRÉDITOS INSUFICIENTES',
            style: GoogleFonts.orbitron(fontWeight: FontWeight.bold),
          ),
          backgroundColor: Color(0xFFFF0055),
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }

    // Mostrar diálogo de pago con tarjeta
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PaymentDialog(
        item: item,
        shopManager: widget.shopManager,
        onPaymentSuccess: (receiptData) async {
          Navigator.of(ctx).pop();
          setState(() {});
          _showSuccessSplash(item);
        },
        onPaymentCancel: () {
          Navigator.of(ctx).pop();
        },
      ),
    );
  }

  void _showSuccessSplash(ShopItem item) {
    showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.8),
      builder: (ctx) => _SuccessSplash(item: item),
    );

    // Auto-cerrar después de 2 segundos
    Future.delayed(Duration(seconds: 2), () {
      if (mounted && Navigator.canPop(context)) {
        Navigator.of(context).pop();
      }
    });
  }
}

/// Tarjeta de item en la tienda con diseño arcade
class _ArcadeShopCard extends StatefulWidget {
  final ShopItem item;
  final bool canBuy;
  final VoidCallback onBuy;
  final Animation<double> glowAnimation;

  const _ArcadeShopCard({
    required this.item,
    required this.canBuy,
    required this.onBuy,
    required this.glowAnimation,
  });

  @override
  State<_ArcadeShopCard> createState() => _ArcadeShopCardState();
}

/// Splash de pago exitoso
class _SuccessSplash extends StatefulWidget {
  final ShopItem item;

  const _SuccessSplash({required this.item});

  @override
  State<_SuccessSplash> createState() => _SuccessSplashState();
}

class _SuccessSplashState extends State<_SuccessSplash>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: Duration(milliseconds: 1500),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Interval(0.0, 0.6, curve: Curves.elasticOut),
      ),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Interval(0.0, 0.3, curve: Curves.easeIn),
      ),
    );

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: ScaleTransition(
          scale: _scaleAnimation,
          child: Container(
            padding: EdgeInsets.all(40),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF00FF88), Color(0xFF00CC66)],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Color(0xFF00FF88).withOpacity(0.6),
                  blurRadius: 30,
                  spreadRadius: 10,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Icono de éxito
                Container(
                  padding: EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(color: Colors.black26, blurRadius: 10),
                    ],
                  ),
                  child: Icon(
                    Icons.check_circle,
                    color: Color(0xFF00FF88),
                    size: 60,
                  ),
                ),

                SizedBox(height: 24),

                // Texto de éxito
                Text(
                  '¡PAGO EXITOSO!',
                  style: GoogleFonts.orbitron(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 2,
                  ),
                ),

                SizedBox(height: 12),

                // Item adquirido
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(widget.item.icon, color: Colors.white, size: 24),
                      SizedBox(width: 12),
                      Text(
                        widget.item.name.toUpperCase(),
                        style: GoogleFonts.orbitron(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ArcadeShopCardState extends State<_ArcadeShopCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) {
        setState(() => _isPressed = false);
        if (widget.canBuy) widget.onBuy();
      },
      onTapCancel: () => setState(() => _isPressed = false),
      child: AnimatedBuilder(
        animation: widget.glowAnimation,
        builder: (context, child) {
          return AnimatedContainer(
            duration: Duration(milliseconds: 100),
            transform: Matrix4.identity()..scale(_isPressed ? 0.95 : 1.0),
            decoration: BoxDecoration(
              color: Colors.black,
              border: Border.all(
                color: widget.item.color.withOpacity(
                  widget.canBuy ? 0.6 + widget.glowAnimation.value * 0.4 : 0.3,
                ),
                width: 3,
              ),
              borderRadius: BorderRadius.circular(8),
              boxShadow: widget.canBuy
                  ? [
                      BoxShadow(
                        color: widget.item.color.withOpacity(
                          0.3 + widget.glowAnimation.value * 0.2,
                        ),
                        blurRadius: 15,
                        spreadRadius: 2,
                      ),
                    ]
                  : [],
            ),
            child: Stack(
              children: [
                // Barra lateral
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: 6,
                  child: Container(
                    decoration: BoxDecoration(
                      color: widget.item.color.withOpacity(
                        widget.canBuy ? 1.0 : 0.3,
                      ),
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(5),
                        bottomLeft: Radius.circular(5),
                      ),
                    ),
                  ),
                ),

                // Badge de precio
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: widget.canBuy ? Color(0xFFFFAA00) : Colors.grey,
                      borderRadius: BorderRadius.circular(4),
                      boxShadow: widget.canBuy
                          ? [
                              BoxShadow(
                                color: Color(0xFFFFAA00).withOpacity(0.5),
                                blurRadius: 8,
                              ),
                            ]
                          : [],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.monetization_on,
                          color: Colors.black,
                          size: 16,
                        ),
                        SizedBox(width: 4),
                        Text(
                          '${widget.item.price}',
                          style: GoogleFonts.orbitron(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Contenido
                Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Icono
                      Container(
                        padding: EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: widget.item.color.withOpacity(0.15),
                          border: Border.all(
                            color: widget.item.color.withOpacity(
                              widget.canBuy ? 0.5 : 0.2,
                            ),
                            width: 2,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          widget.item.icon,
                          color: widget.item.color.withOpacity(
                            widget.canBuy ? 1.0 : 0.5,
                          ),
                          size: 48,
                        ),
                      ),

                      SizedBox(height: 16),

                      // Nombre
                      Text(
                        widget.item.name.toUpperCase(),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.orbitron(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: widget.item.color.withOpacity(
                            widget.canBuy ? 1.0 : 0.5,
                          ),
                          letterSpacing: 1,
                          height: 1.2,
                        ),
                      ),

                      SizedBox(height: 8),

                      // Descripción
                      Text(
                        widget.item.description,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.orbitron(
                          fontSize: 10,
                          color: Colors.white.withOpacity(
                            widget.canBuy ? 0.7 : 0.4,
                          ),
                          height: 1.3,
                        ),
                      ),

                      Spacer(),

                      // Botón comprar
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: widget.canBuy
                              ? widget.item.color.withOpacity(0.2)
                              : Colors.grey.withOpacity(0.1),
                          border: Border.all(
                            color: widget.canBuy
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
                              widget.canBuy ? Icons.shopping_cart : Icons.lock,
                              color: widget.canBuy
                                  ? widget.item.color
                                  : Colors.grey,
                              size: 16,
                            ),
                            SizedBox(width: 6),
                            Text(
                              widget.canBuy ? 'COMPRAR' : 'BLOQUEADO',
                              style: GoogleFonts.orbitron(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: widget.canBuy
                                    ? widget.item.color
                                    : Colors.grey,
                                letterSpacing: 2,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Cantidad en inventario
                      if (widget.item.quantity > 0) ...[
                        SizedBox(height: 8),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: widget.item.color.withOpacity(0.3),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'EN ARSENAL: ${widget.item.quantity}',
                            style: GoogleFonts.orbitron(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: widget.item.color,
                            ),
                          ),
                        ),
                      ],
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
