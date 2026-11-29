import 'package:flutter/material.dart';

import '../../core/utils.dart';
import '../../domain/entities/food.dart';
import '../../domain/services/package_content.dart';

/// Contenido de una presentación tal como lo escribe el usuario: número y
/// unidad (g, kg, ml, L o uds.). [contenido] y [unidadBase] dan lo que se
/// guarda (kg y L pasan a g y ml).
class ContentInput {
  final TextEditingController text;
  ContentInputUnit unidad;

  ContentInput({double? contenido, ContentUnit base = ContentUnit.g})
    : unidad = ContentInputUnit.paraMostrar(base, contenido),
      text = TextEditingController() {
    if (contenido != null && contenido > 0) {
      text.text = AppUtils.formatDecimalEditable(contenido / unidad.factor);
    }
  }

  /// Contenido en la unidad base (g, ml o unidades), o null si no es válido.
  double? get contenido {
    final v = AppUtils.parseDecimal(text.text);
    if (v == null || v <= 0) return null;
    return v * unidad.factor;
  }

  ContentUnit get unidadBase => unidad.base;

  /// Precarga un valor (p. ej. leído de la etiqueta) en g o ml.
  void set(double contenido, ContentUnit base) {
    unidad = ContentInputUnit.paraMostrar(base, contenido);
    text.text = AppUtils.formatDecimalEditable(contenido / unidad.factor);
  }

  void dispose() => text.dispose();
}

/// Campo «Contenido» con el desplegable de la unidad. Las opciones dependen
/// de cómo se mide el alimento ([unidadAlimento]: g → g/kg/uds., ml →
/// ml/L/uds.; null → todas).
class ContentField extends StatefulWidget {
  final ContentInput input;
  final FoodUnit? unidadAlimento;
  final String label;
  final String? helperText;
  final ValueChanged<ContentInputUnit>? onUnitChanged;

  const ContentField({
    super.key,
    required this.input,
    this.unidadAlimento,
    this.label = 'Contenido',
    this.helperText,
    this.onUnitChanged,
  });

  @override
  State<ContentField> createState() => _ContentFieldState();
}

class _ContentFieldState extends State<ContentField> {
  List<ContentInputUnit> get _opciones =>
      ContentInputUnit.opcionesPara(widget.unidadAlimento);

  @override
  void initState() {
    super.initState();
    _ajustar();
  }

  @override
  void didUpdateWidget(ContentField old) {
    super.didUpdateWidget(old);
    if (old.unidadAlimento != widget.unidadAlimento) _ajustar();
  }

  /// Si la unidad elegida ya no vale (el alimento pasó de g a ml), se cambia
  /// por la equivalente: g ↔ ml y kg ↔ L.
  void _ajustar() {
    final u = widget.input.unidad;
    if (_opciones.contains(u)) return;
    widget.input.unidad = switch (u) {
      ContentInputUnit.g => ContentInputUnit.ml,
      ContentInputUnit.ml => ContentInputUnit.g,
      ContentInputUnit.kg => ContentInputUnit.l,
      ContentInputUnit.l => ContentInputUnit.kg,
      ContentInputUnit.ud => ContentInputUnit.ud,
    };
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.input.text,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [AppUtils.decimalInputFormatter],
      decoration: InputDecoration(
        labelText: widget.label,
        helperText: widget.helperText,
        helperMaxLines: 2,
        suffixIcon: Padding(
          padding: const EdgeInsets.only(right: 4),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<ContentInputUnit>(
              key: const Key('contenido_unidad'),
              value: widget.input.unidad,
              isDense: true,
              borderRadius: BorderRadius.circular(8),
              items: [
                for (final u in _opciones)
                  DropdownMenuItem(value: u, child: Text(u.etiqueta)),
              ],
              onChanged: (u) {
                if (u == null) return;
                setState(() => widget.input.unidad = u);
                widget.onUnitChanged?.call(u);
              },
            ),
          ),
        ),
      ),
    );
  }
}
