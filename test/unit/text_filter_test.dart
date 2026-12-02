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

    test('plural y sinónimos regionales', () {
      expect(TextFilter('tomates').coincide('Tomate triturado'), isTrue);
      expect(TextFilter('papas').coincide('Patata nueva'), isTrue);
      expect(TextFilter('banana').coincide('Plátano de Canarias'), isTrue);
    });
  });
}
