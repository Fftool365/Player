import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart' show LoopMode;
import 'package:provider/provider.dart';

import '../data.dart';
import '../player.dart';
import '../theme.dart';
import '../ui.dart';

Route<void> nowPlayingRoute() => PageRouteBuilder<void>(
      opaque: false,
      transitionDuration: const Duration(milliseconds: 440),
      reverseTransitionDuration: const Duration(milliseconds: 320),
      pageBuilder: (_, __, ___) => const NowPlayingScreen(),
      transitionsBuilder: (_, anim, __, child) => SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero).animate(
          CurvedAnimation(parent: anim, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic),
        ),
        child: child,
      ),
    );

class NowPlayingScreen extends StatefulWidget {
  const NowPlayingScreen({super.key});

  @override
  State<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends State<NowPlayingScreen> {
  double _drag = 0;
  bool _dragging = false;

  void _end(DragEndDetails d) {
    if (_drag > 140 || (d.primaryVelocity ?? 0) > 900) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _drag = 0;
        _dragging = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pc = context.watch<PlayerController>();
    final t = pc.current;
    if (t == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).maybePop();
      });
      return const SizedBox.shrink();
    }

    return AnimatedContainer(
      duration: _dragging ? Duration.zero : const Duration(milliseconds: 260),
      curve: Curves.easeOut,
      transform: Matrix4.translationValues(0, _drag, 0),
      child: GestureDetector(
        onVerticalDragStart: (_) => setState(() => _dragging = true),
        onVerticalDragUpdate: (d) => setState(() => _drag = math.max(0, _drag + d.delta.dy)),
        onVerticalDragEnd: _end,
        child: ClipRRect(
          borderRadius: BorderRadius.vertical(top: Radius.circular(_drag > 0 ? 28 : 0)),
          child: DominantColor(
            track: t,
            builder: (context, dc) => DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    dc.withValues(alpha: 0.85),
                    Color.lerp(dc, C.bg, 0.72)!,
                    C.bg,
                  ],
                  stops: const [0, 0.55, 1],
                ),
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 26),
                  child: Column(
                    children: [
                      const SizedBox(height: 8),
                      _Handle(onTap: () => Navigator.of(context).pop()),
                      Expanded(
                        child: Center(
                          child: AnimatedScale(
                            scale: pc.playing ? 1.0 : 0.84,
                            duration: const Duration(milliseconds: 420),
                            curve: Curves.easeOutBack,
                            child: AspectRatio(
                              aspectRatio: 1,
                              child: Artwork(t, radius: 26, px: 800, glow: dc),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: C.text,
                                    fontSize: 28,
                                    height: 1.1,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -1)),
                            const SizedBox(height: 6),
                            Text(t.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Color(0xCCFFFFFF), fontSize: 18, letterSpacing: -0.3)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      _Wave(track: t),
                      const SizedBox(height: 14),
                      _Transport(pc: pc),
                      const SizedBox(height: 22),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Handle extends StatelessWidget {
  const _Handle({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Свернуть плеер',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: const SizedBox(
          width: 96,
          height: 28,
          child: Center(
            child: SizedBox(
              width: 38,
              height: 5,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Color(0x66FFFFFF),
                  borderRadius: BorderRadius.all(Radius.circular(3)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Перемотка в виде «волны»: форма псевдослучайная, но своя у каждого трека.
class _Wave extends StatefulWidget {
  const _Wave({required this.track});
  final Track track;

  @override
  State<_Wave> createState() => _WaveState();
}

class _WaveState extends State<_Wave> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final pc = context.read<PlayerController>();
    final total = widget.track.durationMs.toDouble();
    final seed = (widget.track.id % 997) / 31.0;

    return StreamBuilder<Duration>(
      stream: pc.position,
      builder: (_, snap) {
        final pos = (snap.data ?? Duration.zero).inMilliseconds.toDouble();
        final v = _drag ?? (total > 0 ? (pos / total).clamp(0.0, 1.0) : 0.0);
        final shown = Duration(milliseconds: (v * total).round());
        final left = Duration(milliseconds: (total - v * total).round());
        return Column(
          children: [
            LayoutBuilder(builder: (_, box) {
              double frac(double dx) => (dx / box.maxWidth).clamp(0.0, 1.0);
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (d) {
                  HapticFeedback.selectionClick();
                  setState(() => _drag = frac(d.localPosition.dx));
                },
                onHorizontalDragUpdate: (d) => setState(() => _drag = frac(d.localPosition.dx)),
                onHorizontalDragCancel: () => setState(() => _drag = null),
                onHorizontalDragEnd: (_) {
                  final f = _drag;
                  setState(() => _drag = null);
                  if (f != null) pc.seek(Duration(milliseconds: (f * total).round()));
                },
                onTapUp: (d) =>
                    pc.seek(Duration(milliseconds: (frac(d.localPosition.dx) * total).round())),
                child: SizedBox(
                  height: 52,
                  width: double.infinity,
                  child: CustomPaint(painter: _WavePainter(seed, v, _drag != null)),
                ),
              );
            }),
            const SizedBox(height: 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(fmt(shown), style: T.caption.copyWith(color: const Color(0xCCFFFFFF))),
                Text('−${fmt(left)}', style: T.caption.copyWith(color: const Color(0xCCFFFFFF))),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.seed, this.progress, this.active);
  final double seed;
  final double progress;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    const n = 46;
    final step = size.width / n;
    final w = step * 0.56;
    final played = Paint()..color = C.accent;
    final rest = Paint()..color = const Color(0x40FFFFFF);
    for (var i = 0; i < n; i++) {
      final a = math.sin(i * 0.63 + seed) * 0.5 + 0.5;
      final b = math.sin(i * 0.21 + seed * 1.7) * 0.5 + 0.5;
      var h = (0.22 + 0.78 * a * b) * size.height;
      if (active && (i / n - progress).abs() < 0.03) h = math.min(size.height, h * 1.25);
      final x = i * step + (step - w) / 2;
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, (size.height - h) / 2, w, h),
        Radius.circular(w / 2),
      );
      canvas.drawRRect(r, (i + 0.5) / n <= progress ? played : rest);
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.progress != progress || old.seed != seed || old.active != active;
}

class _Transport extends StatelessWidget {
  const _Transport({required this.pc});
  final PlayerController pc;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _Btn(
          icon: CupertinoIcons.shuffle,
          size: 22,
          active: pc.shuffle,
          label: pc.shuffle ? 'Перемешивание включено' : 'Перемешивание выключено',
          onTap: pc.toggleShuffle,
        ),
        _Btn(icon: CupertinoIcons.backward_fill, size: 32, label: 'Предыдущий трек', onTap: pc.previous),
        _PlayButton(playing: pc.playing, onTap: pc.toggle),
        _Btn(icon: CupertinoIcons.forward_fill, size: 32, label: 'Следующий трек', onTap: pc.next),
        _Btn(
          icon: pc.loop == LoopMode.one ? CupertinoIcons.repeat_1 : CupertinoIcons.repeat,
          size: 22,
          active: pc.loop != LoopMode.off,
          label: pc.loop == LoopMode.off
              ? 'Повтор выключен'
              : pc.loop == LoopMode.all
                  ? 'Повтор всех'
                  : 'Повтор одного',
          onTap: pc.cycleLoop,
        ),
      ],
    );
  }
}

class _PlayButton extends StatefulWidget {
  const _PlayButton({required this.playing, required this.onTap});
  final bool playing;
  final VoidCallback onTap;

  @override
  State<_PlayButton> createState() => _PlayButtonState();
}

class _PlayButtonState extends State<_PlayButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.playing ? 'Пауза' : 'Играть',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: () {
          HapticFeedback.mediumImpact();
          widget.onTap();
        },
        child: AnimatedScale(
          scale: _down ? 0.92 : 1,
          duration: const Duration(milliseconds: 110),
          child: Container(
            width: 78,
            height: 78,
            decoration: const BoxDecoration(color: C.accent, shape: BoxShape.circle),
            child: Icon(widget.playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
                size: 34, color: C.onAccent),
          ),
        ),
      ),
    );
  }
}

class _Btn extends StatefulWidget {
  const _Btn({
    required this.icon,
    required this.size,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final double size;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  State<_Btn> createState() => _BtnState();
}

class _BtnState extends State<_Btn> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onTap();
        },
        child: AnimatedScale(
          scale: _down ? 0.86 : 1,
          duration: const Duration(milliseconds: 100),
          child: Container(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: widget.active ? const Color(0x26FFFFFF) : C.clear,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Icon(widget.icon, size: widget.size, color: widget.active ? C.accent : C.text),
          ),
        ),
      ),
    );
  }
}
