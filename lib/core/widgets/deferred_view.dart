import 'package:flutter/material.dart';

typedef LibraryLoader = Future<void> Function();

final Set<LibraryLoader> _loadedLibraries = <LibraryLoader>{};

/// Loads a Dart deferred library once and renders [builder] synchronously on
/// all subsequent builds.
class DeferredWidget extends StatefulWidget {
  const DeferredWidget({
    super.key,
    required this.loader,
    required this.builder,
    this.placeholder,
  });

  final LibraryLoader loader;
  final Widget Function() builder;
  final Widget? placeholder;

  @override
  State<DeferredWidget> createState() => _DeferredWidgetState();
}

class _DeferredWidgetState extends State<DeferredWidget> {
  late bool _ready = _loadedLibraries.contains(widget.loader);

  @override
  void initState() {
    super.initState();
    if (!_ready) {
      widget.loader().then((_) {
        _loadedLibraries.add(widget.loader);
        if (mounted) setState(() => _ready = true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) return widget.builder();
    return widget.placeholder ??
        const Scaffold(
          backgroundColor: Color(0xFFFCF6E8),
          body: SizedBox.shrink(),
        );
  }
}

/// Pushes a deferred route synchronously so transitions and widget tests track
/// route navigation immediately while [DeferredWidget] resolves [loader].
Future<T?> pushDeferredRoute<T>(
  BuildContext context, {
  required LibraryLoader loader,
  required Widget Function() builder,
  bool replace = false,
}) {
  final route = MaterialPageRoute<T>(
    builder: (_) => DeferredWidget(
      loader: loader,
      builder: builder,
    ),
  );
  return replace
      ? Navigator.of(context).pushReplacement<T, Object?>(route)
      : Navigator.of(context).push<T>(route);
}
