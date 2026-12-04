import '../repositories/purchase_repository.dart';
import '../repositories/transaction_runner.dart';
import '../services/dates.dart';
import 'inventory.dart';

/// Mantiene solo el historial de compras de los últimos 3 meses.
///
/// Borra las compras anteriores a [threeMonthsAgo] **excepto la última de cada
/// presentación**, para no perder nunca su último precio y fecha. Antes
/// consolida el inventario de casa ([inventario]) a esa fecha, para que lo que
/// queda no cambie al desaparecer esas compras (en la misma transacción si se
/// indica [tx]). Devuelve cuántas compras se borraron.
class PurgeOldPurchases {
  final PurchaseRepository repository;
  final ConsolidateInventory? inventario;
  final TransactionRunner? tx;

  PurgeOldPurchases(this.repository, {this.inventario, this.tx});

  Future<int> call({DateTime? now}) {
    final corte = threeMonthsAgo(now ?? DateTime.now());
    Future<int> purgar() async {
      await inventario?.call(corte);
      return repository.purgeBefore(corte);
    }

    final t = tx;
    return t == null ? purgar() : t(purgar);
  }
}
