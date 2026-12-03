import 'dart:io';

import 'package:cal_counter/core/app_colors.dart';
import 'package:cal_counter/core/palettes.dart';
import 'package:cal_counter/core/styles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const contraste = AppColors.contraste;

void main() {
  group('paletas', () {
    test('hay al menos 4, con nombre y descripción únicos', () {
      expect(AppPalette.values.length, greaterThanOrEqualTo(4));
      final nombres = AppPalette.values.map((p) => p.nombre).toSet();
      expect(nombres.length, AppPalette.values.length);
      for (final p in AppPalette.values) {
        expect(p.descripcion.trim(), isNotEmpty, reason: p.name);
        expect(p.barraClara, hasLength(2), reason: p.name);
        expect(p.barraOscura, hasLength(2), reason: p.name);
      }
    });

    test('se guardan por nombre; uno desconocido da la de por defecto', () {
      for (final p in AppPalette.values) {
        expect(AppPalette.porNombre(p.name), p);
      }
      expect(AppPalette.porNombre(null), AppPalette.porDefecto);
      expect(AppPalette.porNombre('rosa_chicle'), AppPalette.porDefecto);
    });

    test('cada paleta tiene colores propios (barra y anillos)', () {
      final barras = AppPalette.values.map((p) => p.barraClara.first).toSet();
      expect(barras.length, AppPalette.values.length);
      final kcal = AppPalette.values.map((p) => p.anillosClaros.kcal).toSet();
      expect(kcal.length, AppPalette.values.length);
    });
  });

  for (final paleta in AppPalette.values) {
    for (final brillo in Brightness.values) {
      group('${paleta.nombre} (${brillo.name})', () {
        final tema = AppStyles.tema(paleta, brillo);
        final s = tema.colorScheme;
        final c = tema.extension<AppColors>()!;
        final tarjeta = tema.cardTheme.color!;

        test(
          'el tema tiene el brillo, la extensión y la barra de la paleta',
          () {
            expect(tema.brightness, brillo);
            expect(s.brightness, brillo);
            expect(c, AppColors.de(paleta, s));
            expect(
              tema.appBarTheme.backgroundColor,
              paleta.barra(brillo).first,
            );
            expect(tema.appBarTheme.foregroundColor, c.sobreBarra);
            expect(c.anilloKcal, paleta.anillos(brillo).kcal);
          },
        );

        test('texto e iconos de la barra legibles sobre todo el degradado', () {
          for (final fondo in [c.barraInicio, c.barraFin]) {
            expect(
              contraste(c.sobreBarra, fondo),
              greaterThanOrEqualTo(4.5),
              reason: '$fondo',
            );
          }
        });

        test('botones: texto legible sobre el primario y el flotante', () {
          expect(contraste(s.onPrimary, s.primary), greaterThanOrEqualTo(4.5));
          expect(
            contraste(s.onPrimaryContainer, s.primaryContainer),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            contraste(s.onTertiaryContainer, s.tertiaryContainer),
            greaterThanOrEqualTo(4.5),
          );
          expect(contraste(s.primary, s.surface), greaterThanOrEqualTo(3));
        });

        test('colores con significado legibles como texto', () {
          for (final (nombre, color) in [
            ('exito', c.exito),
            ('aviso', c.aviso),
            ('info', c.info),
            ('peligro', c.peligro),
            ('neutro', c.neutro),
            ('exceso', c.anilloExceso),
          ]) {
            expect(
              contraste(color, s.surface),
              greaterThanOrEqualTo(4.5),
              reason: nombre,
            );
            expect(
              contraste(color, tarjeta),
              greaterThanOrEqualTo(4.5),
              reason: '$nombre en tarjeta',
            );
            // Distintivos rellenos ("¡Puedes hacerla!", fondo de borrar).
            expect(
              contraste(AppColors.textoSobre(color), color),
              greaterThanOrEqualTo(4.5),
              reason: 'texto sobre $nombre',
            );
          }
        });

        test('anillos y estrella visibles sobre la tarjeta (≥ 3:1)', () {
          for (final color in [...paleta.anillos(brillo).todos, c.favorito]) {
            expect(
              contraste(color, tarjeta),
              greaterThanOrEqualTo(3),
              reason: '$color',
            );
          }
        });

        test('el exceso se distingue de los anillos de la paleta', () {
          for (final color in paleta.anillos(brillo).todos) {
            expect(color, isNot(c.anilloExceso));
          }
        });
      });
    }
  }

  group('AppColors', () {
    final claro = AppStyles.tema(AppPalette.oceano, Brightness.light);
    final oscuro = AppStyles.tema(AppPalette.oceano, Brightness.dark);
    final a = claro.extension<AppColors>()!;
    final b = oscuro.extension<AppColors>()!;

    test('lerp va de un tema a otro (animación al cambiar)', () {
      expect(a.lerp(b, 0), a);
      expect(a.lerp(b, 1), b);
      expect(a.lerp(null, 0.5), a);
    });

    test('copyWith cambia solo lo indicado', () {
      final c = a.copyWith(exito: const Color(0xFF000000));
      expect(c.exito, const Color(0xFF000000));
      expect(c.copyWith(exito: a.exito), a);
    });

    test('el tema se calcula una vez por paleta y brillo', () {
      expect(
        identical(
          AppStyles.tema(AppPalette.oceano, Brightness.light),
          AppStyles.tema(AppPalette.oceano, Brightness.light),
        ),
        isTrue,
      );
    });

    testWidgets('context.colores sin la extensión usa la paleta por defecto', (
      tester,
    ) async {
      late AppColors leidos;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              leidos = context.colores;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(leidos.anilloKcal, AppPalette.porDefecto.anillosClaros.kcal);
    });
  });

  test('las vistas no usan colores fijos (salen del tema y de la paleta)', () {
    // Solo el visor de la cámara va siempre en blanco sobre negro.
    const permitidos = {'barcode_scanner_view.dart'};
    final fijo = RegExp(r'\bColors\.(?!transparent\b)\w+|\bColor\(0x');
    final infractores = <String>[];
    for (final f in Directory('lib/presentation').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      if (permitidos.contains(f.uri.pathSegments.last)) continue;
      final lineas = f.readAsLinesSync();
      for (var i = 0; i < lineas.length; i++) {
        final l = lineas[i].trimLeft();
        if (l.startsWith('//')) continue;
        if (fijo.hasMatch(l)) infractores.add('${f.path}:${i + 1}: $l');
      }
    }
    expect(infractores, isEmpty, reason: infractores.join('\n'));
  });
}
