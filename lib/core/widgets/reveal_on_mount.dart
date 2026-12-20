import 'dart:async';

import 'package:flutter/widgets.dart';

/// Lleva a la vista lo que acaba de aparecer dentro de una lista.
///
/// Un formulario o una confirmación nacen bajo la fila que se ha tocado, y esa
/// fila puede estar al pie de la ventana: sin esto quedarían por debajo del
/// borde y parecería que el toque no ha hecho nada. Solo corre al montar, así
/// que quien salte de una fila a otra tiene que darle una `key` distinta.
class RevealOnMount extends StatefulWidget {
  const RevealOnMount({super.key, required this.child});

  final Widget child;

  @override
  State<RevealOnMount> createState() => _RevealOnMountState();
}

class _RevealOnMountState extends State<RevealOnMount> {
  @override
  void initState() {
    super.initState();
    // Después del frame: durante el `build` todavía no hay geometría que
    // consultar.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final position = Scrollable.maybeOf(context)?.position;
      if (position == null) return;
      // Centrado si cabe entero. Si no, desde arriba: centrar algo más alto
      // que la ventana esconde justo el principio.
      final fits = context.size!.height <= position.viewportDimension;
      unawaited(
        Scrollable.ensureVisible(
          context,
          alignment: fits ? 0.5 : 0,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
