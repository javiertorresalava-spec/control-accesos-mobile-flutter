import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import '../global.dart';
import 'api_service.dart';
import 'local_notification_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();

    final tipo = message.data['tipo'];
    if (esTipoAlertaCritica(tipo)) {
      final titulo = message.data['titulo'] ?? 'Alerta de Portero';
      final cuerpo = message.data['cuerpo'] ?? '';
      final viviendaId = message.data['vivienda_id'] ?? '0';

      // Solo se guarda como respaldo breve (45 s). TimbreReceiver.kt maneja
      // nativamente audio, vibración, wakeLock, notificación 2026 y pantalla completa.
      await LocalNotificationService.guardarAlertaPendiente(
        tipo: tipo!,
        titulo: titulo,
        cuerpo: cuerpo,
        viviendaId: viviendaId,
      );
    }
  } catch (e) {
    debugPrint("Error en firebaseMessagingBackgroundHandler: $e");
  }
}

class PushService {
  static bool _listenersConfigurados = false;

  static Future<void> sincronizarToken([String? tokenForzado]) async {
    if (viviendaIdActual <= 0) return;

    try {
      final token =
          tokenForzado ?? await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;

      final ok = await ApiService.registrarTokenFCM(viviendaIdActual, token);
      if (ok) {
        debugPrint("TOKEN FCM sincronizado para Casa $viviendaIdActual");
      } else {
        debugPrint(
          "No se pudo sincronizar TOKEN FCM para Casa $viviendaIdActual",
        );
      }
    } catch (e) {
      debugPrint("Error sincronizando TOKEN FCM: $e");
    }
  }

  static Future<void> inicializar() async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      debugPrint("TOKEN FCM: $token");

      if (token != null && token.isNotEmpty && viviendaIdActual > 0) {
        await sincronizarToken(token);
      }
    } catch (e) {
      debugPrint("Error obteniendo TOKEN FCM inicial: $e");
    }

    if (_listenersConfigurados) return;
    _listenersConfigurados = true;

    // 1. Si Firebase rota o renueva el token, actualiza la tabla fcm_tokens en la Pi 5
    FirebaseMessaging.instance.onTokenRefresh.listen((nuevoToken) async {
      debugPrint("TOKEN FCM renovado: $nuevoToken");
      await sincronizarToken(nuevoToken);
    });

    // 2. Dentro de la app: abre directo la pantalla de alerta sin banner redundante
    FirebaseMessaging.onMessage.listen((mensaje) async {
      final tipo = mensaje.data['tipo'];

      if (esTipoAlertaCritica(tipo)) {
        if (LocalNotificationService.estaAlertaAbierta) return;

        final titulo = mensaje.data['titulo'] ?? 'Alerta de Portero';
        final cuerpo = mensaje.data['cuerpo'] ?? '';
        final viviendaId = mensaje.data['vivienda_id'] ?? '0';

        LocalNotificationService.abrirPantallaAlerta(
          tipo: tipo!,
          titulo: titulo,
          cuerpo: cuerpo,
          viviendaId: viviendaId,
          desdeSegundoPlano: false,
        );
      } else {
        await LocalNotificationService.mostrar(
          mensaje.notification?.title ??
              mensaje.data['titulo'] ??
              "Notificación",
          mensaje.notification?.body ?? mensaje.data['cuerpo'] ?? "",
        );
      }
    });

    // 3. Al tocar una notificación desde segundo plano
    FirebaseMessaging.onMessageOpenedApp.listen((mensaje) async {
      await LocalNotificationService.limpiarAlertaPendiente();
      final tipo = mensaje.data['tipo'];
      if (esTipoAlertaCritica(tipo)) {
        LocalNotificationService.abrirPantallaAlerta(
          tipo: tipo!,
          titulo: mensaje.data['titulo'] ?? 'Alerta de Portero',
          cuerpo: mensaje.data['cuerpo'] ?? '',
          viviendaId: mensaje.data['vivienda_id'] ?? '0',
          desdeSegundoPlano: true,
        );
      }
    });
  }

  static Future<String?> obtenerToken() async {
    return await FirebaseMessaging.instance.getToken();
  }
}