import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../global.dart';
import '../screens/alerta_portero_screen.dart';

bool esTipoAlertaCritica(String? tipo) {
  return tipo == 'timbre' || tipo == 'bloqueo' || tipo == 'bloqueo_casa';
}

class AlertaData {
  final String tipo;
  final String titulo;
  final String cuerpo;
  final String viviendaId;
  final int timestamp;

  AlertaData({
    required this.tipo,
    required this.titulo,
    required this.cuerpo,
    required this.viviendaId,
    this.timestamp = 0,
  });

  factory AlertaData.fromJson(String payloadJson) {
    final dynamic data = jsonDecode(payloadJson);
    return AlertaData(
      tipo: (data['tipo'] ?? 'timbre').toString(),
      titulo: (data['titulo'] ?? 'Alerta de Portero').toString(),
      cuerpo: (data['cuerpo'] ?? '').toString(),
      viviendaId: (data['vivienda_id'] ?? '0').toString(),
      timestamp: int.tryParse((data['timestamp'] ?? '0').toString()) ?? 0,
    );
  }
}

class LocalNotificationService {
  static final FlutterLocalNotificationsPlugin _notificaciones =
      FlutterLocalNotificationsPlugin();

  static const MethodChannel _canalTimbre =
      MethodChannel('com.controlaccesosjt.app/ringtone');

  static bool _pantallaAlertaAbierta = false;
  static const int _vigenciaMs = 45000;

  static bool get estaAlertaAbierta =>
      _pantallaAlertaAbierta || AlertaPorteroScreen.estaAbierta;

  static bool coincideConViviendaActual(String viviendaId) {
    final idRecibido = int.tryParse(viviendaId) ?? 0;
    if (viviendaIdActual > 0 && idRecibido > 0 && idRecibido != viviendaIdActual) {
      return false;
    }
    return true;
  }

  static void marcarAlertaCerrada() {
    _pantallaAlertaAbierta = false;
    AlertaPorteroScreen.estaAbierta = false;
    AlertaPorteroScreen.ultimaVezCerrada = DateTime.now();
  }

  static File get _archivoAlertaPendiente =>
      File('${Directory.systemTemp.path}/alerta_portero_pendiente.json');

  static Future<void> guardarAlertaPendiente({
    required String tipo,
    required String titulo,
    required String cuerpo,
    required String viviendaId,
  }) async {
    if (!esTipoAlertaCritica(tipo) || !AlertaPorteroScreen.puedeAbrirse()) return;

    try {
      final contenido = jsonEncode({
        'tipo': tipo,
        'titulo': titulo,
        'cuerpo': cuerpo,
        'vivienda_id': viviendaId,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      });
      await _archivoAlertaPendiente.writeAsString(contenido, flush: true);
    } catch (e) {
      debugPrint("Error guardando alerta pendiente: $e");
    }
  }

  static Future<AlertaData?> leerYLimpiarAlertaPendiente() async {
    try {
      if (!await _archivoAlertaPendiente.exists()) return null;

      final contenido = await _archivoAlertaPendiente.readAsString();
      await _archivoAlertaPendiente.delete();

      if (!AlertaPorteroScreen.puedeAbrirse()) return null;

      final alerta = AlertaData.fromJson(contenido);
      final int diferenciaMs =
          DateTime.now().millisecondsSinceEpoch - alerta.timestamp;

      if (alerta.timestamp == 0 || diferenciaMs > _vigenciaMs) return null;
      if (!esTipoAlertaCritica(alerta.tipo)) return null;
      if (!coincideConViviendaActual(alerta.viviendaId)) return null;

      return alerta;
    } catch (e) {
      debugPrint("Error leyendo alerta pendiente: $e");
      return null;
    }
  }

  static Future<void> limpiarAlertaPendiente() async {
    try {
      if (await _archivoAlertaPendiente.exists()) {
        await _archivoAlertaPendiente.delete();
      }
    } catch (_) {}
  }

