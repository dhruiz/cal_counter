import 'package:flutter/material.dart';

/// Tras un `validate()` fallido, desplaza la pantalla hasta el primer campo
/// con error del formulario (de arriba abajo) y le da el foco si es de texto.
///
/// Los campos tienen que estar montados: en un `ListView` los que quedan
/// fuera de la pantalla se desmontan y ni se validan, así que los
/// formularios que lo usan van en un `SingleChildScrollView`.
Future<void> revealFirstFormError(GlobalKey<FormState> formKey) async {
  final formContext = formKey.currentContext;
  if (formContext == null) return;
  Element? campo;
  void visitar(Element e) {
    if (campo != null) return;
    if (e is StatefulElement &&
        e.state is FormFieldState &&
        (e.state as FormFieldState).hasError) {
      campo = e;
      return;
    }
    e.visitChildElements(visitar);
  }

  formContext.visitChildElements(visitar);
  final encontrado = campo;
  if (encontrado == null) return;
  await Scrollable.ensureVisible(
    encontrado,
    alignment: 0.1,
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeOut,
  );
  if (!encontrado.mounted) return;
  // Foco en el campo de texto, si lo es (abre el teclado para corregirlo).
  FocusNode? foco;
  void buscarTexto(Element e) {
    if (foco != null) return;
    final w = e.widget;
    if (w is EditableText) {
      foco = w.focusNode;
      return;
    }
    e.visitChildElements(buscarTexto);
  }

  encontrado.visitChildElements(buscarTexto);
  foco?.requestFocus();
}
