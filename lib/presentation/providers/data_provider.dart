import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants.dart';
import '../../data/backup/full_backup.dart';
import '../../data/backup/legacy_db.dart';
import '../../data/backup/repertoire_codec.dart';
import '../../domain/entities/repertoire.dart';
import '../../domain/usecases/repertoire_exchange.dart';
import 'core_providers.dart';

export 'core_providers.dart';

/// Claves de SharedPreferences del arranque.
const String kOnboardingDone = 'onboarding_completado';
const String kLegacyMigrated = 'migracion_legado_hecha';

final exportRepertoireProvider = Provider<ExportRepertoire>(
  (ref) => ExportRepertoire(
    ref.watch(foodRepositoryProvider),
    ref.watch(recipeRepositoryProvider),
    ref.watch(categoryRepositoryProvider),
  ),
);

final importRepertoireProvider = Provider<ImportRepertoire>(
  (ref) => ImportRepertoire(
    ref.watch(foodRepositoryProvider),
    ref.watch(recipeRepositoryProvider),
    ref.watch(transactionRunnerProvider),
    ref.watch(categoryRepositoryProvider),
  ),
);

final fullBackupProvider = Provider<FullBackupService>(
  (ref) => FullBackupService(ref.watch(appDatabaseProvider)),
);

final migrateLegacyProvider = Provider<MigrateLegacyData>(
  (ref) => MigrateLegacyData(
    foods: ref.watch(foodRepositoryProvider),
    purchases: ref.watch(purchaseRepositoryProvider),
    shopping: ref.watch(shoppingListRepositoryProvider),
    recipes: ref.watch(recipeRepositoryProvider),
    meals: ref.watch(mealRepositoryProvider),
    tx: ref.watch(transactionRunnerProvider),
  ),
);

/// Lee la lista de frutas y verduras incluida (CIQUAL 2025 o USDA SR Legacy).
/// Se usa una vez (al incorporarla), así que no se guarda en memoria: ni el
/// texto en la caché de assets ni el repertorio decodificado.
Future<Repertoire> loadProduceCatalog() async {
  final json = await rootBundle.loadString(
    AppConstants.produceCatalogAsset,
    cache: false,
  );
  return RepertoireCodec.decode(json);
}

/// Ruta de la base de datos de la versión anterior si existe y aún no se
/// migró. El archivo nunca se modifica.
final legacyDatabaseProvider = FutureProvider<String?>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool(kLegacyMigrated) ?? false) return null;
  try {
    final dir = await getApplicationDocumentsDirectory();
    final path = p.join(dir.path, kLegacyDatabaseName);
    return File(path).existsSync() ? path : null;
  } catch (_) {
    return null;
  }
});

/// ¿Hay que mostrar la pantalla de bienvenida? Solo la primera vez y con el
/// repertorio vacío.
final needsOnboardingProvider = FutureProvider<bool>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool(kOnboardingDone) ?? false) return false;
  final foods = await ref.read(foodRepositoryProvider).search('', limit: 1);
  if (foods.isNotEmpty) {
    await prefs.setBool(kOnboardingDone, true);
    return false;
  }
  return true;
});

/// Versión de la lista de frutas y verduras incluida en la app. Al subirla,
/// la lista se vuelve a fusionar sola al abrir la app, sin duplicar: los
/// alimentos se emparejan por uuid y se conservan los valores del usuario.
const int kProduceCatalogVersion = 1;

/// Clave de SharedPreferences con la última versión de la lista incorporada.
const String kProduceCatalogVersionKey = 'catalogo_frutas_version';

/// Ajustes que describen el contenido de la base de datos: al restaurar un
/// respaldo que no los trae (anterior a la lista) se borran, y la lista se
/// vuelve a incorporar sola.
const Set<String> kAjustesDeLosDatos = {kProduceCatalogVersionKey};

/// Marca la lista de frutas y verduras de esta versión como ya incorporada,
/// para que no se importe sola.
Future<void> markProduceCatalogDone() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setInt(kProduceCatalogVersionKey, kProduceCatalogVersion);
}

/// Al abrir la app, incorpora la lista de frutas y verduras una sola vez por
/// versión (las instalaciones que ya tenían datos la reciben sin hacer nada).
/// Devuelve los alimentos añadidos. Si falla no se marca y se reintenta en el
/// próximo arranque. Quien eligió «Empezar vacío» ya la tiene marcada.
final autoImportProduceProvider = FutureProvider<int>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  final hecha = prefs.getInt(kProduceCatalogVersionKey) ?? 0;
  if (hecha >= kProduceCatalogVersion) return 0;
  final r = await ref.read(importRepertoireProvider)(
    await loadProduceCatalog(),
  );
  await prefs.setInt(kProduceCatalogVersionKey, kProduceCatalogVersion);
  return r.nuevos;
});

Future<void> markOnboardingDone() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(kOnboardingDone, true);
}

Future<void> markLegacyMigrated() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(kLegacyMigrated, true);
}

/// Borra la base de datos de la versión anterior (con los archivos auxiliares
/// de SQLite, si quedaron) cuando el usuario no quiere importarla. Aunque el
/// borrado falle se da por resuelta, para que el aviso no vuelva a salir. Lo
/// que ya está en la app no cambia: es otro archivo.
Future<void> discardLegacyDatabase(String path) async {
  try {
    for (final sufijo in const ['', '-journal', '-wal', '-shm']) {
      final f = File('$path$sufijo');
      if (f.existsSync()) f.deleteSync();
    }
  } finally {
    await markLegacyMigrated();
  }
}

/// Guarda una copia del estado actual antes de restaurar un respaldo.
/// Devuelve la ruta del archivo.
Future<String?> saveAutomaticBackup(FullBackupService service) async {
  try {
    final dir = await getApplicationDocumentsDirectory();
    final ts = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;
    final file = File(p.join(dir.path, 'respaldo_automatico_$ts.json'));
    await file.writeAsString(await service.export());
    return file.path;
  } catch (_) {
    return null;
  }
}
