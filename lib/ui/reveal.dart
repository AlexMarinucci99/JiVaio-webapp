import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Reveals a block once, when it reaches the viewport (including cached rows).
class Reveal extends StatefulWidget {
  const Reveal({
    required this.child,
    this.delayMs = 0,
    this.onShown,
    this.alreadyShown = false,
    super.key,
  });
  final Widget child;
  final bool alreadyShown;
  final int delayMs;
  final VoidCallback? onShown;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this);
  ScrollPosition? _position;
  bool _queued = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) || widget.alreadyShown) {
      _stopListening();
      _started = true;
      _controller.value = 1;
    } else if (!_started) {
      _stopListening();
      MediaQuery.sizeOf(context);
      _position = Scrollable.maybeOf(context)?.position;
      _position?.addListener(_schedule);
      _schedule();
    }
  }

  void _stopListening() {
    _position?.removeListener(_schedule);
    _position = null;
  }

  void _schedule() {
    if (_queued) return;
    _queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _queued = false;
      if (!mounted || _started) return;
      final box = context.findRenderObject()! as RenderBox;
      final viewport = RenderAbstractViewport.maybeOf(box);
      if (viewport != null && box.hasSize) {
        final top = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
        if (top >= viewport.paintBounds.bottom || top + box.size.height <= 0) {
          return;
        }
      }
      _started = true;
      _stopListening();
      widget.onShown?.call();
      _controller.forward();
    });
  }

  @override
  void dispose() {
    _stopListening();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_started) _schedule();
    final total = 390 + widget.delayMs;
    _controller.duration = Duration(milliseconds: total);
    final progress = _controller.drive(
      CurveTween(
        curve: Interval(widget.delayMs / total, 1, curve: Curves.easeOutCubic),
      ),
    );
    return FadeTransition(
      alwaysIncludeSemantics: true,
      opacity: Tween<double>(begin: .28, end: 1).animate(progress),
      child: AnimatedBuilder(
        animation: progress,
        builder: (_, child) => Transform.translate(
          offset: Offset(0, 16 * (1 - progress.value)),
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}
