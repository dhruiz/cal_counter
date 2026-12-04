import 'package:cal_counter/domain/entities/category.dart';
import 'package:cal_counter/domain/entities/food.dart';
import 'package:cal_counter/domain/entities/inventory.dart';
import 'package:cal_counter/domain/entities/nutrition_facts.dart';
import 'package:cal_counter/domain/entities/recipe.dart';
import 'package:cal_counter/domain/services/cooking_stock.dart';
import 'package:cal_counter/domain/services/home_stock.dart';
import 'package:cal_counter/domain/services/nutrition_calculator.dart';
import 'package:cal_counter/domain/services/stock_estimate.dart';
import 'package:cal_counter/domain/services/stock_text.dart';
import 'package:flutter_test/flutter_test.dart';

/// Inventario de casa: lo que se estima que queda (último recuento + compras
/// − lo gastado), su fiabilidad, el ritmo de compra y cómo se muestra.

final hoy = DateTime(2026, 12, 4);
DateTime dia(int n) => hoy.subtract(Duration(days: n));

const frijoles = Food(id: 1, nombre: 'Frijoles negros');
const bote = FoodPackage(
  id: 10,
  alimentoId: 1,
  descripcion: 'Bote',
  contenido: 400,
);

StockPurchase compra(int hace, {int unidades = 1, int pres = 10}) =>
    StockPurchase(fecha: dia(hace), presentacionId: pres, unidades: unidades);

InventoryMovement mov(
  InventoryMovementType tipo,
  double cantidad, {
  int hace = 0,
  ContentUnit unidad = ContentUnit.g,
  double previoDia = 0,
  int alimentoId = 1,
  int? id,
}) => InventoryMovement(
  id: id,
  alimentoId: alimentoId,
  fecha: dia(hace),
  creado: dia(hace).add(const Duration(hours: 12)),
  tipo: tipo,
  cantidad: cantidad,
  unidad: unidad,
  previoDia: previoDia,
);

FoodStockData datos({
  Food alimento = frijoles,
  List<FoodPackage> presentaciones = const [bote],
  List<FoodPortion> porciones = const [],
  List<StockPurchase> compras = const [],
  List<StockIntake> comido = const [],
  List<InventoryMovement> movimientos = const [],
  InventorySettings? ajustes,
  bool esPlato = false,
}) => FoodStockData(
  alimento: alimento,
  presentaciones: presentaciones,
  porciones: porciones,
  compras: compras,
  comido: comido,
  movimientos: movimientos,
  ajustes: ajustes,
  esPlato: esPlato,
);

StockEstimate est(FoodStockData d) => estimateStock(d, hoy: hoy);

