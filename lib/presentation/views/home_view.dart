import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/app_colors.dart';
import '../../domain/entities/meal_item.dart';
import '../providers/home_provider.dart';
import '../providers/settings_provider.dart';
import '../widgets/app_bar_gradient.dart';
import '../widgets/nutrient_ring.dart';
import '../widgets/settings_action.dart';
import 'day_management_view.dart';
import 'search_view.dart';

class HomeView extends ConsumerStatefulWidget {
  const HomeView({super.key});

  @override
  ConsumerState<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends ConsumerState<HomeView> {
  late final AppLifecycleListener _lifecycle;
  bool _newDayDialogOpen = false;

  @override
  void initState() {
    super.initState();
    // Check for new day on startup
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkNewDay();
    });
    // Android mantiene la app en memoria durante días: al volver a primer
    // plano se comprueba si cambió la fecha (antes solo se hacía al arrancar
    // y lo registrado tras la medianoche iba al día anterior).
    _lifecycle = AppLifecycleListener(onResume: _onResume);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _onResume() async {
    final changed = await ref.read(homeProvider.notifier).syncToday();
    if (changed && mounted) await _checkNewDay();
  }

  Future<void> _checkNewDay() async {
    if (_newDayDialogOpen) return;
    final DateTime? found;
    try {
      found = await _previousDayToExport();
    } catch (e) {
      _showError('No se pudo comprobar el día anterior: $e');
      return;
    }
    if (found == null || !mounted) return;
    final lastDate = found;

    final dateStr = DateFormat('yyyy-MM-dd').format(lastDate);
    _newDayDialogOpen = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Nuevo Día Detectado'),
        content: Text(
          '¿Desea exportar el día anterior ($dateStr) antes de iniciar el nuevo día?',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext); // Cancel -> Stay
            },
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              try {
                await ref.read(mealRepositoryProvider).clearMealsAndItems();
              } catch (e) {
                _showError('No se pudo descartar el día: $e');
              }
              ref.read(homeProvider.notifier).refresh();
            },
            child: const Text('Descartar'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await _exportDay(lastDate);
            },
            child: const Text('Exportar'),
          ),
        ],
      ),
    ).whenComplete(() => _newDayDialogOpen = false);
  }

  /// Fecha anterior con comidas sin exportar, o null.
  Future<DateTime?> _previousDayToExport() async {
    final lastDate = await ref.read(checkNewDayOnStartupProvider)();
    if (lastDate == null) return null;
    final meals = await ref
        .read(mealRepositoryProvider)
        .getMealsByDate(lastDate);
    return meals.isEmpty ? null : lastDate;
  }

  /// Exporta el día (y vacía las comidas si se guardó, ver [ExportDayToCsv]).
  /// Si el usuario cancela el diálogo de guardado no se muestra nada (antes
  /// aparecía "Exportado a: " vacío).
  Future<void> _exportDay(DateTime date) async {
    try {
      final path = await ref.read(exportDayToCsvProvider)(date);
      if (path.isEmpty) return;
      ref.read(homeProvider.notifier).refresh();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Exportado a: $path')));
      }
    } catch (e) {
      _showError('Error al exportar: $e');
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: context.colores.peligro,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final homeState = ref.watch(homeProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Calorías'),
        flexibleSpace: const AppBarGradient(),
        actions: const [SettingsAction()],
      ),
      body: homeState.isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (homeState.error != null)
                    Card(
                      color: context.colores.peligro.withValues(alpha: 0.1),
                      child: ListTile(
                        leading: Icon(
                          Icons.error_outline,
                          color: context.colores.peligro,
                        ),
                        title: Text(homeState.error!),
                        trailing: TextButton(
                          onPressed: () =>
                              ref.read(homeProvider.notifier).refresh(),
                          child: const Text('Reintentar'),
                        ),
                      ),
                    ),
                  Text(
                    'Balance nutricional del día',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _fechaLarga(homeState.selectedDate),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _SummaryCard(
                    kcal: homeState.totalKcal,
                    kcalTarget: settings.kcalTarget.toDouble(),
                    macros: [
                      _Macro(
                        'Proteínas',
                        homeState.totalProteins,
                        settings.proteinsRequired,
                        context.colores.anilloProteinas,
                      ),
                      _Macro(
                        'Grasas',
                        homeState.totalFats,
                        settings.fatsRequired,
                        context.colores.anilloGrasas,
                      ),
                      _Macro(
                        'Carbohidratos',
                        homeState.totalCarbs,
                        settings.carbsRequired,
                        context.colores.anilloCarbohidratos,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _OtherNutrientsCard(
                    sinAlguno: homeState.mealItems.values
                        .expand((l) => l)
                        .where(
                          (i) =>
                              i.grasasSaturadas == null ||
                              i.azucares == null ||
                              i.sal == null,
                        )
                        .length,
                    filas: [
                      ('Grasas saturadas', homeState.saturadas),
                      ('Azúcares', homeState.azucares),
                      ('Sal', homeState.sal),
                    ],
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    style: _botonGrande(theme),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SearchView()),
                    ),
                    icon: const Icon(Icons.add),
                    label: const Text('Registrar ingesta de...'),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.tonalIcon(
                    style: _botonGrande(theme),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const DayManagementView(),
                      ),
                    ),
                    icon: const Icon(Icons.restaurant_menu),
                    label: const Text('Gestionar ingestas del día'),
                  ),
                ],
              ),
            ),
    );
  }

  static ButtonStyle _botonGrande(ThemeData theme) => FilledButton.styleFrom(
    minimumSize: const Size.fromHeight(48),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    textStyle: theme.textTheme.labelLarge?.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w600,
    ),
  );

  static final DateFormat _fechaFormato = DateFormat("EEEE, d 'de' MMMM", 'es');

  /// "Domingo, 29 de noviembre".
  static String _fechaLarga(DateTime d) {
    final s = _fechaFormato.format(d);
    return s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
  }
}

