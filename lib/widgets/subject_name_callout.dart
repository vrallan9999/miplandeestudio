import 'dart:async';

import 'package:material_ui/material_ui.dart';

const _calloutBackground = Color(0xFF101418);
const _calloutDuration = Duration(seconds: 3);

/// Muestra un único cuadro flotante con el nombre completo de una materia.
///
/// El cuadro se cierra al tocar fuera, al iniciar un scroll, al mostrarse otro
/// cuadro o pasado unos segundos.
class SubjectNameCallout {
  static OverlayEntry? _entry;
  static Timer? _timer;
  static String? _activeCode;
  static final GlobalKey _calloutKey = GlobalKey();

  static void show({
    required BuildContext anchorContext,
    required String code,
    required String name,
  }) {
    final overlay = Overlay.maybeOf(anchorContext, rootOverlay: true);
    if (overlay == null) {
      return;
    }
    dismiss();
    final anchor = anchorContext.findRenderObject();
    Rect? anchorRect;
    if (anchor is RenderBox && anchor.attached) {
      anchorRect = anchor.localToGlobal(Offset.zero) & anchor.size;
    }
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (overlayContext) {
        final mediaQuery = MediaQuery.of(overlayContext);
        final screenSize = mediaQuery.size;
        final viewPadding = mediaQuery.padding;
        const margin = 16.0;
        const gap = 8.0;
        const estimatedHeight = 60.0;
        final maxWidth = (screenSize.width - margin * 2).clamp(0.0, 420.0);
        final maxLeft = screenSize.width - maxWidth - margin;
        final left = anchorRect == null
            ? margin
            : anchorRect.left
                  .clamp(margin, maxLeft < margin ? margin : maxLeft)
                  .toDouble();
        final minTop = viewPadding.top + margin;
        final maxTop =
            screenSize.height - viewPadding.bottom - margin - estimatedHeight;
        var top = anchorRect == null ? minTop : anchorRect.bottom + gap;
        if (anchorRect != null && top > maxTop) {
          top = anchorRect.top - gap - estimatedHeight;
        }
        top = top.clamp(minTop, maxTop < minTop ? minTop : maxTop).toDouble();
        return Positioned(
          left: left,
          top: top,
          child: AbsorbPointer(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Material(
                key: ValueKey('subject-name-callout-$code'),
                color: _calloutBackground,
                elevation: 8,
                shadowColor: const Color(0x66000000),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Text(
                    name,
                    key: _calloutKey,
                    maxLines: 2,
                    softWrap: true,
                    overflow: TextOverflow.visible,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w400,
                      height: 1.3,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
    _entry = entry;
    _activeCode = code;
    overlay.insert(entry);
    _timer = Timer(_calloutDuration, () {
      if (_entry == entry) {
        dismiss();
      }
    });
  }

  static void dismiss() {
    _timer?.cancel();
    _timer = null;
    final entry = _entry;
    _entry = null;
    _activeCode = null;
    if (entry != null) {
      if (entry.mounted) {
        entry.remove();
      }
      entry.dispose();
    }
  }

  static void dismissForCode(String code) {
    if (_activeCode == code) {
      dismiss();
    }
  }

  static bool containsGlobalPosition(Offset position) {
    if (_entry == null) {
      return false;
    }
    final renderObject = _calloutKey.currentContext?.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.attached) {
      return false;
    }
    final rect = renderObject.localToGlobal(Offset.zero) & renderObject.size;
    return rect.contains(position);
  }
}

/// Envuelve la aplicación para cerrar el cuadro de nombre al tocar fuera o
/// iniciar un desplazamiento.
class SubjectNameCalloutHost extends StatefulWidget {
  const SubjectNameCalloutHost({super.key, required this.child});

  final Widget child;

  @override
  State<SubjectNameCalloutHost> createState() => _SubjectNameCalloutHostState();
}

class _SubjectNameCalloutHostState extends State<SubjectNameCalloutHost> {
  @override
  void dispose() {
    SubjectNameCallout.dismiss();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification is ScrollStartNotification ||
            notification is ScrollUpdateNotification) {
          SubjectNameCallout.dismiss();
        }
        return false;
      },
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (event) {
          if (!SubjectNameCallout.containsGlobalPosition(event.position)) {
            SubjectNameCallout.dismiss();
          }
        },
        child: widget.child,
      ),
    );
  }
}
