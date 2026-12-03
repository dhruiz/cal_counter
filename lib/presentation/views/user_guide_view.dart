import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../core/styles.dart';
import '../widgets/app_bar_gradient.dart';
import 'user_guide_content.dart';

/// Ajustes → Guía de uso: todas las funciones de cada pantalla, con un
/// índice al principio. Tocar un apartado del índice desplaza la vista hasta
/// su título; el botón ↑ vuelve al índice.
///
/// Todo se construye de una vez (`SingleChildScrollView`, no `ListView`): así
/// cada título tiene su contexto y `Scrollable.ensureVisible` puede llegar a
/// él aunque esté lejos.
class UserGuideView extends StatefulWidget {
  final List<GuideSection> secciones;

  const UserGuideView({super.key, this.secciones = guiaDeUso});

  static Future<void> open(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const UserGuideView()),
  );

  @override
  State<UserGuideView> createState() => _UserGuideViewState();
}

class _UserGuideViewState extends State<UserGuideView> {
  final _scroll = ScrollController();
  final _indice = GlobalKey();
  final Map<String, GlobalKey> _claves = {};
  bool _verVolver = false;

  GlobalKey _clave(String id) => _claves.putIfAbsent(id, GlobalKey.new);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_alDesplazar);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _alDesplazar() {
    final ver = _scroll.offset > 400;
    if (ver != _verVolver) setState(() => _verVolver = ver);
  }

  /// Lleva el título de [clave] arriba del todo.
  void _ir(GlobalKey clave) {
    final ctx = clave.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secciones = widget.secciones;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Guía de uso'),
        flexibleSpace: const AppBarGradient(),
      ),
      floatingActionButton: _verVolver
          ? FloatingActionButton.small(
              heroTag: 'guia_indice',
              tooltip: 'Volver al índice',
              onPressed: () => _ir(_indice),
              child: const Icon(Icons.arrow_upward),
            )
          : null,
      body: SingleChildScrollView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Todo lo que puedes hacer en cada pantalla. Toca un apartado '
              'del índice para ir a él.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 12),
            _Indice(
              key: _indice,
              secciones: secciones,
              onSeccion: (s) => _ir(_clave('s_${s.id}')),
              onTema: (t) => _ir(_clave('t_${t.id}')),
            ),
            for (var i = 0; i < secciones.length; i++) ...[
              _TituloSeccion(
                key: _clave('s_${secciones[i].id}'),
                numero: '${i + 1}',
                seccion: secciones[i],
              ),
              if (secciones[i].intro != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text.rich(
                    TextSpan(children: conIconos(secciones[i].intro!)),
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
              for (var j = 0; j < secciones[i].temas.length; j++)
                _Tema(
                  key: _clave('t_${secciones[i].temas[j].id}'),
                  numero: '${i + 1}.${j + 1}',
                  tema: secciones[i].temas[j],
                ),
            ],
            Padding(
              padding: const EdgeInsets.only(top: 32),
              child: Text(
                'Fin de la guía',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelLarge,
              ),
            ),
            // Una pantalla de espacio al final para que también los últimos
            // apartados puedan subir hasta arriba al tocarlos en el índice.
            SizedBox(height: MediaQuery.sizeOf(context).height),
          ],
        ),
      ),
    );
  }
}

/// Símbolos del texto de la guía que se dibujan con el icono que tiene la
/// app (la fuente Roboto no los incluye y, según el móvil, saldrían como un
/// cuadrado o como un emoji).
const Map<String, IconData> iconosDeLaGuia = {
  '⋮': Icons.more_vert,
  '⚙': Icons.settings,
  '↑': Icons.arrow_upward,
  '→': Icons.arrow_forward,
  '⚠': Icons.warning_amber_rounded,
  '✕': Icons.close,
};

final RegExp _simbolos = RegExp('[${iconosDeLaGuia.keys.join()}]');

/// [texto] con sus símbolos (⋮, ⚙, ↑...) cambiados por iconos en línea.
List<InlineSpan> conIconos(String texto) {
  final spans = <InlineSpan>[];
  var desde = 0;
  for (final m in _simbolos.allMatches(texto)) {
    if (m.start > desde) {
      spans.add(TextSpan(text: texto.substring(desde, m.start)));
    }
    spans.add(
      WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Icon(iconosDeLaGuia[m[0]!], size: 18),
      ),
    );
    desde = m.end;
  }
  if (desde < texto.length) spans.add(TextSpan(text: texto.substring(desde)));
  return spans;
}

class _Indice extends StatelessWidget {
  final List<GuideSection> secciones;
  final ValueChanged<GuideSection> onSeccion;
  final ValueChanged<GuideTopic> onTema;

  const _Indice({
    super.key,
    required this.secciones,
    required this.onSeccion,
    required this.onTema,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enlace = theme.colorScheme.primary;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Índice',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            for (var i = 0; i < secciones.length; i++) ...[
              InkWell(
                key: ValueKey('indice_${secciones[i].id}'),
                onTap: () => onSeccion(secciones[i]),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Icon(secciones[i].icono, size: 20, color: enlace),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${i + 1}. ${secciones[i].titulo}',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: enlace,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              for (var j = 0; j < secciones[i].temas.length; j++)
                InkWell(
                  key: ValueKey('indice_${secciones[i].temas[j].id}'),
                  onTap: () => onTema(secciones[i].temas[j]),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(28, 6, 0, 6),
                    child: Text(
                      '${i + 1}.${j + 1}  ${secciones[i].temas[j].titulo}',
                      style: theme.textTheme.bodyLarge?.copyWith(color: enlace),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TituloSeccion extends StatelessWidget {
  final String numero;
  final GuideSection seccion;

  const _TituloSeccion({
    super.key,
    required this.numero,
    required this.seccion,
  });

  @override
  Widget build(BuildContext context) {
    final colores = context.colores;
    return Container(
      margin: const EdgeInsets.only(top: 24),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        gradient: colores.degradadoBarra,
        borderRadius: BorderRadius.circular(AppStyles.borderRadius),
      ),
      child: Row(
        children: [
          Icon(seccion.icono, color: colores.sobreBarra),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '$numero. ${seccion.titulo}',
              key: ValueKey('titulo_${seccion.id}'),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: colores.sobreBarra,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tema extends StatelessWidget {
  final String numero;
  final GuideTopic tema;

  const _Tema({super.key, required this.numero, required this.tema});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '$numero  ${tema.titulo}',
            key: ValueKey('titulo_${tema.id}'),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            ),
          ),
          if (tema.intro != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text.rich(
                TextSpan(children: conIconos(tema.intro!)),
                style: theme.textTheme.bodyMedium,
              ),
            ),
          for (final p in tema.puntos)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('•  '),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            children: conIconos(p.accion),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const TextSpan(text: ': '),
                          ...conIconos(p.detalle),
                        ],
                      ),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
