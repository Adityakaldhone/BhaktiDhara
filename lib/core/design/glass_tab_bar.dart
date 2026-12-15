import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_fonts.dart';
import 'liquid_glass.dart';

@immutable
class GlassTabItem {
  const GlassTabItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.key,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final Key? key;
}

/// The floating Liquid Glass tab bar from the redesign canvas.
///
/// Clear glass, like the macOS Dock: the screen shows through and bends
/// at the rim. Labels and icons carry a soft halo so they stay readable
/// over any content.
///
/// The selected tab sits under a smaller glass "droplet". Changing tabs
/// slides the droplet with a spring, stretching it sideways as it moves.
/// Dragging along the bar carries the droplet under the finger; letting go
/// picks the nearest tab.
class GlassTabBar extends StatefulWidget {
  const GlassTabBar({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelect,
    this.dark = false,
  });

  final List<GlassTabItem> items;
  final int selected;
  final ValueChanged<int> onSelect;

  /// For tabs that show dark media (the Mandir).
  final bool dark;

  static const double height = 74;

  @override
  State<GlassTabBar> createState() => _GlassTabBarState();
}

class _GlassTabBarState extends State<GlassTabBar>
    with TickerProviderStateMixin {
  static const _pad = 6.0;

  /// Droplet position, in tabs (0 = first tab). Unbounded for the spring.
  late final AnimationController _pos = AnimationController.unbounded(
    vsync: this,
    value: widget.selected.toDouble(),
  );

  /// Drives the sideways stretch while the droplet travels.
  late final AnimationController _stretch = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );

  /// Swells the droplet while the finger holds it.
  late final AnimationController _hold = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );

  static final _stretchX = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1, end: 1.32), weight: 30),
    TweenSequenceItem(tween: Tween(begin: 1.32, end: .94), weight: 32),
    TweenSequenceItem(tween: Tween(begin: .94, end: 1), weight: 38),
  ]);
  static final _stretchY = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1, end: .86), weight: 30),
    TweenSequenceItem(tween: Tween(begin: .86, end: 1.05), weight: 32),
    TweenSequenceItem(tween: Tween(begin: 1.05, end: 1), weight: 38),
  ]);

  double _tabWidth = 0;
  bool _dragging = false;

  @override
  void didUpdateWidget(GlassTabBar old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected && !_dragging) {
      _slideTo(widget.selected);
    }
  }

  @override
  void dispose() {
    _pos.dispose();
    _stretch.dispose();
    _hold.dispose();
    super.dispose();
  }

  bool get _calm => MediaQuery.disableAnimationsOf(context);

  void _slideTo(int index) {
    if (_calm) {
      _pos.value = index.toDouble();
      return;
    }
    _pos.animateTo(
      index.toDouble(),
      duration: const Duration(milliseconds: 620),
      curve: const Cubic(.3, 1.45, .55, 1),
    );
    if ((_pos.value - index).abs() > .3) _stretch.forward(from: 0);
  }

  int _indexAt(double dx) =>
      ((dx - _pad) / _tabWidth).floor().clamp(0, widget.items.length - 1);

  void _pick(int index) {
    widget.onSelect(index);
    // The parent may not select it (the Mandir opens a screen instead).
    // Then the droplet goes back to the tab that is still selected.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.selected != index) _slideTo(widget.selected);
    });
  }

  void _dragStart(DragStartDetails d) {
    _dragging = true;
    _hold.forward();
    _dragUpdate(d.localPosition.dx);
  }

  void _dragUpdate(double dx) {
    final p = ((dx - _pad) / _tabWidth - .5).clamp(
      0.0,
      widget.items.length - 1.0,
    );
    final before = _pos.value.round();
    _pos.value = p;
    if (p.round() != before) HapticFeedback.selectionClick();
  }

  void _dragEnd() {
    // A plain tap also ends in a drag "cancel"; only a real drag picks a tab.
    if (!_dragging) return;
    _dragging = false;
    _hold.reverse();
    final target = _pos.value.round();
    _slideTo(target);
    if (target != widget.selected) _pick(target);
  }

  @override
  Widget build(BuildContext context) {
    final dark = widget.dark;
    final accent = dark ? const Color(0xFFFFB27A) : const Color(0xFFB3360E);
    final idle = dark ? const Color(0xFFF5EDE3) : const Color(0xFF4A3B33);
    final halo = _halo(dark);

    return LiquidGlass(
      kind: GlassKind.dock,
      tone: dark ? GlassTone.dark : GlassTone.warm,
      swell: false,
      height: GlassTabBar.height,
      child: LayoutBuilder(
        builder: (context, box) {
          _tabWidth = (box.maxWidth - _pad * 2) / widget.items.length;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) {
              final i = _indexAt(d.localPosition.dx);
              _slideTo(i);
              _pick(i);
            },
            onHorizontalDragStart: _dragStart,
            onHorizontalDragUpdate: (d) => _dragUpdate(d.localPosition.dx),
            onHorizontalDragEnd: (_) => _dragEnd(),
            onHorizontalDragCancel: _dragEnd,
            child: Stack(
              children: [
                AnimatedBuilder(
                  animation: Listenable.merge([_pos, _stretch, _hold]),
                  builder: (context, _) {
                    final t = _stretch.isAnimating ? _stretch.value : 1.0;
                    final held =
                        1 + .12 * Curves.easeOut.transform(_hold.value);
                    return Positioned(
                      left: _pad + _pos.value * _tabWidth,
                      top: 7,
                      width: _tabWidth,
                      height: 60,
                      child: Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.diagonal3Values(
                          _stretchX.transform(t) * held,
                          _stretchY.transform(t) * held,
                          1,
                        ),
                        child: _Droplet(dark: dark),
                      ),
                    );
                  },
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: _pad),
                  child: Row(
                    children: [
                      for (var i = 0; i < widget.items.length; i++)
                        Expanded(
                          child: _Tab(
                            item: widget.items[i],
                            active: i == widget.selected,
                            color: i == widget.selected ? accent : idle,
                            halo: halo,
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

/// Vibrancy for labels on clear glass: a soft glow in the opposite tone.
List<Shadow> _halo(bool dark) {
  final c = dark ? const Color(0xE60A0818) : const Color(0xF2FFFBF4);
  return [
    Shadow(color: c, blurRadius: 2),
    Shadow(color: c.withValues(alpha: c.a * .9), blurRadius: 9),
  ];
}

class _Droplet extends StatelessWidget {
  const _Droplet({required this.dark});

  final bool dark;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? [
                  Colors.white.withValues(alpha: .40),
                  Colors.white.withValues(alpha: .24),
                ]
              : [
                  // Nearly solid, so the selected tab stands out even when
                  // busy content passes under the clear bar.
                  Colors.white.withValues(alpha: .90),
                  const Color(0xBDFFF8EE),
                ],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: dark ? .32 : .9),
          width: .6,
        ),
        boxShadow: [
          BoxShadow(
            color: dark ? const Color(0x73000000) : const Color(0x4D5C2814),
            offset: const Offset(0, 4),
            blurRadius: 12,
            spreadRadius: -4,
          ),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.item,
    required this.active,
    required this.color,
    required this.halo,
  });

  final GlassTabItem item;
  final bool active;
  final Color color;
  final List<Shadow> halo;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      key: item.key,
      button: true,
      selected: active,
      label: item.label,
      excludeSemantics: true,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedScale(
            scale: active ? 1.08 : 1,
            duration: const Duration(milliseconds: 450),
            curve: kGlassSpring,
            child: Icon(
              active ? item.activeIcon : item.icon,
              size: 26,
              color: color,
              shadows: halo,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              item.label,
              maxLines: 1,
              style: AppFonts.mukta(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: color,
                height: 1.1,
              ).copyWith(shadows: halo),
            ),
          ),
        ],
      ),
    );
  }
}
