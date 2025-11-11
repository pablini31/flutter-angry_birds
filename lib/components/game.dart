import 'dart:async';
import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/camera.dart';
import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flame_kenney_xml/flame_kenney_xml.dart';
import 'package:flame/effects.dart';
import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'background.dart';
import 'brick.dart';
import 'ground.dart';
import 'enemy.dart';
import 'big_boss.dart';
import 'player.dart';
import 'shop.dart';

enum LevelType { normal, bigBoss }

class MyPhysicsGame extends Forge2DGame {
  final ShopManager? shopManager;
  final LevelType levelType;
  final VoidCallback? onEasyLevelCompleted;
  int _maxShots = 10;

  // Multiplicadores base (sin items)
  double _basePlayerSpeedMultiplier = 1.0;
  double _baseDamageMultiplier = 1.0;
  int _baseScoreMultiplier = 1;

  // Multiplicadores activos (pueden cambiar cuando se usan items)
  double _playerSpeedMultiplier = 1.0;
  double _damageMultiplier = 1.0;
  // (usamos _activeShotScoreMultiplier para multiplicar puntajes por tiro)

  // Efectos activos para el siguiente tiro
  bool _nextShotHasSpeedBoost = false;
  bool _nextShotHasDamageBoost = false;
  // Score boost: preparado para el siguiente tiro y aplicado al tiro activo
  bool _nextShotHasScoreBoost = false;
  int _pendingScoreMultiplier = 1; // valor (2 o 3) preparado por el item
  int _activeShotScoreMultiplier =
      1; // multiplicador que se aplica a las destrucciones hasta el siguiente tiro
  // Multiplicador de score que aplica durante toda la partida cuando se activa
  int _matchScoreMultiplier = 1;

  MyPhysicsGame({
    this.shopManager,
    this.levelType = LevelType.normal,
    this.onEasyLevelCompleted,
  }) : super(gravity: Vector2(0, 10)) {
    // NO aplicar items automáticamente - se usarán manualmente durante el juego
    _basePlayerSpeedMultiplier = 1.0;
    _baseDamageMultiplier = 1.0;
    _baseScoreMultiplier = 1;
    _playerSpeedMultiplier = 1.0;
    _damageMultiplier = 1.0;
    // _scoreMultiplier removed; use per-shot multiplier
  }

  // Método para usar un item del inventario
  Future<bool> useItem(String itemId) async {
    if (shopManager == null) return false;

    final item = shopManager!.items[itemId];
    if (item == null || item.quantity <= 0) return false;

    // Manejar packs que representan múltiples tiros (extra_shots, mega_shots)
    if (itemId == 'extra_shots' || itemId == 'mega_shots') {
      // Consumir UN pack a la vez (1 unidad) y aplicar su valor en tiros
      if (item.quantity <= 0) return false;

      final packTiros = shopManager!.packValue(itemId);
      // Sumar los tiros que otorga un pack
      _maxShots += packTiros;

      // Persistir consumo de UNA unidad en DB
      final consumed = await shopManager!.consumeItem(itemId, 1);
      if (!consumed) {
        print('Advertencia: no se pudo persistir consumo de $itemId');
        return false;
      }

      // Actualizar textos si existe
      _shotCounterText.text = 'Disparos: $_shotCounter/$_maxShots';
      return true;
    }

    // Para items normales: consumir una unidad y aplicar efecto para el siguiente tiro
    final consumed = await shopManager!.consumeItem(itemId, 1);
    if (!consumed) return false;

    // Aplicar el efecto del item para el siguiente tiro
    switch (itemId) {
      case 'score_multiplier':
        // Activar multiplicador para toda la partida (hasta reset)
        _matchScoreMultiplier = 2;
        print('useItem: activated match-wide score multiplier x2');
        break;
      case 'mega_score':
        _matchScoreMultiplier = 3;
        print('useItem: activated match-wide score multiplier x3');
        break;
    }
    return true;
  }

  // Getter público para multiplicador de daño activo
  double get activeDamageMultiplier => _damageMultiplier;

  // Getter público para multiplicador de score activo (para el tiro actual)
  int get activeScoreMultiplier => _activeShotScoreMultiplier;