/// Un macronutriente con su objetivo diario.
class _Macro {
  final String nombre;
  final double consumido;
  final double objetivo;
  final Color color;

  const _Macro(this.nombre, this.consumido, this.objetivo, this.color);
}

final NumberFormat _entero = NumberFormat('#,##0', 'es');

String _fmt(double v) => _entero.format(v.round());

/// Resumen: calorías con su anillo y los tres macronutrientes debajo.
class _SummaryCard extends StatelessWidget {
  final double kcal;
  final double kcalTarget;
  final List<_Macro> macros;

  const _SummaryCard({
    required this.kcal,
    required this.kcalTarget,
    required this.macros,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final resto = kcalTarget - kcal;
    final exceso = resto < 0;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                NutrientRing(
                  consumed: kcal,
                  target: kcalTarget,
                  color: context.colores.anilloKcal,
                  size: 112,
                  strokeFraction: 0.08,
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Calorías',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: _fmt(kcal),
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            TextSpan(
                              text: ' / ${_fmt(kcalTarget)} kcal',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        exceso
                            ? 'Exceso: ${_fmt(-resto)} kcal'
                            : 'Quedan ${_fmt(resto)} kcal',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: exceso ? context.colores.anilloExceso : null,
                          fontWeight: exceso ? FontWeight.w600 : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Divider(height: 1),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final m in macros) Expanded(child: _MacroTile(m)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MacroTile extends StatelessWidget {
  final _Macro macro;

  const _MacroTile(this.macro);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final resto = macro.objetivo - macro.consumido;
    final exceso = resto < 0;
    return Column(
      children: [
        NutrientRing(
          consumed: macro.consumido,
          target: macro.objetivo,
          color: macro.color,
          size: 64,
        ),
        const SizedBox(height: 8),
        Text(
          macro.nombre,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '${_fmt(macro.consumido)} / ${_fmt(macro.objetivo)} g',
          style: theme.textTheme.bodySmall,
        ),
        Text(
          exceso ? 'Exceso: ${_fmt(-resto)} g' : 'Quedan ${_fmt(resto)} g',
          style: theme.textTheme.bodySmall?.copyWith(
            color: exceso ? context.colores.anilloExceso : muted,
            fontWeight: exceso ? FontWeight.w600 : null,
          ),
        ),
      ],
    );
  }
}

/// Grasas saturadas, azúcares y sal: solo suman los alimentos que los dan.
class _OtherNutrientsCard extends StatelessWidget {
  final List<(String, PartialTotal)> filas;

  /// Alimentos del día a los que les falta alguno de estos datos.
  final int sinAlguno;

  const _OtherNutrientsCard({required this.filas, required this.sinAlguno});

  static final NumberFormat _dos = NumberFormat('#,##0.00', 'es');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < filas.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${filas[i].$1}:',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  Text(
                    filas[i].$2.sinDatos
                        ? '—'
                        : '${_dos.format(filas[i].$2.total)} g',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
            if (sinAlguno > 0) ...[
              const SizedBox(height: 10),
              Text(
                sinAlguno == 1
                    ? '1 alimento del día no indica alguno de estos datos: '
                          'el total solo suma los que sí.'
                    : '$sinAlguno alimentos del día no indican alguno de '
                          'estos datos: el total solo suma los que sí.',
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
