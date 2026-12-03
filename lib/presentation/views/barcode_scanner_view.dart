import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../core/app_colors.dart';
import '../../core/styles.dart';
import '../widgets/app_bar_gradient.dart';
import '../widgets/dialog_controllers.dart';

/// Lector de códigos de barras a pantalla completa. Devuelve el código leído
/// (`Navigator.pop(context, codigo)`) o null si se cancela. Permite escribir
/// el código a mano si la cámara no está disponible.
class BarcodeScannerView extends StatefulWidget {
  final String title;

  const BarcodeScannerView({super.key, this.title = 'Escanear código'});

  /// Abre el lector y devuelve el código, o null.
  static Future<String?> scan(
    BuildContext context, {
    String title = 'Escanear código',
  }) {
    return Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => BarcodeScannerView(title: title)),
    );
  }

  @override
  State<BarcodeScannerView> createState() => _BarcodeScannerViewState();
}

class _BarcodeScannerViewState extends State<BarcodeScannerView> {
  bool _handled = false;

  void _onCode(String code) {
    if (_handled) return;
    _handled = true;
    HapticFeedback.mediumImpact();
    Navigator.pop(context, code);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(widget.title),
        flexibleSpace: const AppBarGradient(),
      ),
      body: BarcodeScannerPanel(onCode: _onCode),
    );
  }
}

/// Pide el código escrito a mano. Devuelve null si se cancela.
Future<String?> askBarcodeManually(BuildContext context) async {
  final code = await showDialog<String>(
    context: context,
    builder: (_) => DialogControllers(
      iniciales: const [''],
      builder: (ctx, c) => _manualCodeDialog(ctx, c.first),
    ),
  );
  return (code == null || code.isEmpty) ? null : code;
}

Widget _manualCodeDialog(BuildContext ctx, TextEditingController ctrl) =>
    AlertDialog(
      title: const Text('Escribir código'),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: 'Números bajo las barras',
          hintText: 'Ej: 8410000000000',
        ),
        onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
          child: const Text('Aceptar'),
        ),
      ],
    );

/// Cámara con marco, linterna, mensajes de error y entrada manual del código.
///
/// Llama a [onCode] por cada código detectado. No filtra repeticiones ni
/// vibra: quien lo usa decide y vibra al aceptar el código (la vista a
/// pantalla completa se cierra con el primero; el modo carrito aplica su
/// propia espera). Con [compacto] se adapta a una franja de la pantalla.
///
/// Solo lee mientras se ve: con una hoja, un diálogo u otra pantalla encima
/// (su ruta deja de ser la actual), con [activo] a false o con la app en
/// segundo plano, la cámara se detiene y no avisa de nada.
class BarcodeScannerPanel extends StatefulWidget {
  final ValueChanged<String> onCode;
  final bool compacto;
  final String instrucciones;

  /// Con false la cámara se pausa (p. ej. mientras quien la usa atiende el
  /// código anterior).
  final bool activo;

  const BarcodeScannerPanel({
    super.key,
    required this.onCode,
    this.compacto = false,
    this.instrucciones = 'Apunta al código de barras del envase',
    this.activo = true,
  });

  @override
  State<BarcodeScannerPanel> createState() => _BarcodeScannerPanelState();
}