  // Aplicar una explosión centrada en `point` que afecta bloques cercanos
  void applyExplosion(Vector2 point, double radius) {
    final bricks = world.children.whereType<Brick>().toList();
    for (final brick in bricks) {
      try {
        final dist = (brick.position - point).length;
        if (dist <= radius) {
          // Destruir directamente el brick afectado por la explosión
          brick.removeFromParent();
        }
      } catch (e) {
        // Ignore components without position or errors
      }
    }
    final enemies = world.children.whereType<Enemy>().toList();
    for (final enemy in enemies) {
      try {
        final dist = (enemy.position - point).length;
        if (dist <= radius) {
          enemy.removeFromParent(); // simplificar: eliminar enemigos cercanos
        }
      } catch (e) {}
    }
  }

  late final XmlSpriteSheet aliens;
  late final XmlSpriteSheet elements;
  late final XmlSpriteSheet tiles;

  late final AudioPlayer _backgroundMusicPlayer;
  late final AudioPlayer _winMusicPlayer;
  late final AudioPlayer _gameOverMusicPlayer;

  late final TextComponent _shotCounterText;
  int _shotCounter = 0;
  late final TextComponent _scoreText;
  int _score = 0;
  bool _gameEnded = false;
  // removed unused _firstShot flag
  bool _playerWon = false;
  Player? _currentPlayer;

  int get score => _score;
  bool get playerWon => _playerWon;

  void _updateTextPositions() {
    if (!isMounted) return;
    final viewportSize = camera.viewport.size;
    _shotCounterText.position = Vector2(viewportSize.x - 10, 10);
    _scoreText.position = Vector2(viewportSize.x - 10, 35);
  }

  @override
  FutureOr<void> onLoad() async {
    // Cargar imagen de fondo según el tipo de nivel
    final backgroundImagePath = levelType == LevelType.bigBoss
        ? 'baby.png'
        : 'colored_grass.png';
    final backgroundImage = await images.load(backgroundImagePath);
    final spriteSheets = await Future.wait([
      XmlSpriteSheet.load(
        imagePath: 'spritesheet_aliens.png',
        xmlPath: 'spritesheet_aliens.xml',
      ),
      XmlSpriteSheet.load(
        imagePath: 'spritesheet_elements.png',
        xmlPath: 'spritesheet_elements.xml',
      ),
      XmlSpriteSheet.load(
        imagePath: 'spritesheet_tiles.png',
        xmlPath: 'spritesheet_tiles.xml',
      ),
    ]);

    aliens = spriteSheets[0];
    elements = spriteSheets[1];
    tiles = spriteSheets[2];

    _backgroundMusicPlayer = AudioPlayer();
    _winMusicPlayer = AudioPlayer();
    _gameOverMusicPlayer = AudioPlayer();

    await _backgroundMusicPlayer.setReleaseMode(ReleaseMode.loop);
    await _backgroundMusicPlayer.play(AssetSource('audio/fondo.mp3'));

    await super.onLoad();

    // Configurar cámara con viewport que llena toda la pantalla horizontal
    // Usar el tamaño real de la pantalla (ya está en horizontal por SystemChrome)
    final screenSize = size;
    camera.viewport = FixedResolutionViewport(
      resolution: Vector2(screenSize.x, screenSize.y),
    );

    await world.add(Background(sprite: Sprite(backgroundImage)));
    await addGround();

    // Cargar nivel según el tipo
    if (levelType == LevelType.bigBoss) {
      unawaited(addBigBossLevel());
    } else {
      unawaited(addBricks().then((_) => addEnemies()));
    }

    // Inicializar textos usando HUDComponent para que siempre sean visibles
    final viewportSize = camera.viewport.size;

    _shotCounterText = TextComponent(
      text: 'Disparos: 0/$_maxShots',
      anchor: Anchor.topRight,
      position: Vector2(viewportSize.x - 10, 10),
      priority: 1000,
      textRenderer: TextPaint(
        style: TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.bold,
          shadows: [
            Shadow(blurRadius: 4.0, color: Colors.black, offset: Offset(2, 2)),
          ],
        ),
      ),
    );
    // Agregar como HUD para que esté siempre visible
    camera.viewport.add(_shotCounterText);

