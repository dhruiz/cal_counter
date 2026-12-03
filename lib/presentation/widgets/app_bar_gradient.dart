import 'package:flutter/material.dart';

import '../../core/app_colors.dart';

/// Fondo en degradado de la barra superior con los colores de la paleta
/// (`AppBar(flexibleSpace: const AppBarGradient())`). El texto y los iconos
/// de la barra los pone el tema (`appBarTheme.foregroundColor`).
class AppBarGradient extends StatelessWidget {
  const AppBarGradient({super.key});

  @override
  Widget build(BuildContext context) => SizedBox.expand(
    child: DecoratedBox(
      decoration: BoxDecoration(gradient: context.colores.degradadoBarra),
    ),
  );
}
