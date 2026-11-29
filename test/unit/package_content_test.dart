import 'package:cal_counter/data/backup/repertoire_codec.dart';
import 'package:cal_counter/data/repositories/drift_transaction_runner.dart';
import 'package:cal_counter/data/repositories/food_repository_impl.dart';
import 'package:cal_counter/data/repositories/recipe_repository_impl.dart';
import 'package:cal_counter/domain/entities/food.dart';
import 'package:cal_counter/domain/entities/purchase.dart';
import 'package:cal_counter/domain/services/package_content.dart';
import 'package:cal_counter/domain/services/package_suggestion.dart';
import 'package:cal_counter/domain/usecases/food_registration.dart';
import 'package:cal_counter/domain/usecases/repertoire_exchange.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_db.dart';

PurchaseRecord _record(FoodPackage p, {Food? food, int precio = 300}) =>
    PurchaseRecord(
      compra: Purchase(
        presentacionId: 1,
        fecha: DateTime(2026, 11, 29),
        precioCent: precio,
        establecimiento: 'Súper',
      ),
      presentacion: p,
      alimento: food ?? const Food(id: 1, nombre: 'Huevos'),
    );

void main() {
  group('contenido con unidad', () {
    test('formato legible', () {
      expect(formatContenido(500, ContentUnit.g), '500 g');
      expect(formatContenido(1000, ContentUnit.g), '1 kg');
      expect(formatContenido(1500, ContentUnit.ml), '1,5 L');
      expect(formatContenido(750, ContentUnit.ml), '750 ml');
      expect(formatContenido(18, ContentUnit.ud), '18 uds.');
      expect(formatContenido(1, ContentUnit.ud), '1 ud.');
      const huevos = FoodPackage(
        alimentoId: 1,
        contenido: 18,
        unidad: ContentUnit.ud,
      );
      expect(packageContentText(huevos, FoodUnit.g), '18 uds.');
      // Sin unidad: la del alimento.
      const leche = FoodPackage(alimentoId: 1, contenido: 1000);
      expect(packageContentText(leche, FoodUnit.ml), '1 L');
      expect(
        packageContentText(const FoodPackage(alimentoId: 1), FoodUnit.g),
        isNull,
      );
    });

    test('opciones y unidad para editar', () {
      expect(ContentInputUnit.opcionesPara(FoodUnit.g), [
        ContentInputUnit.g,
        ContentInputUnit.kg,
        ContentInputUnit.ud,
      ]);
      expect(ContentInputUnit.opcionesPara(FoodUnit.ml), [
        ContentInputUnit.ml,
        ContentInputUnit.l,
        ContentInputUnit.ud,
      ]);
      expect(ContentInputUnit.opcionesPara(null), ContentInputUnit.values);
      expect(
        ContentInputUnit.paraMostrar(ContentUnit.g, 2000),
        ContentInputUnit.kg,
      );
      expect(
        ContentInputUnit.paraMostrar(ContentUnit.ml, 330),
        ContentInputUnit.ml,
      );
      expect(
        ContentInputUnit.paraMostrar(ContentUnit.ud, 18),
        ContentInputUnit.ud,
      );
      expect(ContentInputUnit.l.factor * 1.5, 1500);
    });

    test('precio por unidad en vez de por kg', () {
      const huevos = FoodPackage(
        alimentoId: 1,
        contenido: 12,
        unidad: ContentUnit.ud,
      );
      final r = _record(huevos, precio: 300);
      expect(r.precioPorKiloCent, isNull);
      expect(r.precioPorUnidadCent, 25);
      expect(r.precioReferencia, (cent: 25, unidad: 'ud.'));

      const brick = FoodPackage(alimentoId: 1, contenido: 1000);
      final leche = _record(
        brick,
        precio: 95,
        food: const Food(id: 2, nombre: 'Leche', unidad: FoodUnit.ml),
      );
      expect(leche.precioPorUnidadCent, isNull);
      expect(leche.precioReferencia, (cent: 95, unidad: 'L'));

      const paquete = FoodPackage(alimentoId: 1, contenido: 500);
      expect(_record(paquete, precio: 150).precioReferencia, (
        cent: 300,
        unidad: 'kg',
      ));
    });

    test('la sugerencia de envase ignora los que van en unidades', () {
      const huevos = FoodPackage(
        id: 1,
        alimentoId: 1,
        contenido: 12,
        unidad: ContentUnit.ud,
      );
      const bolsa = FoodPackage(id: 2, alimentoId: 1, contenido: 500);
      expect(suggestPackage(200, const [huevos]), isNull);
      expect(suggestPackage(200, const [huevos, bolsa])!.presentacion, bolsa);
    });
  });

  group('persistencia', () {
    test(
      'alta con presentación en unidades, ida y vuelta por el repertorio',
      () async {
        final db = memoryDb();
        addTearDown(db.close);
        final foods = FoodRepositoryImpl(db);
        final tx = DriftTransactionRunner(db);
        final id = await SaveFoodWithPackage(foods, tx)(
          const Food(nombre: 'Huevos camperos'),
          presentacion: const PackageDraft(
            descripcion: 'Cartón',
            contenido: 18,
            unidad: ContentUnit.ud,
          ),
        );
        final pkg = (await foods.getPackages(id)).single;
        expect(pkg.contenido, 18);
        expect(pkg.unidad, ContentUnit.ud);

        // g/ml no se guardan como unidad (se usa la del alimento).
        final id2 = await SaveFoodWithPackage(foods, tx)(
          const Food(nombre: 'Harina'),
          presentacion: const PackageDraft(
            descripcion: 'Paquete',
            contenido: 1000,
            unidad: ContentUnit.g,
          ),
        );
        expect((await foods.getPackages(id2)).single.unidad, isNull);

        final rep = await ExportRepertoire(foods, RecipeRepositoryImpl(db))();
        final json = RepertoireCodec.encode(rep);
        expect(json, contains('"unidad": "ud"'));
        final leido = RepertoireCodec.decode(json);
        final huevos = leido.alimentos.firstWhere(
          (a) => a.alimento.nombre == 'Huevos camperos',
        );
        expect(huevos.presentaciones.single.unidad, ContentUnit.ud);
        final harina = leido.alimentos.firstWhere(
          (a) => a.alimento.nombre == 'Harina',
        );
        expect(harina.presentaciones.single.unidad, isNull);

        // Importado en otra instalación conserva la unidad.
        final otra = memoryDb();
        addTearDown(otra.close);
        final otrosAlimentos = FoodRepositoryImpl(otra);
        await ImportRepertoire(
          otrosAlimentos,
          RecipeRepositoryImpl(otra),
          DriftTransactionRunner(otra),
        )(leido);
        final importado = (await otrosAlimentos.search(
          'huevos camperos',
        )).single;
        final p = (await otrosAlimentos.getPackages(importado.id!)).single;
        expect(p.unidad, ContentUnit.ud);
        expect(p.contenido, 18);
      },
    );
  });
}