void main() {
  group('estimación', () {
    test('sin nada: no se sigue', () {
      final e = est(datos());
      expect(e.seguido, isFalse);
      expect(e.cantidad, 0);
    });

    test('las compras suman su contenido × unidades', () {
      final e = est(datos(compras: [compra(5, unidades: 2), compra(1)]));
      expect(e.seguido, isTrue);
      expect(e.cantidad, 1200);
      expect(e.unidad, ContentUnit.g);
      expect(e.referencia, 400);
      expect(e.presentacionReferencia, bote);
      expect(stockQuantityText(e), '≈ 1,2 kg (3 paquetes)');
    });

    test('lo apuntado en el contador resta', () {
      final e = est(
        datos(
          compras: [compra(5)],
          comido: [StockIntake(fecha: dia(2), cantidad: 200)],
        ),
      );
      expect(e.cantidad, 200);
      expect(stockQuantityText(e), '≈ 200 g (½ paquete)');
    });

    test('el recuento es el ancla: lo anterior deja de contar', () {
      final e = est(
        datos(
          compras: [compra(20), compra(10), compra(2)],
          comido: [
            StockIntake(fecha: dia(15), cantidad: 300),
            StockIntake(fecha: dia(1), cantidad: 100),
          ],
          movimientos: [mov(InventoryMovementType.recuento, 200, hace: 5)],
        ),
      );
      // 200 contados + 400 comprados después − 100 comidos después.
      expect(e.cantidad, 500);
      expect(e.ultimoRecuento, dia(5));
      expect(e.fiabilidad, StockReliability.alta);
    });

    test('un recuento el mismo día no cuenta dos veces lo ya registrado', () {
      // Hoy se compró un bote, se comieron 100 g y después se contaron
      // 350 g. Luego se comen 50 g más.
      final e = est(
        datos(
          compras: [compra(0)],
          comido: [
            StockIntake(fecha: hoy, cantidad: 100),
            StockIntake(fecha: hoy, cantidad: 50),
          ],
          movimientos: [
            // Al contar ya había +400 −100 de hoy.
            mov(InventoryMovementType.recuento, 350, previoDia: 300),
          ],
        ),
      );
      expect(e.cantidad, 300);
      expect(e.netoHoy, 250);
    });

    test('nunca baja de 0 y avisa de que falta alguna compra', () {
      final e = est(
        datos(
          compras: [compra(10)],
          comido: [StockIntake(fecha: dia(3), cantidad: 600)],
        ),
      );
      expect(e.cantidad, 0);
      expect(e.agotado, isTrue);
      expect(e.faltanCompras, isTrue);
      expect(stockQuantityText(e), 'Se acabó');

      // Comprar después lo arregla: parte de 0, no de −200.
      final despues = est(
        datos(
          compras: [compra(10), compra(1)],
          comido: [StockIntake(fecha: dia(3), cantidad: 600)],
        ),
      );
      expect(despues.cantidad, 400);
      expect(despues.faltanCompras, isFalse);
    });

    test('movimientos: recetas y gastos restan, el plato cocinado suma', () {
      final e = est(
        datos(
          compras: [compra(6, unidades: 3)],
          movimientos: [
            mov(InventoryMovementType.receta, -500, hace: 4),
            mov(InventoryMovementType.gasto, -400, hace: 2),
            mov(InventoryMovementType.comida, -100, hace: 1),
          ],
        ),
      );
      expect(e.cantidad, 200);
    });

    test('un plato: + lo cocinado, − lo comido; se cuenta en partes', () {
      const lentejas = Food(
        id: 2,
        nombre: 'Lentejas',
        marca: 'Receta',
        tipo: FoodType.preparado,
      );
      final e = est(
        datos(
          alimento: lentejas,
          presentaciones: const [],
          esPlato: true,
          movimientos: [
            mov(InventoryMovementType.cocinado, 1200, hace: 1, alimentoId: 2),
          ],
          comido: [StockIntake(fecha: hoy, cantidad: 300)],
        ),
      );
      expect(e.seguido, isTrue);
      expect(e.cantidad, 900);
      expect(e.referencia, 1200);
      expect(stockQuantityText(e), '≈ 900 g');
      expect(stockCountQuestion(e), contains('lo que se cocinó (1,2 kg)'));
      expect(stockCountOptions(e).map((o) => o.etiqueta), [
        'Se acabó',
        '¼',
        '½',
        '¾',
        'Todo',
      ]);
    });

    test('por unidades: huevos con su porción para pasar de gramos', () {
      const huevos = Food(id: 3, nombre: 'Huevos camperos');
      const carton = FoodPackage(
        id: 30,
        alimentoId: 3,
        descripcion: 'Cartón',
        contenido: 12,
        unidad: ContentUnit.ud,
      );
      final e = est(
        datos(
          alimento: huevos,
          presentaciones: const [carton],
          porciones: const [FoodPortion(nombre: 'huevo', gramos: 60)],
          compras: [compra(3, pres: 30)],
          comido: [StockIntake(fecha: dia(1), cantidad: 120)],
          movimientos: [
            mov(InventoryMovementType.receta, -180, hace: 1, alimentoId: 3),
          ],
        ),
      );
      expect(e.unidad, ContentUnit.ud);
      expect(e.pesoUnidad, 60);
      expect(e.cantidad, 7);
      expect(stockQuantityText(e), '≈ 7 uds.');
      expect(e.avisos, isEmpty);
      final opciones = stockCountOptions(e);
      expect(opciones.first.etiqueta, 'Se acabó');
      expect(opciones.map((o) => o.cantidad), contains(12));
    });

    test('sin el peso de una unidad, lo que va en gramos no se cuenta', () {
      const huevos = Food(id: 3, nombre: 'Huevos');
      const carton = FoodPackage(
        id: 30,
        alimentoId: 3,
        contenido: 6,
        unidad: ContentUnit.ud,
      );
      final e = est(
        datos(
          alimento: huevos,
          presentaciones: const [carton],
          compras: [compra(3, pres: 30)],
          comido: [StockIntake(fecha: dia(1), cantidad: 120)],
        ),
      );
      expect(e.cantidad, 6);
      expect(
        e.avisos.map((a) => a.tipo),
        contains(StockIssueKind.pesoUnidadDesconocido),
      );
    });

    test('una presentación sin contenido avisa y no suma', () {
      const bolsa = FoodPackage(id: 11, alimentoId: 1, descripcion: 'Bolsa');
      final e = est(
        datos(
          presentaciones: const [bote, bolsa],
          compras: [compra(4), compra(2, pres: 11)],
        ),
      );
      expect(e.cantidad, 400);
      expect(e.avisos.single.tipo, StockIssueKind.contenidoDesconocido);
      expect(e.avisos.single.presentacion, bolsa);
    });

    test('al peso: cuenta el peso real de la compra', () {
      const alPeso = FoodPackage(id: 12, alimentoId: 1, descripcion: 'Al peso');
      final e = est(
        datos(
          presentaciones: const [alPeso],
          compras: [
            StockPurchase(fecha: dia(1), presentacionId: 12, pesoG: 735),
          ],
        ),
      );
      expect(e.cantidad, 735);
      expect(e.referencia, isNull);
      expect(stockQuantityText(e), '≈ 740 g');
    });

    test('fiabilidad: contado ≤ 7 días, ≤ 30 días o comprado hace poco', () {
      StockReliability f(List<InventoryMovement> m, List<StockPurchase> c) =>
          est(datos(compras: c, movimientos: m)).fiabilidad;
      expect(
        f([mov(InventoryMovementType.recuento, 400, hace: 7)], []),
        StockReliability.alta,
      );
      expect(
        f([mov(InventoryMovementType.recuento, 400, hace: 20)], []),
        StockReliability.media,
      );
      expect(f([], [compra(3)]), StockReliability.media);
      expect(f([], [compra(40)]), StockReliability.baja);
      // El saldo de una consolidación no es un recuento.
      expect(
        f([mov(InventoryMovementType.saldo, 400, hace: 1)], []),
        StockReliability.baja,
      );
    });

    test('ritmo de compra: con 3 compras se sabe cada cuánto se compra', () {
      // Cada 10 días; la última hace 12: ya tocaría comprar.
      final e = est(datos(compras: [compra(32), compra(22), compra(12)]));
      expect(e.ritmo, isNotNull);
      expect(e.ritmo!.intervaloDias, 10);
      expect(e.ritmo!.diasDesdeUltima, 12);
      expect(e.ritmo!.toca, isTrue);
      expect(rhythmText(e.ritmo!, hoy), contains('cada ~10 días'));
      // La cuenta dice 1,2 kg (nada se apuntó), pero el ritmo hace dudar.
      expect(e.cantidad, 1200);
      expect(e.quedaPoco, isFalse);
      expect(e.quizaPoco, isTrue);
      expect(e.seAcaba, isTrue);

      // Contado hace poco: el recuento manda sobre el ritmo.
      final contado = est(
        datos(
          compras: [compra(32), compra(22), compra(12)],
          movimientos: [mov(InventoryMovementType.recuento, 800, hace: 1)],
        ),
      );
      expect(contado.quizaPoco, isFalse);
      expect(contado.seAcaba, isFalse);
    });

    test('queda poco: menos de ¼ de lo que se suele comprar o el mínimo', () {
      final poco = est(
        datos(
          compras: [compra(5, unidades: 2)],
          comido: [StockIntake(fecha: dia(1), cantidad: 650)],
        ),
      );
      expect(poco.cantidad, 150);
      expect(poco.habitual, 800);
      expect(poco.quedaPoco, isTrue);
      expect(lowStockReason(poco), 'Queda poco');

      final conMinimo = est(
        datos(
          compras: [compra(5)],
          comido: [StockIntake(fecha: dia(1), cantidad: 100)],
          ajustes: const InventorySettings(
            alimentoId: 1,
            minimo: 400,
            unidadMinimo: ContentUnit.g,
          ),
        ),
      );
      expect(conMinimo.cantidad, 300);
      expect(conMinimo.quedaPoco, isTrue);
    });

    test('dejar de seguirlo', () {
      final e = est(
        datos(
          compras: [compra(1)],
          ajustes: const InventorySettings(alimentoId: 1, seguir: false),
        ),
      );
      expect(e.seguido, isFalse);
      expect(e.oculto, isTrue);
    });

    test('con «hasta» solo cuenta lo anterior (para consolidar)', () {
      final e = estimateStock(
        datos(
          compras: [compra(20), compra(2)],
          comido: [StockIntake(fecha: dia(10), cantidad: 100)],
        ),
        hoy: dia(5),
        hasta: dia(5),
      );
      expect(e.cantidad, 300);
    });

    test('peso de una unidad: «unidad», el nombre del alimento o la única', () {
      const huevo = Food(nombre: 'Huevos camperos');
      expect(
        unitWeight(huevo, const [
          FoodPortion(nombre: 'cucharada', gramos: 15),
          FoodPortion(nombre: 'ud', gramos: 55),
        ]),
        55,
      );
      expect(
        unitWeight(huevo, const [
          FoodPortion(nombre: 'cucharada', gramos: 15),
          FoodPortion(nombre: 'huevo', gramos: 60),
        ]),
        60,
      );
      expect(
        unitWeight(huevo, const [FoodPortion(nombre: 'yema', gramos: 18)]),
        18,
      );
      expect(
        unitWeight(huevo, const [
          FoodPortion(nombre: 'yema', gramos: 18),
          FoodPortion(nombre: 'clara', gramos: 30),
        ]),
        isNull,
      );
    });
  });

  group('texto', () {
    test('redondeo y fracciones', () {
      expect(roundStock(537), 540);
      expect(roundStock(1234), 1250);
      expect(roundStock(43), 45);
      expect(stockFraction(1.5), '1½');
      expect(stockFraction(0.74), '¾');
      expect(stockFraction(0.1), isNull);
      expect(stockFraction(4.3), '4½');
      expect(stockFraction(12.4), '12');
      expect(packagesText(0.5), '½ paquete');
      expect(packagesText(0.25), '¼ de paquete');
      expect(packagesText(1), '1 paquete');
      expect(packagesText(2.5), '2½ paquetes');
    });

    test('hace cuánto y fiabilidad', () {
      expect(agoText(hoy, hoy), 'hoy');
      expect(agoText(dia(1), hoy), 'ayer');
      expect(agoText(dia(5), hoy), 'hace 5 días');
      expect(agoText(dia(21), hoy), 'hace 3 semanas');
      expect(agoText(dia(90), hoy), 'hace 3 meses');
      final contado = est(
        datos(movimientos: [mov(InventoryMovementType.recuento, 400, hace: 2)]),
      );
      expect(reliabilityText(contado, hoy), 'Contado hace 2 días');
      final viejo = est(
        datos(
          movimientos: [mov(InventoryMovementType.recuento, 400, hace: 35)],
        ),
      );
      expect(reliabilityText(viejo, hoy), 'Estimado · contado hace 5 semanas');
      expect(
        reliabilityText(est(datos(compras: [compra(1)])), hoy),
        'Estimado · sin recuento',
      );
    });

    test('recuento rápido en paquetes', () {
      final e = est(datos(compras: [compra(1)]));
      expect(stockCountQuestion(e), '¿Cuántos paquetes de 400 g quedan?');
      final o = stockCountOptions(e);
      expect(o.map((x) => x.etiqueta), [
        'Se acabó',
        '¼',
        '½',
        '¾',
        '1',
        '1½',
        '2',
        '3',
      ]);
      expect(o[2].cantidad, 200);
      expect(o[2].detalle, '200 g');
      // Sin referencia: solo «Se acabó» (lo demás se escribe).
      final sinRef = est(datos(presentaciones: const [], compras: const []));
      expect(stockCountOptions(sinRef).map((x) => x.etiqueta), ['Se acabó']);
      expect(stockCountQuestion(sinRef), '¿Cuánto queda?');
    });

    test('historial: compras, lo comido por día y movimientos', () {
      final d = datos(
        compras: [compra(5, unidades: 2)],
        comido: [
          StockIntake(fecha: dia(1), cantidad: 100),
          StockIntake(fecha: dia(1), cantidad: 50),
        ],
        movimientos: [
          mov(InventoryMovementType.recuento, 600, hace: 3, id: 7),
          mov(InventoryMovementType.saldo, 300, hace: 20, id: 8),
        ],
      );
      final h = stockHistory(d);
      expect(h.map((e) => e.concepto), [
        'Apuntado en el contador',
        'Recuento',
        'Compra (2 uds.) · Bote',
        'Saldo del historial antiguo',
      ]);
      expect(h.map((e) => e.cantidadTexto), [
        '−150 g',
        '= 600 g',
        '+800 g',
        '= 300 g',
      ]);
      // Las compras y lo comido se borran donde se registraron; el saldo,
      // nunca.
      expect(h.map((e) => e.movimiento?.id), [null, 7, null, null]);
    });
  });

  group('En casa', () {
    const fruta = Category(id: 1, nombre: 'Fruta', orden: 0);
    const despensa = Category(id: 2, nombre: 'Despensa', orden: 1);

    HomeStockItem item(
      String nombre,
      int id, {
      int? categoria,
      List<StockPurchase> compras = const [],
      List<StockIntake> comido = const [],
      bool archivado = false,
    }) {
      final f = Food(
        id: id,
        nombre: nombre,
        categoriaId: categoria,
        archivado: archivado,
      );
      return HomeStockItem(
        f,
        est(
          datos(
            alimento: f,
            presentaciones: [
              FoodPackage(id: 10, alimentoId: id, contenido: 400),
            ],
            compras: compras,
            comido: comido,
          ),
        ),
      );
    }

    test('lo que se acaba arriba, lo demás por pasillos', () {
      final casa = buildHomeStock(
        [
          item('Arroz', 1, categoria: 2, compras: [compra(2)]),
          item(
            'Frijoles',
            2,
            categoria: 2,
            compras: [compra(2)],
            comido: [StockIntake(fecha: dia(1), cantidad: 400)],
          ),
          item(
            'Garbanzos',
            3,
            categoria: 2,
            compras: [compra(2)],
            comido: [StockIntake(fecha: dia(1), cantidad: 350)],
          ),
          item('Plátano', 4, categoria: 1, compras: [compra(1)]),
          item('Kiwi', 5, compras: [compra(1)]),
          item(
            'Mango',
            6,
            categoria: 1,
            compras: [compra(90)],
            comido: [StockIntake(fecha: dia(80), cantidad: 400)],
          ),
          item('Archivado', 7, compras: [compra(1)], archivado: true),
          item('Sin datos', 8),
        ],
        const [fruta, despensa],
        hoy: hoy,
      );
      expect(casa.seAcaba.map((i) => i.alimento.nombre), [
        'Frijoles',
        'Garbanzos',
      ]);
      expect(casa.hay.map((g) => g.titulo), ['Fruta', 'Despensa', 'Otros']);
      expect(casa.hay.first.items.single.alimento.nombre, 'Plátano');
      expect(casa.agotadoHaceTiempo.single.alimento.nombre, 'Mango');
      expect(casa.total, 6);
    });

    test('se filtra por nombre sin tildes', () {
      final casa = buildHomeStock(
        [
          item('Plátano', 1, compras: [compra(1)]),
          item('Arroz', 2, compras: [compra(1)]),
        ],
        const [],
        hoy: hoy,
        filtro: 'platano',
      );
      expect(casa.hay.single.items.single.alimento.nombre, 'Plátano');
    });
  });

  group('cocinar', () {
    test('lo que se gasta de cada ingrediente y lo que sale', () {
      const arroz = Food(id: 1, nombre: 'Arroz');
      const huevo = Food(id: 2, nombre: 'Huevo');
      const sal = Food(id: 3, nombre: 'Sal');
      const receta = Recipe(
        id: 9,
        nombre: 'Arroz con huevo',
        alimentoId: 99,
        ingredientes: [
          RecipeIngredient(
            texto: '200 g de arroz',
            alimentoId: 1,
            cantidad: 200,
            unidad: 'g',
          ),
          RecipeIngredient(
            texto: '2 huevos',
            alimentoId: 2,
            cantidad: 2,
            unidad: 'huevo',
          ),
          RecipeIngredient(texto: 'Sal', alimentoId: 3, ignorado: true),
          RecipeIngredient(
            texto: 'Perejil (opcional)',
            alimentoId: 1,
            cantidad: 5,
            unidad: 'g',
            opcional: true,
          ),
          RecipeIngredient(texto: 'Agua'),
        ],
      );
      final lineas = cookingLines(
        receta,
        alimentos: {1: arroz, 2: huevo, 3: sal},
        porciones: {
          2: const [FoodPortion(nombre: 'huevo', gramos: 60)],
        },
        factor: 2,
        excluidos: {99},
      );
      expect(lineas.map((l) => l.alimento.nombre), [
        'Arroz',
        'Huevo',
        'Sal',
        'Arroz',
      ]);
      expect(lineas.map((l) => l.cantidad), [400, 240, null, 10]);
      expect(lineas.map((l) => l.marcadoPorDefecto), [
        true,
        true,
        false,
        false,
      ]);

      const nutricion = RecipeNutrition(
        total: NutritionFacts.vacia,
        pesoIngredientes: 320,
        peso: 320,
        porciones: null,
        issues: [],
      );
      expect(cookedDishAmount(receta, nutricion, factor: 2), 640);
      expect(
        cookedDishAmount(
          receta.copyWith(pesoFinalG: 500),
          nutricion,
          factor: 2,
        ),
        1000,
      );
    });
  });
}
