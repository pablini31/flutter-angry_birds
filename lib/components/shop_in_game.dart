import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'shop.dart';

/// Tienda compacta para usar durante el juego
class InGameShopOverlay extends StatefulWidget {
  final ShopManager shopManager;
  final VoidCallback onClose;

  const InGameShopOverlay({
    Key? key,
    required this.shopManager,
    required this.onClose,
  }) : super(key: key);

  @override
  State<InGameShopOverlay> createState() => _InGameShopOverlayState();
}

class _InGameShopOverlayState extends State<InGameShopOverlay>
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

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: 40, vertical: 60),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withOpacity(0.95),
              Color(0xFF0A0E27).withOpacity(0.98),
            ],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Color(0xFFFFAA00), width: 3),
          boxShadow: [
            BoxShadow(
              color: Color(0xFFFFAA00).withOpacity(0.5),
              blurRadius: 20,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Column(
          children: [
            // Header compacto
            Container(
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: Color(0xFFFFAA00), width: 2),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Color(0xFFFFAA00).withOpacity(0.3),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Row(
                children: [
                  // Título
                  Expanded(
                    child: Text(
                      'ARMERÍA',
                      style: GoogleFonts.orbitron(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFFFAA00),
                        letterSpacing: 2,
                      ),
                    ),
                  ),

                  // Monedas
                  AnimatedBuilder(
                    animation: _glowController,
                    builder: (context, child) {
                      return Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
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
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.monetization_on,
                              color: Color(0xFFFFAA00),
                              size: 18,
                            ),
                            SizedBox(width: 6),
                            Text(
                              '${widget.shopManager.coins}',
                              style: GoogleFonts.orbitron(
                                fontSize: 16,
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

                  // Botón cerrar
                  GestureDetector(
                    onTap: widget.onClose,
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
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Grid centrado de items
            Expanded(
              child: allItems.isEmpty
                  ? Center(
                      child: Text(
                        'NO HAY ITEMS DISPONIBLES',
                        style: GoogleFonts.orbitron(
                          fontSize: 14,
                          color: Colors.white54,
                          letterSpacing: 1,
                        ),
                      ),
                    )
                  : Center(
                      child: SingleChildScrollView(
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 40,
                            vertical: 20,
                          ),
                          child: Wrap(
                            spacing: 16,
                            runSpacing: 16,
                            alignment: WrapAlignment.center,
                            children: allItems.map((item) {
                              return _CompactShopCard(
                                item: item,
                                canBuy: widget.shopManager.canBuy(item),
                                onBuy: () => _showPaymentDialog(item),
                                glowAnimation: _glowController,
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ),
            ),

            // Footer con info
            Container(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: Color(0xFF00F0FF), width: 2),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Color(0xFF00F0FF).withOpacity(0.3),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.info_outline, color: Color(0xFF00F0FF), size: 14),
                  SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'TAP PARA COMPRAR',
                      style: GoogleFonts.orbitron(
                        fontSize: 11,
                        color: Color(0xFF00F0FF),
                        letterSpacing: 0.5,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSuccessSplash(BuildContext context, ShopItem item) {
    showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.8),
      builder: (ctx) => _SuccessSplash(item: item),
    );

    // Auto-cerrar después de 2 segundos
    Future.delayed(Duration(seconds: 2), () {
      if (Navigator.canPop(context)) {
        Navigator.of(context).pop();
      }
    });
  }

  void _showPaymentDialog(ShopItem item) {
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

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PaymentDialog(
        item: item,
        shopManager: widget.shopManager,
        onPaymentSuccess: (receiptData) async {
          Navigator.of(ctx).pop();
          setState(() {});
          _showSuccessSplash(context, item);
        },
        onPaymentCancel: () {
          Navigator.of(ctx).pop();
        },
      ),
    );
  }
}

/// Tarjeta compacta horizontal para la tienda en juego
class _CompactShopCard extends StatefulWidget {
  final ShopItem item;
  final bool canBuy;
  final VoidCallback onBuy;
  final Animation<double> glowAnimation;

  const _CompactShopCard({
    required this.item,
    required this.canBuy,
    required this.onBuy,
    required this.glowAnimation,
  });

  @override
  State<_CompactShopCard> createState() => _CompactShopCardState();
}

class _CompactShopCardState extends State<_CompactShopCard> {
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
            width: 180,
            height: 240,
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
            child: Column(
              children: [
                // Barra superior
                Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: widget.item.color.withOpacity(
                      widget.canBuy ? 1.0 : 0.3,
                    ),
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(5),
                      topRight: Radius.circular(5),
                    ),
                  ),
                ),

                // Contenido
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Icono
                        Container(
                          padding: EdgeInsets.all(14),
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
                            size: 42,
                          ),
                        ),

                        SizedBox(height: 10),

                        // Nombre
                        Flexible(
                          child: Text(
                            widget.item.name.toUpperCase(),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.orbitron(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: widget.item.color.withOpacity(
                                widget.canBuy ? 1.0 : 0.5,
                              ),
                              letterSpacing: 0.5,
                              height: 1.1,
                            ),
                          ),
                        ),

                        SizedBox(height: 8),

                        // Precio
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: widget.canBuy
                                ? Color(0xFFFFAA00)
                                : Colors.grey,
                            borderRadius: BorderRadius.circular(4),
                            boxShadow: widget.canBuy
                                ? [
                                    BoxShadow(
                                      color: Color(0xFFFFAA00).withOpacity(0.5),
                                      blurRadius: 6,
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
                                size: 12,
                              ),
                              SizedBox(width: 3),
                              Text(
                                '${widget.item.price}',
                                style: GoogleFonts.orbitron(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black,
                                ),
                              ),
                            ],
                          ),
                        ),

                        SizedBox(height: 8),

                        // Cantidad en inventario (si existe)
                        if (widget.item.quantity > 0)
                          Container(
                            margin: EdgeInsets.only(bottom: 6),
                            padding: EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: widget.item.color.withOpacity(0.3),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'x${widget.item.quantity}',
                              style: GoogleFonts.orbitron(
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                color: widget.item.color,
                              ),
                            ),
                          ),

                        Spacer(),

                        // Botón comprar
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.symmetric(vertical: 7),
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
                          child: Text(
                            widget.canBuy ? 'COMPRAR' : 'BLOQUEADO',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.orbitron(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: widget.canBuy
                                  ? widget.item.color
                                  : Colors.grey,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ],
                    ),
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