/// Al pasar un controlador propio, `MobileScanner` no pausa la cámara al
/// salir de la app (solo lo hace con su controlador interno; la doc de
/// mobile_scanner pide gestionarlo uno mismo). Aquí se gestiona todo junto:
/// app en segundo plano (se para y libera la cámara), algo encima o
/// [BarcodeScannerPanel.activo] a false (se pausa: se reanuda más rápido).
class _BarcodeScannerPanelState extends State<BarcodeScannerPanel>
    with WidgetsBindingObserver {
  /// Ninguna otra ruta (hoja, diálogo, pantalla) tapa la del lector.
  bool _visible = true;

  /// La app está en primer plano.
  bool _appActiva = true;

  /// Hay un arranque, pausa o parada en curso.
  bool _cambiando = false;

  /// Algo cambió durante [_cambiando]: al acabar se vuelve a comprobar.
  bool _pendiente = false;

  /// La cámara debe estar leyendo códigos.
  bool get _leyendo => widget.activo && _visible && _appActiva;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller.addListener(_alCambiarCamara);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Se vuelve a llamar cada vez que se abre o cierra algo encima.
    final visible = ModalRoute.isCurrentOf(context) ?? true;
    if (visible != _visible) {
      _visible = visible;
      unawaited(_sincronizarCamara());
    }
  }

  @override
  void didUpdateWidget(covariant BarcodeScannerPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activo != widget.activo) unawaited(_sincronizarCamara());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _appActiva = true;
      case AppLifecycleState.inactive:
        _appActiva = false;
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        return;
    }
    unawaited(_sincronizarCamara());
  }

  /// Cambios del propio controlador (p. ej. acaba de arrancar solo con algo
  /// encima): se corrige, pero sin reintentar un arranque que falló.
  void _alCambiarCamara() => unawaited(_sincronizarCamara(reintentar: false));

  /// Lleva la cámara al estado que toca: en marcha si [_leyendo]; si no, en
  /// pausa (algo encima) o parada (app en segundo plano). Una operación cada
  /// vez. Sin permiso no hace nada: pedirlo otra vez al volver a la app
  /// sería un bucle de diálogos.
  Future<void> _sincronizarCamara({bool reintentar = true}) async {
    if (_cambiando) {
      if (reintentar) _pendiente = true;
      return;
    }
    final estado = _controller.value;
    if (!estado.hasCameraPermission || estado.isStarting) return;
    Future<void> Function()? accion;
    if (_leyendo) {
      if (!estado.isRunning && (reintentar || estado.error == null)) {
        accion = _controller.start;
      }
    } else if (estado.isRunning) {
      accion = _appActiva ? _controller.pause : _controller.stop;
    }
    if (accion == null) return;
    _cambiando = true;
    try {
      await accion();
    } catch (_) {
      // Los fallos de la cámara quedan en su estado y los muestra
      // _buildError.
    } finally {
      _cambiando = false;
    }
    if (!mounted) return;
    final otraVez = _pendiente;
    _pendiente = false;
    unawaited(_sincronizarCamara(reintentar: otraVez));
  }

  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    detectionTimeoutMs: 500,
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
      BarcodeFormat.code128,
      BarcodeFormat.code39,
      BarcodeFormat.itf14,
    ],
  );

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_alCambiarCamara);
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    // Lo que llega mientras se pausa la cámara se descarta.
    if (!_leyendo) return;
    for (final b in capture.barcodes) {
      final code = b.rawValue?.trim();
      if (code != null && code.isNotEmpty) {
        widget.onCode(code);
        return;
      }
    }
  }

  Future<void> _typeManually() async {
    final code = await askBarcodeManually(context);
    if (code != null && mounted) widget.onCode(code);
  }

  Widget _buildError(BuildContext context, MobileScannerException error) {
    final String message;
    switch (error.errorCode) {
      case MobileScannerErrorCode.permissionDenied:
        message =
            'La app no tiene permiso para usar la cámara.\n'
            'Actívalo en Ajustes del teléfono → Aplicaciones → cal_counter → '
            'Permisos → Cámara, o escribe el código a mano.';
      case MobileScannerErrorCode.unsupported:
        message =
            'Este dispositivo no tiene una cámara compatible. '
            'Puedes escribir el código a mano.';
      default:
        message =
            'No se pudo abrir la cámara (${error.errorCode.name}). '
            'Puedes escribir el código a mano.';
    }
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppStyles.paddingMedium),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.no_photography,
                color: Colors.white70,
                size: widget.compacto ? 32 : 64,
              ),
              const SizedBox(height: AppStyles.paddingSmall),
              Text(
                message,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: widget.compacto ? 13 : 16,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _torchButton() {
    return ValueListenableBuilder<MobileScannerState>(
      valueListenable: _controller,
      builder: (context, state, _) {
        if (state.torchState == TorchState.unavailable) {
          return const SizedBox.shrink();
        }
        final on = state.torchState == TorchState.on;
        return IconButton(
          tooltip: on ? 'Apagar linterna' : 'Encender linterna',
          color: Colors.white,
          icon: Icon(on ? Icons.flash_on : Icons.flash_off),
          onPressed: _controller.toggleTorch,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final compacto = widget.compacto;
    // La imagen de la cámara va siempre sobre negro y con texto blanco, sea
    // cual sea el tema; la paleta se ve en el marco y en el panel.
    final colores = context.colores;
    return ColoredBox(
      color: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(
            child: MobileScanner(
              controller: _controller,
              onDetect: _onDetect,
              errorBuilder: _buildError,
            ),
          ),
          IgnorePointer(
            child: Center(
              child: Container(
                width: compacto ? 240 : 280,
                height: compacto ? 110 : 160,
                decoration: BoxDecoration(
                  border: Border.all(color: colores.vivo, width: 3),
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
          Positioned(top: 4, right: 4, child: _torchButton()),
          if (compacto)
            Positioned(
              left: 8,
              right: 8,
              bottom: 6,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.instrucciones,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      maxLines: 2,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _typeManually,
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    icon: const Icon(Icons.keyboard, size: 18),
                    label: const Text('A mano'),
                  ),
                ],
              ),
            )
          else
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                child: Container(
                  width: double.infinity,
                  margin: const EdgeInsets.all(AppStyles.paddingMedium),
                  padding: const EdgeInsets.all(AppStyles.paddingMedium),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        colores.barraInicio.withValues(alpha: 0.88),
                        colores.barraFin.withValues(alpha: 0.88),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.instrucciones,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppStyles.paddingSmall),
                      OutlinedButton.icon(
                        onPressed: _typeManually,
                        icon: const Icon(Icons.keyboard),
                        label: const Text('Escribir el código a mano'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white70),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
