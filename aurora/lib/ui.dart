import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'data.dart';
import 'player.dart';
import 'screens/now_playing.dart';
import 'theme.dart';

/// Нажимаемая область с мягкой подсветкой.
class Tappable extends StatefulWidget {
  const Tappable({
    super.key,
    required this.onTap,
    required this.child,
    this.color = C.clear,
    this.pressedColor = C.surface2,
    this.radius = 0,
    this.label,
  });

  final VoidCallback onTap;
  final Widget child;
  final Color color;
  final Color pressedColor;
  final double radius;
  final String? label;

  @override
  State<Tappable> createState() => _TappableState();
}

class _TappableState extends State<Tappable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          decoration: BoxDecoration(
            color: _down ? widget.pressedColor : widget.color,
            borderRadius: BorderRadius.circular(widget.radius),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Стеклянная подложка с размытием того, что под ней.
class Glass extends StatelessWidget {
  const Glass({super.key, required this.radius, required this.child, this.color = const Color(0xCC17171C)});
  final double radius;
  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return ClipRRect(
      borderRadius: r,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 28, sigmaY: 28),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: r,
            border: Border.all(color: const Color(0x1FFFFFFF), width: 0.5),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Обложки приходят из MediaStore через канал; кэшируем будущие значения.
class ArtCache {
  static const _ch = MethodChannel('aurora/media');
  static final _map = LinkedHashMap<String, Future<Uint8List?>>();

  static Future<Uint8List?> get(Track t, int px) {
    final k = '${t.id}_$px';
    final f = _map.remove(k) ??
        _ch
            .invokeMethod<Uint8List>('art', {'id': t.id, 'albumId': t.albumId, 'size': px})
            .catchError((_) => null);
    _map[k] = f;
    if (_map.length > 160) _map.remove(_map.keys.first);
    return f;
  }
}

/// Главный цвет обложки: по нему красится фон плеера и свечение.
class Palette {
  static const fallback = Color(0xFF5B3DF5);
  static final _cache = <int, Future<Color>>{};

  static Future<Color> of(Track t) => _cache.putIfAbsent(t.id, () => _compute(t));

  static Future<Color> _compute(Track t) async {
    try {
      final bytes = await ArtCache.get(t, 96);
      if (bytes == null) return fallback;
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 24, targetHeight: 24);
      final img = (await codec.getNextFrame()).image;
      final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null) return fallback;
      double r = 0, g = 0, b = 0, w = 0;
      for (var i = 0; i + 3 < data.lengthInBytes; i += 4) {
        final pr = data.getUint8(i) / 255, pg = data.getUint8(i + 1) / 255, pb = data.getUint8(i + 2) / 255;
        final mx = math.max(pr, math.max(pg, pb)), mn = math.min(pr, math.min(pg, pb));
        final sat = mx == 0 ? 0.0 : (mx - mn) / mx;
        final wt = 0.05 + sat * sat * mx; // яркие насыщенные пиксели весят больше
        r += pr * wt;
        g += pg * wt;
        b += pb * wt;
        w += wt;
      }
      final c = Color.fromRGBO((r / w * 255).round(), (g / w * 255).round(), (b / w * 255).round(), 1);
      final hsl = HSLColor.fromColor(c);
      return hsl
          .withSaturation(hsl.saturation.clamp(0.5, 0.85).toDouble())
          .withLightness(hsl.lightness.clamp(0.38, 0.55).toDouble())
          .toColor();
    } catch (_) {
      return fallback;
    }
  }
}

class DominantColor extends StatelessWidget {
  const DominantColor({super.key, required this.track, required this.builder});
  final Track track;
  final Widget Function(BuildContext, Color) builder;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Color>(
      future: Palette.of(track),
      initialData: Palette.fallback,
      builder: (_, s) => TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: s.data),
        duration: const Duration(milliseconds: 600),
        builder: (c, v, _) => builder(c, v ?? Palette.fallback),
      ),
    );
  }
}

class Artwork extends StatelessWidget {
  const Artwork(this.track,
      {super.key, this.size, this.radius = 8, this.px = 300, this.shadow = false, this.glow});

  final Track track;
  final double? size;
  final double radius;
  final int px;
  final bool shadow;
  final Color? glow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: glow != null
            ? [BoxShadow(color: glow!.withValues(alpha: 0.55), blurRadius: 60, offset: const Offset(0, 24))]
            : shadow
                ? const [BoxShadow(color: Color(0x80000000), blurRadius: 40, offset: Offset(0, 18))]
                : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: FutureBuilder<Uint8List?>(
          future: ArtCache.get(track, px),
          builder: (_, s) {
            final b = s.data;
            return AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: b != null
                  ? Image.memory(b,
                      key: ValueKey(track.id),
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      width: double.infinity,
                      height: double.infinity)
                  : _ArtPlaceholder(key: const ValueKey('ph'), seed: track.albumId),
            );
          },
        ),
      ),
    );
  }
}

/// Без обложки: плоская заливка из набора глубоких тонов, свой тон у каждого альбома.
class _ArtPlaceholder extends StatelessWidget {
  const _ArtPlaceholder({super.key, required this.seed});
  final int seed;

  static const _tones = [
    Color(0xFF3B2A5A), Color(0xFF1F4A4A), Color(0xFF5A2A3A), Color(0xFF2A3F5A),
    Color(0xFF4A4A1F), Color(0xFF5A3A1F),
  ];

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: _tones[seed.abs() % _tones.length],
      child: const Center(
        child: FractionallySizedBox(
          widthFactor: 0.38,
          child: FittedBox(child: Icon(CupertinoIcons.music_note, color: Color(0x99FFFFFF))),
        ),
      ),
    );
  }
}

