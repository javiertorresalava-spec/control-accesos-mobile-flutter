import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../main.dart';
import '../services/api_service.dart';
import '../services/local_notification_service.dart';
import '../global.dart';

class AlertaPorteroScreen extends StatefulWidget {
  static bool estaAbierta = false;
  static DateTime? ultimaVezCerrada;

  static bool puedeAbrirse() {
    if (estaAbierta) return false;
    final cerrada = ultimaVezCerrada;
    if (cerrada != null &&
        DateTime.now().difference(cerrada).inSeconds < 5) {
      return false;
    }
    return true;
  }

  final String tipo;
  final String titulo;
  final String mensaje;
  final String viviendaId;
  final bool desdeSegundoPlano;

  const AlertaPorteroScreen({
    super.key,
    required this.tipo,
    required this.titulo,
    required this.mensaje,
    required this.viviendaId,
    this.desdeSegundoPlano = false,
  });

  @override
  State<AlertaPorteroScreen> createState() => _AlertaPorteroScreenState();
}

class _AlertaPorteroScreenState extends State<AlertaPorteroScreen>
    with SingleTickerProviderStateMixin {
  static const MethodChannel _canalTimbre =
      MethodChannel('com.controlaccesosjt.app/ringtone');

  Timer? _vibracionTimer;
  late AnimationController _pulsoController;
  bool _alertaYaCerrada = false;

  Future<void> _iniciarRingtoneYVibracion() async {
    try {
      await _canalTimbre.invokeMethod('iniciarTimbre');
    } catch (_) {}
  }

  Future<void> _detenerRingtoneYVibracion() async {
    try {
      await _canalTimbre.invokeMethod('detenerTimbre');
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    AlertaPorteroScreen.estaAbierta = true;

    LocalNotificationService.detenerNotificacionBanner();
    _iniciarRingtoneYVibracion();

    _pulsoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);

    HapticFeedback.heavyImpact();
    _vibracionTimer = Timer.periodic(
      const Duration(milliseconds: 1200),
      (_) => HapticFeedback.heavyImpact(),
    );
  }

  @override
  void dispose() {
    if (!_alertaYaCerrada) {
      LocalNotificationService.marcarAlertaCerrada();
      LocalNotificationService.cancelarTodas();
    }
    _detenerRingtoneYVibracion();
    _vibracionTimer?.cancel();
    _pulsoController.dispose();
    super.dispose();
  }

  Future<void> _contestarYVerCamara() async {
    if (_alertaYaCerrada) return;
    _alertaYaCerrada = true;
    LocalNotificationService.marcarAlertaCerrada();

    if (widget.tipo == 'timbre') {
      ApiService.emitirAudioPortero('residente_atendiendo');
    }

    await _detenerRingtoneYVibracion();
    _vibracionTimer?.cancel();
    await LocalNotificationService.cancelarTodas();

    final idRecibido = int.tryParse(widget.viviendaId) ?? 0;
    if (viviendaIdActual == 0 && idRecibido > 0) {
      viviendaIdActual = idRecibido;
    }

    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => const HomeScreen(indiceInicial: 2),
      ),
      (route) => false,
    );
  }

  Future<void> _ignorarAlerta() async {
    if (_alertaYaCerrada) return;
    _alertaYaCerrada = true;
    LocalNotificationService.marcarAlertaCerrada();

    await _detenerRingtoneYVibracion();
    _vibracionTimer?.cancel();
    await LocalNotificationService.cancelarTodas();

    final bool esTimbre = widget.tipo == 'timbre';
    final bool volverAfuera = esTimbre && widget.desdeSegundoPlano;

    if (volverAfuera) {
      try {
        await _canalTimbre.invokeMethod('enviarAlFondo');
      } catch (_) {}

      if (!mounted) return;
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      } else {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (_) => const HomeScreen(indiceInicial: 0),
          ),
          (route) => false,
        );
      }
      return;
    }

    final idRecibido = int.tryParse(widget.viviendaId) ?? 0;
    if (viviendaIdActual == 0 && idRecibido > 0) {
      viviendaIdActual = idRecibido;
    }

    try {
      await _canalTimbre.invokeMethod('prepararMenuPrincipal');
    } catch (_) {}

    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => const HomeScreen(indiceInicial: 0),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool esBloqueoCasa = widget.tipo == 'bloqueo_casa';
    final bool esBloqueo = widget.tipo == 'bloqueo' || esBloqueoCasa;
    final Color colorFondo =
        esBloqueo ? const Color(0xFF450A0A) : const Color(0xFF0F172A);
    final Color colorAcento =
        esBloqueo ? const Color(0xFFEF4444) : const Color(0xFF2563EB);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_alertaYaCerrada) {
          _ignorarAlerta();
        }
      },
      child: Scaffold(
        backgroundColor: colorFondo,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        esBloqueo ? Icons.shield_outlined : Icons.sensor_door,
                        color: Colors.white,
                        size: 17,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          esBloqueoCasa
                              ? "ALERTA DE SEGURIDAD • CASA ${widget.viviendaId}"
                              : esBloqueo
                                  ? "ALERTA DE SEGURIDAD • PORTERO IoT"
                                  : "VIDEOPORTERO RESIDENCIAL • CASA ${widget.viviendaId}",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 11.5,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                Column(
                  children: [
                    ScaleTransition(
                      scale: Tween(begin: 0.95, end: 1.08)
                          .animate(_pulsoController),
                      child: Container(
                        width: 130,
                        height: 130,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colorAcento.withOpacity(0.25),
                          border: Border.all(color: colorAcento, width: 3),
                        ),
                        child: Icon(
                          esBloqueo
                              ? Icons.gpp_bad_rounded
                              : Icons.videocam_rounded,
                          color: Colors.white,
                          size: 64,
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    Text(
                      widget.titulo,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      widget.mensaje,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 16,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),

                Column(
                  children: [
                    if (!esBloqueoCasa) ...[
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _contestarYVerCamara,
                          icon: const Icon(Icons.videocam, size: 24),
                          label: const Text(
                            "CONTESTAR Y VER CÁMARA",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.4,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF16A34A),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              vertical: 15,
                              horizontal: 16,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _ignorarAlerta,
                        icon: const Icon(Icons.close),
                        label: Text(
                          esBloqueoCasa
                              ? "ENTENDIDO / CERRAR ALERTA"
                              : "IGNORAR ALERTA",
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white70,
                          side: const BorderSide(color: Colors.white30),
                          padding: const EdgeInsets.symmetric(
                            vertical: 14,
                            horizontal: 16,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}