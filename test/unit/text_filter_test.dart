import 'package:cal_counter/domain/services/text_filter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TextFilter', () {
    test('sin consulta no filtra', () {
      expect(TextFilter('').vacio, isTrue);
      expect(TextFilter('   ').coincide('Leche'), isTrue);
    });

    test('sin tildes ni mayúsculas, dentro de las palabras', () {
      final f = TextFilter('platano');
      expect(f.coincide('Plátano macho, crudo'), isTrue);
      expect(f.coincide('Cambur, crudo'), isFalse);
      expect(TextFilter('MOLIDA').coincide('Carne molida de res'), isTrue);
      expect(TextFilter('kohl').coincide('Weißkohl, roh'), isTrue);
    });

    test('ß y ss son lo mismo', () {
      expect(TextFilter('weiß').coincide('Weisskohl'), isTrue);
      expect(TextFilter('weiss').coincide('Weißkohl'), isTrue);
    });

    test('todas las palabras, en cualquier orden', () {
      const nombre = 'Leche semidesnatada · Hacendado';
      expect(TextFilter('leche hacendado').coincide(nombre), isTrue);
      expect(TextFilter('hacendado leche').coincide(nombre), isTrue);
      expect(TextFilter('leche entera').coincide(nombre), isFalse);
    });

    test('dentroDesde: las palabras cortas, solo al principio', () {
      final corta = TextFilter('sal', dentroDesde: 4);
      expect(corta.buscaDentro, isFalse);
      expect(corta.coincide('Sal fina'), isTrue);
      expect(corta.coincide('Pimienta y sal'), isTrue);
      expect(corta.coincide('Physalis'), isFalse);
      final larga = TextFilter('kohl', dentroDesde: 4);
      expect(larga.buscaDentro, isTrue);
      expect(larga.coincide('Weißkohl'), isTrue);
      // Mezcladas: cada palabra con su regla.
      final mixta = TextFilter('res hack', dentroDesde: 4);
      expect(mixta.coincide('Carne molida de res / Rinderhackfleisch'), isTrue);
      expect(mixta.coincide('Fresas / Rinderhackfleisch'), isFalse);
    });

    test('plural y sinónimos regionales', () {
      expect(TextFilter('tomates').coincide('Tomate triturado'), isTrue);
      expect(TextFilter('papas').coincide('Patata nueva'), isTrue);
      expect(TextFilter('banana').coincide('Plátano de Canarias'), isTrue);
    });
  });
}