/// Три «эквалайзерных» столбика у играющего трека.
class EqBars extends StatefulWidget {
  const EqBars({super.key, required this.animate});
  final bool animate;

  @override
  State<EqBars> createState() => _EqBarsState();
}

class _EqBarsState extends State<EqBars> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 18,
      height: 16,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < 3; i++)
              Container(
                width: 4,
                height: widget.animate
                    ? 4 + 12 * (0.5 + 0.5 * math.sin(_c.value * 2 * math.pi + i * 2.1)).abs()
                    : 5.0 + i * 2,
                decoration: BoxDecoration(color: C.accent, borderRadius: BorderRadius.circular(2)),
              ),
          ],
        ),
      ),
    );
  }
}

class TrackTile extends StatelessWidget {
  const TrackTile({super.key, required this.track, required this.onTap});

  final Track track;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final active = context.select<PlayerController, bool>((p) => p.current?.id == track.id);
    final playing = context.select<PlayerController, bool>((p) => p.playing);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Tappable(
        onTap: onTap,
        label: '${track.title}, ${track.artist}',
        color: active ? C.surface2 : C.clear,
        pressedColor: C.surface2,
        radius: 18,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              Artwork(track, size: 52, radius: 13, px: 140),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.title.copyWith(color: active ? C.accent : C.text)),
                    const SizedBox(height: 3),
                    Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.sub),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (active)
                EqBars(animate: playing)
              else
                Text(fmt(Duration(milliseconds: track.durationMs)), style: T.caption),
              const SizedBox(width: 6),
            ],
          ),
        ),
      ),
    );
  }
}

class PlayShuffleRow extends StatelessWidget {
  const PlayShuffleRow({super.key, required this.tracks});
  final List<Track> tracks;

  @override
  Widget build(BuildContext context) {
    final pc = context.read<PlayerController>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Row(
        children: [
          Expanded(
            flex: 6,
            child: _Pill(
              icon: CupertinoIcons.play_fill,
              label: 'Играть',
              filled: true,
              onTap: () => pc.play(tracks, 0),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 5,
            child: _Pill(
              icon: CupertinoIcons.shuffle,
              label: 'Вперемешку',
              onTap: () => pc.play(tracks, DateTime.now().microsecondsSinceEpoch % tracks.length,
                  shuffled: true),
            ),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label, required this.onTap, this.filled = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final fg = filled ? C.onAccent : C.text;
    return Tappable(
      onTap: onTap,
      label: label,
      color: filled ? C.accent : C.surface2,
      pressedColor: filled ? C.accentPressed : C.surface3,
      radius: 26,
      child: SizedBox(
        height: 52,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: fg, size: 18),
            const SizedBox(width: 8),
            Text(label, style: TextStyle(color: fg, fontSize: 16, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

class StateView extends StatelessWidget {
  const StateView({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: const BoxDecoration(color: C.surface2, shape: BoxShape.circle),
              child: Icon(icon, size: 38, color: C.accent),
            ),
            const SizedBox(height: 20),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: C.text, fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.8)),
            const SizedBox(height: 8),
            Text(text, textAlign: TextAlign.center, style: T.sub.copyWith(fontSize: 15, height: 1.4)),
            if (actionLabel != null) ...[
              const SizedBox(height: 24),
              Tappable(
                onTap: onAction!,
                color: C.accent,
                pressedColor: C.accentPressed,
                radius: 26,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 15),
                  child: Text(actionLabel!,
                      style: const TextStyle(
                          color: C.onAccent, fontSize: 16, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Плавающий мини-плеер: стекло, кольцо прогресса вокруг кнопки паузы.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final pc = context.watch<PlayerController>();
    final t = pc.current;
    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      alignment: Alignment.bottomCenter,
      child: t == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(context, rootNavigator: true).push(nowPlayingRoute()),
                child: Semantics(
                  button: true,
                  label: 'Открыть плеер: ${t.title}',
                  child: Glass(
                    radius: 26,
                    child: SizedBox(
                      height: 64,
                      child: Row(
                        children: [
                          const SizedBox(width: 8),
                          Artwork(t, size: 48, radius: 15, px: 120),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(t.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: T.title.copyWith(fontSize: 15)),
                                Text(t.artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: T.sub.copyWith(fontSize: 13)),
                              ],
                            ),
                          ),
                          _RingButton(track: t, pc: pc),
                          const SizedBox(width: 2),
                          _SkipButton(onTap: pc.next),
                          const SizedBox(width: 6),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _RingButton extends StatelessWidget {
  const _RingButton({required this.track, required this.pc});
  final Track track;
  final PlayerController pc;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: pc.playing ? 'Пауза' : 'Играть',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          pc.toggle();
        },
        child: SizedBox(
          width: 52,
          height: 52,
          child: StreamBuilder<Duration>(
            stream: pc.position,
            builder: (_, s) {
              final total = track.durationMs;
              final p = total > 0 ? ((s.data?.inMilliseconds ?? 0) / total).clamp(0.0, 1.0) : 0.0;
              return CustomPaint(
                painter: _RingPainter(p),
                child: Icon(pc.playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
                    size: 20, color: C.text),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.p);
  final double p;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: size.width / 2 - 3);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Color(0x26FFFFFF);
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = C.accent;
    canvas.drawArc(rect, 0, math.pi * 2, false, base);
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * p, false, fg);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.p != p;
}

class _SkipButton extends StatelessWidget {
  const _SkipButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Следующий трек',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: const SizedBox(
          width: 44,
          height: 52,
          child: Icon(CupertinoIcons.forward_fill, size: 22, color: C.text),
        ),
      ),
    );
  }
}
