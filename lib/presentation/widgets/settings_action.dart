import 'package:flutter/material.dart';

import '../views/settings_view.dart';

/// Engranaje de Ajustes para el AppBar de las pestañas principales.
class SettingsAction extends StatelessWidget {
  const SettingsAction({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.settings),
      tooltip: 'Ajustes',
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const SettingsView()),
      ),
    );
  }
}
