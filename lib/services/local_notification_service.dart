import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../global.dart';
import '../screens/alerta_portero_screen.dart';

class AlertaData {
  final String tipo;
  final String titulo;
  final String cuerpo;
  final String viviendaId;

  AlertaData({
    required this.tipo,
    required this.titulo,
    required this.cuerpo,
    required this.viviendaId,
  });

  factory AlertaData.fromJson(String payloadJson) {
    final dynamic data = jsonDecode(payloadJson);
    return AlertaData(
      tipo: (data['tipo'] ?? 'timbre').toString(),
      titulo: (data['titulo'] ?? 'Alerta de Portero').toString(),
      cuerpo: (data['cuerpo'] ?? '').toString(),
      viviendaId: (data['vivienda_id'] ?? '1').toString(),
    );
  }
}

class LocalNotificationService {
  static final FlutterLocalNotificationsPlugin _notificaciones =
      FlutterLocalNotificationsPlugin();

  static const MethodChannel _canalTimbre =
      MethodChannel('com.controlaccesosjt.app/ringtone');

  static bool _pantallaAlertaAbierta = false;

  static bool get estaAlertaAbierta =>
      _pantallaAlertaAbierta || AlertaPorteroScreen.estaAbierta;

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
    if (!AlertaPorteroScreen.puedeAbrirse()) return;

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

      final dynamic data = jsonDecode(contenido);
      final int ts = data['timestamp'] ?? 0;
      final int diferenciaMs = DateTime.now().millisecondsSinceEpoch - ts;

      if (diferenciaMs > 45000) return null;

      return AlertaData(
        tipo: (data['tipo'] ?? 'timbre').toString(),
        titulo: (data['titulo'] ?? 'Alerta de Portero').toString(),
        cuerpo: (data['cuerpo'] ?? '').toString(),
        viviendaId: (data['vivienda_id'] ?? '1').toString(),
      );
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

    const canalUrgente = AndroidNotificationChannel(
      'portero_urgente_channel_v6',
      'Alertas Urgentes de Portero',
      description: 'Timbre de puerta y alertas de bloqueo de seguridad',
      importance: Importance.max,
      playSound: false,
      enableVibration: false,
    );

    await androidPlugin?.createNotificationChannel(canalNormal);
    await androidPlugin?.createNotificationChannel(canalUrgente);
  }

  static Future<void> solicitarPermisos() async {
    try {
      final androidPlugin =
          _notificaciones.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.requestNotificationsPermission();
      await androidPlugin?.requestFullScreenIntentPermission();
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
    if (_pantallaAlertaAbierta || !AlertaPorteroScreen.puedeAbrirse()) return;

    _pantallaAlertaAbierta = true;
    AlertaPorteroScreen.estaAbierta = true;
    limpiarAlertaPendiente();
    detenerNotificacionBanner();

    final idRecibido = int.tryParse(viviendaId) ?? 0;
    if (idRecibido > 0) {
      viviendaIdActual = idRecibido;
    }

    navigatorKey.currentState
        ?.push(
          MaterialPageRoute(
            builder: (_) => AlertaPorteroScreen(
              tipo: tipo,
              titulo: titulo,
              mensaje: cuerpo,
              viviendaId: viviendaId,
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

  static Future<void> mostrarAlertaCritica({
    required String tipo,
    required String titulo,
    required String mensaje,
    required String viviendaId,
  }) async {
    if (!AlertaPorteroScreen.puedeAbrirse()) return;

    const android = AndroidNotificationDetails(
      'portero_urgente_channel_v6',
      'Alertas Urgentes de Portero',
      channelDescription: 'Timbre de puerta y alertas de bloqueo de seguridad',
      importance: Importance.max,
      priority: Priority.max,
      fullScreenIntent: true,
      category: AndroidNotificationCategory.call,
      playSound: false,
      enableVibration: false,
      ongoing: true,
      autoCancel: true,
    );

    final payload = jsonEncode({
      'tipo': tipo,
      'titulo': titulo,
      'cuerpo': mensaje,
      'vivienda_id': viviendaId,
    });

    final detalles = NotificationDetails(android: android);

    await _notificaciones.show(
      999,
      titulo,
      mensaje,
      detalles,
      payload: payload,
    );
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
      return AlertaData.fromJson(detalles.notificationResponse!.payload!);
    }
    return null;
  }
}