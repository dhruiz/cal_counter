import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/services/home_screen_widget.dart';

/// Widget «Balance del día» de Android (`BalanceWidget.kt`): guarda los datos
/// y redibuja los widgets colocados. En otras plataformas no hace nada.
class AndroidHomeScreenWidget implements HomeScreenWidget {
  static const MethodChannel canal = MethodChannel('cal_counter/widget');

  @override
  Future<void> mostrarBalance(BalanceWidgetData datos) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await canal.invokeMethod<void>('mostrarBalance', datos.toMap());
    } on MissingPluginException {
      // Sin la parte nativa (tests): no hay widget que actualizar.
    } on PlatformException catch (e, st) {
      // El widget es un extra: un fallo no debe molestar en la app.
      log('No se pudo actualizar el widget', error: e, stackTrace: st);
    }
  }
}
