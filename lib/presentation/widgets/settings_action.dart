import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/theme_provider.dart';
import '../views/appearance_view.dart';
import '../views/categories_view.dart';
import '../views/cooking_pots_view.dart';
import '../views/data_view.dart';
import '../views/personal_data_view.dart';
import '../views/user_guide_view.dart';

enum _Ajuste {
  guia,
  datos,
  categorias,
  recipientes,
  personales,
  apariencia,
  tema,
}

/// Engranaje de Ajustes para el AppBar de las pestañas principales: abre un
/// menú con la guía de uso, Datos y respaldos, Categorías y pasillos,
/// Recipientes de cocina, Datos personales, Apariencia (paleta de colores y
/// modo) y la casilla rápida del tema oscuro.
class SettingsAction extends ConsumerWidget {
  const SettingsAction({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Con "seguir al sistema" la casilla refleja el tema que se ve.
    final oscuro = ThemeNotifier.isDarkFor(
      ref.watch(themeProvider),
      MediaQuery.platformBrightnessOf(context),
    );

    PopupMenuItem<_Ajuste> opcion(
      _Ajuste valor,
      IconData icono,
      String texto,
    ) => PopupMenuItem(
      value: valor,
      child: ListTile(
        leading: Icon(icono),
        title: Text(texto),
        contentPadding: EdgeInsets.zero,
      ),
    );

    return PopupMenuButton<_Ajuste>(
      icon: const Icon(Icons.settings),
      tooltip: 'Ajustes',
      onSelected: (v) {
        switch (v) {
          case _Ajuste.guia:
            UserGuideView.open(context);
          case _Ajuste.datos:
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const DataView()),
            );
          case _Ajuste.categorias:
            CategoriesView.open(context);
          case _Ajuste.recipientes:
            CookingPotsView.open(context);
          case _Ajuste.personales:
            PersonalDataView.open(context);
          case _Ajuste.apariencia:
            AppearanceView.open(context);
          case _Ajuste.tema:
            ref.read(themeProvider.notifier).setDark(!oscuro);
        }
      },
      itemBuilder: (_) => [
        opcion(_Ajuste.guia, Icons.menu_book_outlined, 'Guía de uso'),
        const PopupMenuDivider(),
        opcion(_Ajuste.datos, Icons.import_export, 'Datos y respaldos'),
        opcion(
          _Ajuste.categorias,
          Icons.category_outlined,
          'Categorías y pasillos',
        ),
        opcion(
          _Ajuste.recipientes,
          Icons.soup_kitchen_outlined,
          'Recipientes de cocina',
        ),
        opcion(_Ajuste.personales, Icons.person_outline, 'Datos personales'),
        const PopupMenuDivider(),
        opcion(_Ajuste.apariencia, Icons.palette_outlined, 'Apariencia'),
        CheckedPopupMenuItem(
          value: _Ajuste.tema,
          checked: oscuro,
          child: const Text('Tema oscuro'),
        ),
      ],
    );
  }
}