  static Future<void> inicializar() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: android);

    await _notificaciones.initialize(
      settings,
      onDidReceiveNotificationResponse: (NotificationResponse response) async {
        await limpiarAlertaPendiente();
        if (response.payload != null && response.payload!.isNotEmpty) {
          abrirPantallaAlertaDesdePayload(response.payload!);
        }
      },
    );

    final androidPlugin = _notificaciones.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    const canalNormal = AndroidNotificationChannel(
      'accesos_channel',
      'Control de Accesos',
      description: 'Notificaciones de ingresos de residentes y visitantes',
      importance: Importance.high,
    );

    await androidPlugin?.createNotificationChannel(canalNormal);
  }

  static Future<void> solicitarPermisos() async {
    try {
      final androidPlugin =
          _notificaciones.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.requestNotificationsPermission();
      await androidPlugin?.requestFullScreenIntentPermission();
      await _canalTimbre.invokeMethod('solicitarPermisoPantallaCompleta');
      await _canalTimbre.invokeMethod('solicitarPermisoSobreApps');
    } catch (e) {
      debugPrint("Permisos de notificación: $e");
    }
  }

  static void abrirPantallaAlerta({
    required String tipo,
    required String titulo,
    required String cuerpo,
    required String viviendaId,
    bool desdeSegundoPlano = false,
  }) {
    if (!esTipoAlertaCritica(tipo)) return;
    if (!coincideConViviendaActual(viviendaId)) return;
    if (_pantallaAlertaAbierta || !AlertaPorteroScreen.puedeAbrirse()) return;

    _pantallaAlertaAbierta = true;
    AlertaPorteroScreen.estaAbierta = true;
    limpiarAlertaPendiente();
    detenerNotificacionBanner();

    final idRecibido = int.tryParse(viviendaId) ?? 0;
    if (viviendaIdActual == 0 && idRecibido > 0) {
      viviendaIdActual = idRecibido;
    }

    navigatorKey.currentState
        ?.push(
          MaterialPageRoute(
            builder: (_) => AlertaPorteroScreen(
              tipo: tipo,
              titulo: titulo,
              mensaje: cuerpo,
              viviendaId: viviendaIdActual > 0
                  ? viviendaIdActual.toString()
                  : viviendaId,
              desdeSegundoPlano: desdeSegundoPlano,
            ),
          ),
        )
        .then((_) {
      _pantallaAlertaAbierta = false;
      AlertaPorteroScreen.estaAbierta = false;
    });
  }

  static void abrirPantallaAlertaDesdePayload(String payloadJson) {
    try {
      final alerta = AlertaData.fromJson(payloadJson);
      final diferenciaMs =
          DateTime.now().millisecondsSinceEpoch - alerta.timestamp;
      if (alerta.timestamp > 0 && diferenciaMs > _vigenciaMs) return;

      abrirPantallaAlerta(
        tipo: alerta.tipo,
        titulo: alerta.titulo,
        cuerpo: alerta.cuerpo,
        viviendaId: alerta.viviendaId,
        desdeSegundoPlano: true,
      );
    } catch (e) {
      debugPrint("Error abriendo pantalla de alerta: $e");
    }
  }

  static Future<void> mostrar(String titulo, String mensaje) async {
    const android = AndroidNotificationDetails(
      'accesos_channel',
      'Control de Accesos',
      importance: Importance.high,
      priority: Priority.high,
    );

    const detalles = NotificationDetails(android: android);
    await _notificaciones.show(1, titulo, mensaje, detalles);
  }

  static Future<void> detenerNotificacionBanner() async {
    await _notificaciones.cancelAll();
  }

  static Future<void> cancelarTodas() async {
    _pantallaAlertaAbierta = false;
    await limpiarAlertaPendiente();
    await _notificaciones.cancelAll();
  }

  static Future<AlertaData?> verificarInicioDesdeAlerta() async {
    final detalles =
        await _notificaciones.getNotificationAppLaunchDetails();
    if (detalles != null &&
        detalles.didNotificationLaunchApp &&
        detalles.notificationResponse?.payload != null) {
      await limpiarAlertaPendiente();
      final alerta = AlertaData.fromJson(detalles.notificationResponse!.payload!);
      final diferenciaMs =
          DateTime.now().millisecondsSinceEpoch - alerta.timestamp;
      if (alerta.timestamp == 0 || diferenciaMs > _vigenciaMs) {
        await _notificaciones.cancelAll();
        return null;
      }
      if (!esTipoAlertaCritica(alerta.tipo)) return null;
      return alerta;
    }
    return null;
  }
}