    _scoreText = TextComponent(
      text: 'Score: 0',
      anchor: Anchor.topRight,
      position: Vector2(viewportSize.x - 10, 35),
      priority: 1000,
      textRenderer: TextPaint(
        style: TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.bold,
          shadows: [
            Shadow(blurRadius: 4.0, color: Colors.black, offset: Offset(2, 2)),
          ],
        ),
      ),
    );
    // Agregar como HUD para que esté siempre visible
    camera.viewport.add(_scoreText);

    await addPlayer();
  }

  Future<void> addGround() {
    return world.addAll([
      for (
        var x = camera.visibleWorldRect.left;
        x < camera.visibleWorldRect.right + groundSize;
        x += groundSize
      )
        Ground(
          Vector2(x, (camera.visibleWorldRect.height - groundSize) / 2),
          tiles.getSprite('grass.png'),
        ),
    ]);
  }

  final _random = Random();

  Future<void> addBricks() async {
    for (var i = 0; i < 5; i++) {
      final type = BrickType.randomType;
      final size = BrickSize.randomSize;
      await world.add(
        Brick(
          type: type,
          size: size,
          damage: BrickDamage.some,
          position: Vector2(
            camera.visibleWorldRect.right / 3 +
                (_random.nextDouble() * 5 - 2.5),
            0,
          ),
          sprites: brickFileNames(
            type,
            size,
          ).map((key, filename) => MapEntry(key, elements.getSprite(filename))),
          damageMultiplier: _damageMultiplier,
          onRemove: (brick) {
            print(
              'onRemove (brick small): base=10 multiplier=$_activeShotScoreMultiplier -> +${10 * _activeShotScoreMultiplier}',
            );
            final effectiveMultiplier = _matchScoreMultiplier > 1
                ? _matchScoreMultiplier
                : _activeShotScoreMultiplier;
            print(
              'onRemove (brick small): base=10 multiplier=$effectiveMultiplier -> +${10 * effectiveMultiplier}',
            );
            _score += 10 * effectiveMultiplier;
            _scoreText.text = 'Score: $_score';
            final scoreText = TextComponent(
              text: '+${10 * effectiveMultiplier}',
              position: brick.position.clone(),
              anchor: Anchor.center,
              textRenderer: TextPaint(
                style: TextStyle(color: Colors.white, fontSize: 8),
              ),
            );
            world.add(scoreText);
            scoreText.add(
              MoveByEffect(
                Vector2(0, -1),
                EffectController(duration: 1),
                onComplete: () => scoreText.removeFromParent(),
              ),
            );
            // Score multiplier applies per-shot via _activeShotScoreMultiplier.
          },
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
  }

  Vector2? _playerInitialPosition;

  Future<void> addPlayer() async {
    _playerInitialPosition = Vector2(camera.visibleWorldRect.left * 2 / 3, 0);
    _currentPlayer = Player(
      _playerInitialPosition!,
      aliens.getSprite(PlayerColor.randomColor.fileName),
      initialPosition: _playerInitialPosition!,
      showAimingArrow: true,
      onShot: () {
        _shotCounter++;
        _shotCounterText.text = 'Disparos: $_shotCounter/$_maxShots';

        // Preparar y activar el multiplicador para el tiro que acaba de lanzarse
        _activeShotScoreMultiplier = _nextShotHasScoreBoost
            ? _pendingScoreMultiplier
            : _baseScoreMultiplier;
        // Consumir la preparación: solo vale para este próximo tiro
        _nextShotHasScoreBoost = false;
        print('onShot: active score multiplier = $_activeShotScoreMultiplier');

        // Desactivar efectos del item después del tiro
        if (_nextShotHasSpeedBoost) {
          _nextShotHasSpeedBoost = false;
          _playerSpeedMultiplier = _basePlayerSpeedMultiplier;
          // Actualizar el multiplicador del jugador actual
          if (_currentPlayer != null) {
            _currentPlayer!.speedMultiplier = _playerSpeedMultiplier;
          }
        }
        if (_nextShotHasDamageBoost) {
          _nextShotHasDamageBoost = false;
          _damageMultiplier = _baseDamageMultiplier;
        }
        // NOTA: no reiniciamos el multiplicador aquí porque el puntaje se
        // calcula cuando los bricks/enemigos son eliminados (en onRemove).
        // El multiplicador de score tiene una ventana temporal de validez.

        // Verificar inmediatamente si se alcanzó o excedió el límite de tiros
        if (_shotCounter >= _maxShots && !_gameEnded) {
          _gameEnded = true;
          _playerWon = false;
          _backgroundMusicPlayer.stop();
          _gameOverMusicPlayer.play(AssetSource('audio/game_over.mp3'));
          overlays.add('dialog');
        }
      },
      speedMultiplier: _playerSpeedMultiplier,
    );
    return world.add(_currentPlayer!);
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_gameEnded) {
      return;
    }
    // Verificar si el jugador fue eliminado
    bool hasEnemies = false;
    if (levelType == LevelType.bigBoss) {
      hasEnemies = world.children.whereType<BigBoss>().isNotEmpty;
    } else {
      hasEnemies = world.children.whereType<Enemy>().isNotEmpty;
    }

    if (isMounted && world.children.whereType<Player>().isEmpty && hasEnemies) {
      if (_shotCounter >= _maxShots) {
        if (!_gameEnded) {
          _gameEnded = true;
          _playerWon = false;
          _backgroundMusicPlayer.stop();
          _gameOverMusicPlayer.play(AssetSource('audio/game_over.mp3'));
          overlays.add('dialog');
        }
      } else {
        addPlayer();
      }
    }
    // Verificar condición de victoria según el tipo de nivel
    if (levelType == LevelType.bigBoss) {
      // En nivel boss, ganar cuando el boss es eliminado
      if (isMounted &&
          enemiesFullyAdded &&
          world.children.whereType<BigBoss>().isEmpty &&
          world.children.whereType<TextComponent>().isEmpty) {
        _gameEnded = true;
        _playerWon = true;
        _backgroundMusicPlayer.stop();
        _winMusicPlayer.play(AssetSource('audio/win.mp3'));
        overlays.add('dialog');
      }
    } else {
      // Nivel normal: ganar cuando todos los enemigos son eliminados
      if (isMounted &&
          enemiesFullyAdded &&
          world.children.whereType<Enemy>().isEmpty &&
          world.children.whereType<TextComponent>().isEmpty) {
        _gameEnded = true;
        _playerWon = true;
        _backgroundMusicPlayer.stop();
        _winMusicPlayer.play(AssetSource('audio/win.mp3'));
        overlays.add('dialog');

        // Notificar que se completó el nivel fácil
        if (onEasyLevelCompleted != null) {
          onEasyLevelCompleted!();
        }
      }
    }
    // No usamos expiración temporal aquí: el multiplicador se aplica
    // al tiro activo (_activeShotScoreMultiplier) y se actualiza en onShot.
  }

  var enemiesFullyAdded = false;

  Future<void> addEnemies() async {
    await Future<void>.delayed(const Duration(seconds: 2));
    for (var i = 0; i < 3; i++) {
      await world.add(
        Enemy(
          Vector2(
            camera.visibleWorldRect.right / 3 +
                (_random.nextDouble() * 7 - 3.5),
            (_random.nextDouble() * 3),
          ),
          aliens.getSprite(EnemyColor.randomColor.fileName),
          onRemove: (enemy) {
            print(
              'onRemove (enemy): base=50 multiplier=$_activeShotScoreMultiplier -> +${50 * _activeShotScoreMultiplier}',
            );
            final effectiveMultiplier = _matchScoreMultiplier > 1
                ? _matchScoreMultiplier
                : _activeShotScoreMultiplier;
            print(
              'onRemove (enemy): base=50 multiplier=$effectiveMultiplier -> +${50 * effectiveMultiplier}',
            );
            _score += 50 * effectiveMultiplier;
            _scoreText.text = 'Score: $_score';
            final scoreText = TextComponent(
              text: '+${50 * effectiveMultiplier}',
              position: enemy.position.clone(),
              anchor: Anchor.center,
              textRenderer: TextPaint(
                style: TextStyle(color: Colors.white, fontSize: 8),
              ),
            );
            world.add(scoreText);
            scoreText.add(
              MoveByEffect(
                Vector2(0, -1),
                EffectController(duration: 1),
                onComplete: () => scoreText.removeFromParent(),
              ),
            );
            // Score multiplier window applies; no immediate reset here.
          },
        ),
      );
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    enemiesFullyAdded = true;
  }

  Future<void> saveScore(String name) async {
    try {
      // Guardar score sin level_type (la columna no existe en la BD)
      await Supabase.instance.client.from('scores_puntuaje').insert([
        {'player_name': name, 'score': _score},
      ]);
      print(
        'Score guardado exitosamente: $name - $_score - Nivel: ${levelType == LevelType.bigBoss ? 'Big Boss' : 'Normal'}',
      );
    } catch (e) {
      print('Error al guardar score: $e');
      rethrow; // Re-lanzar el error para que se muestre al usuario
    }
  }

  @override
  void onRemove() {
    // Detener toda la música cuando se remueve el juego
    _backgroundMusicPlayer.stop();
    _winMusicPlayer.stop();
    _gameOverMusicPlayer.stop();
    _backgroundMusicPlayer.dispose();
    _winMusicPlayer.dispose();
    _gameOverMusicPlayer.dispose();
    super.onRemove();
  }

  Future<void> reset() async {
    // Detener música
    await _backgroundMusicPlayer.stop();
    await _winMusicPlayer.stop();
    await _gameOverMusicPlayer.stop();

    // Remover overlay
    overlays.remove('dialog');

    // Resetear variables
    _score = 0;
    _shotCounter = 0;
    _gameEnded = false;

    _playerWon = false;
    enemiesFullyAdded = false;

    // Resetear efectos de items
    _nextShotHasSpeedBoost = false;
    _nextShotHasDamageBoost = false;
    _playerSpeedMultiplier = _basePlayerSpeedMultiplier;
    _damageMultiplier = _baseDamageMultiplier;
    _nextShotHasScoreBoost = false;
    _pendingScoreMultiplier = 1;
    _activeShotScoreMultiplier = _baseScoreMultiplier;
    _matchScoreMultiplier = 1;
    _currentPlayer = null;

    // Actualizar textos
    _scoreText.text = 'Score: 0';
    _shotCounterText.text = 'Disparos: 0/$_maxShots';

    // Asegurar que los textos estén visibles y en la posición correcta
    _updateTextPositions();

    // Limpiar el mundo
    world.removeAll(world.children.toList());

    // Reiniciar música de fondo
    await _backgroundMusicPlayer.play(AssetSource('audio/fondo.mp3'));

    // Recargar elementos del juego según el tipo de nivel
    final backgroundImagePath = levelType == LevelType.bigBoss
        ? 'baby.png'
        : 'colored_grass.png';
    final backgroundImage = await images.load(backgroundImagePath);
    await world.add(Background(sprite: Sprite(backgroundImage)));
    await addGround();

    if (levelType == LevelType.bigBoss) {
      unawaited(addBigBossLevel());
    } else {
      unawaited(addBricks().then((_) => addEnemies()));
    }
    await addPlayer();
  }

  // Método para crear el nivel Big Boss (MÁS DIFÍCIL)
  Future<void> addBigBossLevel() async {
    // Crear una estructura defensiva más compleja y difícil
    // Formar una "fortaleza" más robusta alrededor del boss

    // Bricks en forma de pirámide/estructura defensiva
    final centerX = camera.visibleWorldRect.right / 3;
    final baseY = 0.0;

    // Base de la estructura (bricks grandes de piedra - más resistentes)
    for (var i = 0; i < 4; i++) {
      await world.add(
        Brick(
          type: BrickType.stone, // Bricks de piedra más resistentes
          size: BrickSize.size220x70,
          damage: BrickDamage.none,
          position: Vector2(centerX + (i - 1.5) * 2.5, baseY - 1.5),
          sprites: brickFileNames(
            BrickType.stone,
            BrickSize.size220x70,
          ).map((key, filename) => MapEntry(key, elements.getSprite(filename))),
          damageMultiplier: _damageMultiplier,
          onRemove: (brick) {
            final effectiveMultiplier = _matchScoreMultiplier > 1
                ? _matchScoreMultiplier
                : _activeShotScoreMultiplier;
            print(
              'onRemove (brick big): base=15 multiplier=$effectiveMultiplier -> +${15 * effectiveMultiplier}',
            );
            _score += 15 * effectiveMultiplier;
            _scoreText.text = 'Score: $_score';
            final scoreText = TextComponent(
              text: '+${15 * effectiveMultiplier}',
              position: brick.position.clone(),
              anchor: Anchor.center,
              textRenderer: TextPaint(
                style: TextStyle(color: Colors.white, fontSize: 8),
              ),
            );
            world.add(scoreText);
            scoreText.add(
              MoveByEffect(
                Vector2(0, -1),
                EffectController(duration: 1),
                onComplete: () => scoreText.removeFromParent(),
              ),
            );
            // El multiplicador de score se gestiona por ventana de tiempo
            // (se expira automáticamente en update()).
          },
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }

    // Segunda capa de bricks (protección adicional)
    for (var i = 0; i < 3; i++) {
      await world.add(
        Brick(
          type: BrickType.metal, // Bricks de metal
          size: BrickSize.size140x70,
          damage: BrickDamage.none,
          position: Vector2(centerX + (i - 1) * 2.0, baseY - 3.0),
          sprites: brickFileNames(
            BrickType.metal,
            BrickSize.size140x70,
          ).map((key, filename) => MapEntry(key, elements.getSprite(filename))),
          damageMultiplier: _damageMultiplier,
          onRemove: (brick) {
            final effectiveMultiplier = _matchScoreMultiplier > 1
                ? _matchScoreMultiplier
                : _activeShotScoreMultiplier;
            print(
              'onRemove (brick metal): base=15 multiplier=$effectiveMultiplier -> +${15 * effectiveMultiplier}',
            );
            _score += 15 * effectiveMultiplier;
            _scoreText.text = 'Score: $_score';
            final scoreText = TextComponent(
              text: '+${15 * effectiveMultiplier}',
              position: brick.position.clone(),
              anchor: Anchor.center,
              textRenderer: TextPaint(
                style: TextStyle(color: Colors.white, fontSize: 8),
              ),
            );
            world.add(scoreText);
            scoreText.add(
              MoveByEffect(
                Vector2(0, -1),
                EffectController(duration: 1),
                onComplete: () => scoreText.removeFromParent(),
              ),
            );
            // El multiplicador de score se gestiona por ventana de tiempo
            // (se expira automáticamente en update()).
          },
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }

    // Tercera capa superior (protección extra)
    for (var i = 0; i < 2; i++) {
      await world.add(
        Brick(
          type: BrickType.stone, // Bricks de piedra en la parte superior
          size: BrickSize.size140x70,
          damage: BrickDamage.none,
          position: Vector2(centerX + (i - 0.5) * 2.0, baseY - 4.5),
          sprites: brickFileNames(
            BrickType.stone,
            BrickSize.size140x70,
          ).map((key, filename) => MapEntry(key, elements.getSprite(filename))),
          damageMultiplier: _damageMultiplier,
          onRemove: (brick) {
            final effectiveMultiplier = _matchScoreMultiplier > 1
                ? _matchScoreMultiplier
                : _activeShotScoreMultiplier;
            print(
              'onRemove (brick top): base=15 multiplier=$effectiveMultiplier -> +${15 * effectiveMultiplier}',
            );
            _score += 15 * effectiveMultiplier;
            _scoreText.text = 'Score: $_score';
            final scoreText = TextComponent(
              text: '+${15 * effectiveMultiplier}',
              position: brick.position.clone(),
              anchor: Anchor.center,
              textRenderer: TextPaint(
                style: TextStyle(color: Colors.white, fontSize: 8),
              ),
            );
            world.add(scoreText);
            scoreText.add(
              MoveByEffect(
                Vector2(0, -1),
                EffectController(duration: 1),
                onComplete: () => scoreText.removeFromParent(),
              ),
            );
          },
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }

    // Esperar un momento antes de agregar el boss
    await Future<void>.delayed(const Duration(seconds: 1));

    // Agregar el Big Boss en el centro de la estructura
    // Cargar sprite del boss desde assets/images/boss/big_boss.png si existe
    Sprite bossSprite;
    try {
      // Debido a cómo están declarados los assets (assets/images/), la
      // ruta que debe pasar a images.load es relativa a esa carpeta,
      // por lo que aquí usamos 'boss/big_boss.png' (que mapea a
      // assets/images/boss/big_boss.png).
      final bossImage = await images.load('boss/big_boss.png');
      bossSprite = Sprite(bossImage);
    } catch (e, st) {
      // Si falla la carga usar sprite por defecto del atlas y loguear el error
      print(
        'addBigBossLevel: no se pudo cargar assets/images/boss/big_boss.png -> $e',
      );
      print(st);
      bossSprite = aliens.getSprite('alienPink_suit.png');
    }

    await world.add(
      BigBoss(
        Vector2(centerX, baseY - 1.0),
        bossSprite,
        onRemove: (boss) {
          final effectiveMultiplier = _matchScoreMultiplier > 1
              ? _matchScoreMultiplier
              : _activeShotScoreMultiplier;
          print(
            'onRemove (boss): base=500 multiplier=$effectiveMultiplier -> +${500 * effectiveMultiplier}',
          );
          _score +=
              500 * effectiveMultiplier; // Muchos puntos por derrotar al boss
          _scoreText.text = 'Score: $_score';
          final scoreText = TextComponent(
            text: '+${500 * effectiveMultiplier}',
            position: boss.position.clone(),
            anchor: Anchor.center,
            textRenderer: TextPaint(
              style: TextStyle(
                color: Colors.yellow,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          );
          world.add(scoreText);
          scoreText.add(
            MoveByEffect(
              Vector2(0, -2),
              EffectController(duration: 2),
              onComplete: () => scoreText.removeFromParent(),
            ),
          );
          // El multiplicador de score se gestiona por ventana de tiempo
          // (se expira automáticamente en update()).
        },
      ),
    );

    enemiesFullyAdded = true;
  }
}
