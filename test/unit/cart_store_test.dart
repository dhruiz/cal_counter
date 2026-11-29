import 'package:cal_counter/data/repositories/drift_transaction_runner.dart';
import 'package:cal_counter/data/repositories/food_repository_impl.dart';
import 'package:cal_counter/data/repositories/purchase_repository_impl.dart';
import 'package:cal_counter/data/repositories/shopping_list_repository_impl.dart';
import 'package:cal_counter/domain/entities/food.dart';
import 'package:cal_counter/domain/entities/shopping_list.dart';
import 'package:cal_counter/domain/services/cart_matching.dart';
import 'package:cal_counter/domain/services/store_totals.dart';
import 'package:cal_counter/domain/usecases/cart.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_db.dart';

void main() {
  group('emparejar por tienda', () {
    const leche = Food(id: 1, nombre: 'Leche entera');
    ShoppingItem comprado(int id, String tienda) => ShoppingItem(
      id: id,
      listaId: 1,
      texto: 'Leche entera',
      alimentoId: 1,
      comprado: true,
      compraId: id,
      precioCent: 100,
      tiendaCompra: tienda,
    );

    test('lo comprado en otra tienda no cuenta como en el carrito', () {
      final items = [comprado(1, 'Mercadona')];
      expect(findItemForFood(items, leche)?.id, 1);
      expect(findItemForFood(items, leche, tienda: 'mercadona ')?.id, 1);
      expect(findItemForFood(items, leche, tienda: 'Lidl'), isNull);
      expect(boughtElsewhere(items.single, 'Lidl'), isTrue);
      expect(boughtElsewhere(items.single, 'MERCADONA'), isFalse);
      expect(boughtElsewhere(items.single, null), isFalse);
    });

    test('si hay un pendiente del mismo alimento, va a ese', () {
      final items = [
        comprado(1, 'Mercadona'),
        const ShoppingItem(
          id: 2,
          listaId: 1,
          texto: 'Leche entera',
          alimentoId: 1,
        ),
      ];
      expect(findItemForFood(items, leche, tienda: 'Lidl')?.id, 2);
    });

    test('totales por tienda en el orden de compra', () {
      final items = [
        ShoppingItem(
          id: 1,
          listaId: 1,
          texto: 'A',
          comprado: true,
          compraId: 3,
          precioCent: 200,
          unidades: 2,
          tiendaCompra: 'Lidl',
        ),
        ShoppingItem(
          id: 2,
          listaId: 1,
          texto: 'B',
          comprado: true,
          compraId: 1,
          precioCent: 150,
          tiendaCompra: 'Mercadona',
        ),
        ShoppingItem(
          id: 3,
          listaId: 1,
          texto: 'C',
          comprado: true,
          compraId: 2,
          precioCent: 100,
          tiendaCompra: 'mercadona',
        ),
        // Marcado a mano sin precio: no suma.
        const ShoppingItem(id: 4, listaId: 1, texto: 'D', comprado: true),
        const ShoppingItem(id: 5, listaId: 1, texto: 'E'),
      ];
      expect(totalsByStore(items), const [
        StoreTotal(tienda: 'Mercadona', totalCent: 250, articulos: 2),
        StoreTotal(tienda: 'Lidl', totalCent: 400, articulos: 2),
      ]);
      expect(totalsByStore(const []), isEmpty);
    });
  });

  test(
    'AddToCart: al cambiar de tienda, el mismo producto es otra compra',
    () async {
      final db = memoryDb();
      addTearDown(db.close);
      final foods = FoodRepositoryImpl(db);
      final purchases = PurchaseRepositoryImpl(db);
      final shopping = ShoppingListRepositoryImpl(db);
      final add = AddToCart(
        shopping,
        purchases,
        foods,
        DriftTransactionRunner(db),
      );
      final lecheId = await foods.saveFood(const Food(nombre: 'Leche'));
      final leche = (await foods.getFood(lecheId))!;
      final listaId = await shopping.createList('Semana');
      await shopping.addItem(
        ShoppingItem(listaId: listaId, texto: 'Leche', alimentoId: lecheId),
      );

      await add(
        listaId: listaId,
        alimento: leche,
        precioCent: 100,
        establecimiento: 'Mercadona',
      );
      // Misma tienda: suma unidades a la misma compra.
      await add(
        listaId: listaId,
        alimento: leche,
        precioCent: 100,
        establecimiento: 'mercadona',
      );
      var items = await shopping.getItems(listaId);
      expect(items, hasLength(1));
      expect(items.single.unidades, 2);
      expect(items.single.tiendaCompra, 'Mercadona');

      // Otra tienda: compra y artículo nuevos; la de Mercadona no cambia.
      final itemId = await add(
        listaId: listaId,
        alimento: leche,
        itemId: items.single.id,
        precioCent: 90,
        establecimiento: 'Lidl',
      );
      items = await shopping.getItems(listaId);
      expect(items, hasLength(2));
      final mercadona = items.firstWhere((i) => i.tiendaCompra == 'Mercadona');
      final lidl = items.firstWhere((i) => i.tiendaCompra == 'Lidl');
      expect(lidl.id, itemId);
      expect(mercadona.unidades, 2);
      expect(mercadona.precioCent, 100);
      expect(lidl.unidades, 1);
      expect(lidl.precioCent, 90);
      expect(totalsByStore(items), const [
        StoreTotal(tienda: 'Mercadona', totalCent: 200, articulos: 2),
        StoreTotal(tienda: 'Lidl', totalCent: 90, articulos: 1),
      ]);

      // De vuelta en Lidl, se suma a la compra de Lidl.
      await add(
        listaId: listaId,
        alimento: leche,
        precioCent: 90,
        establecimiento: 'Lidl',
      );
      items = await shopping.getItems(listaId);
      expect(items, hasLength(2));
      expect(items.firstWhere((i) => i.tiendaCompra == 'Lidl').unidades, 2);
    },
  );
}
