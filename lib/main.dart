import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'screens/dashboard_screen.dart';
import 'screens/notificaciones_screen.dart';
import 'screens/camara_screen.dart';
import 'screens/historial_screen.dart';
import 'screens/evidencias_screen.dart';
import 'screens/codigo_screen.dart';
import 'screens/login_screen.dart';
import 'screens/alerta_portero_screen.dart';

import 'global.dart';
import 'services/push_service.dart';
import 'services/local_notification_service.dart';
import 'services/session_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  await LocalNotificationService.inicializar();
  await PushService.inicializar();

  // Restaurar sesión persistente si el usuario no cerró sesión manualmente
  final sesionGuardada = await SessionService.cargarSesion();
  if (sesionGuardada != null) {
    viviendaIdActual = sesionGuardada.viviendaId;
    usuarioActual = sesionGuardada.usuario;
    // Sincronizar token en segundo plano para no bloquear el arranque ni alertas en frío
    unawaited(PushService.sincronizarToken());
  }

  AlertaData? alertaInicial =
      await LocalNotificationService.verificarInicioDesdeAlerta();

  alertaInicial ??=
      await LocalNotificationService.leerYLimpiarAlertaPendiente();

  if (alertaInicial != null) {
    final idRecibido = int.tryParse(alertaInicial.viviendaId) ?? 0;
    if (!esTipoAlertaCritica(alertaInicial.tipo)) {
      alertaInicial = null;
    } else if (viviendaIdActual > 0 &&
        idRecibido > 0 &&
        idRecibido != viviendaIdActual) {
      alertaInicial = null;
    } else if (viviendaIdActual == 0 && idRecibido > 0) {
      viviendaIdActual = idRecibido;
    }
  }

  runApp(
    MyApp(
      alertaInicial: alertaInicial,
      sesionActiva: sesionGuardada != null && viviendaIdActual > 0,
    ),
  );
}

class MyApp extends StatefulWidget {
  final AlertaData? alertaInicial;
  final bool sesionActiva;

  const MyApp({
    super.key,
    this.alertaInicial,
    this.sesionActiva = false,
  });

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  static const MethodChannel _canalTimbre =
      MethodChannel('com.controlaccesosjt.app/ringtone');

  bool _alertaEnPantalla = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    LocalNotificationService.solicitarPermisos();
    _configurarEscuchaNativaTimbre();
  }

  void _configurarEscuchaNativaTimbre() {
    _canalTimbre.setMethodCallHandler((call) async {
      if (call.method == 'abrirAlertaPortero') {
        final args = Map<String, dynamic>.from(call.arguments ?? {});
        await _navegarAAlertaPortero(args);
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final pendiente =
            await _canalTimbre.invokeMethod('getAlertaPendiente');
        if (pendiente != null) {
          await _navegarAAlertaPortero(Map<String, dynamic>.from(pendiente));
        }
      } catch (_) {}
    });
  }

  Future<void> _navegarAAlertaPortero(Map<String, dynamic> datos) async {
    final tipo = datos['tipo']?.toString() ?? 'timbre';
    final viviendaId = datos['viviendaId']?.toString() ?? '0';
    final bool desdeSegundoPlano =
        (datos['desdeSegundoPlano']?.toString().toLowerCase() ?? 'true') !=
            'false';

    if (!esTipoAlertaCritica(tipo)) return;
    if (!LocalNotificationService.coincideConViviendaActual(viviendaId)) {
      return;
    }
    if (_alertaEnPantalla || !AlertaPorteroScreen.puedeAbrirse()) return;

    _alertaEnPantalla = true;
    AlertaPorteroScreen.estaAbierta = true;

    try {
      await LocalNotificationService.limpiarAlertaPendiente();

      final idRecibido = int.tryParse(viviendaId) ?? 0;
      if (viviendaIdActual == 0 && idRecibido > 0) {
        viviendaIdActual = idRecibido;
      }
      final viviendaMostrar =
          viviendaIdActual > 0 ? viviendaIdActual.toString() : viviendaId;

      await navigatorKey.currentState?.push(
        MaterialPageRoute(
          builder: (_) => AlertaPorteroScreen(
            tipo: tipo,
            titulo: datos['titulo']?.toString() ?? 'Alerta de Portero',
            mensaje: datos['mensaje']?.toString() ?? '',
            viviendaId: viviendaMostrar,
            desdeSegundoPlano: desdeSegundoPlano,
          ),
        ),
      );
    } finally {
      _alertaEnPantalla = false;
      AlertaPorteroScreen.estaAbierta = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _verificarAlertaAlDespertar();
    }
  }

  Future<void> _verificarAlertaAlDespertar() async {
    if (_alertaEnPantalla || !AlertaPorteroScreen.puedeAbrirse()) return;

    final alerta =
        await LocalNotificationService.leerYLimpiarAlertaPendiente();
    if (alerta == null) {
      try {
        final pendiente =
            await _canalTimbre.invokeMethod('getAlertaPendiente');
        if (pendiente != null) {
          await _navegarAAlertaPortero(Map<String, dynamic>.from(pendiente));
        }
      } catch (_) {}
      return;
    }

    if (!esTipoAlertaCritica(alerta.tipo)) return;
    if (!LocalNotificationService.coincideConViviendaActual(alerta.viviendaId)) {
      return;
    }
    if (_alertaEnPantalla || !AlertaPorteroScreen.puedeAbrirse()) return;

    _alertaEnPantalla = true;
    AlertaPorteroScreen.estaAbierta = true;
    try {
      final idRecibido = int.tryParse(alerta.viviendaId) ?? 0;
      if (viviendaIdActual == 0 && idRecibido > 0) {
        viviendaIdActual = idRecibido;
      }
      final viviendaMostrar =
          viviendaIdActual > 0 ? viviendaIdActual.toString() : alerta.viviendaId;
      await navigatorKey.currentState?.push(
        MaterialPageRoute(
          builder: (_) => AlertaPorteroScreen(
            tipo: alerta.tipo,
            titulo: alerta.titulo,
            mensaje: alerta.cuerpo,
            viviendaId: viviendaMostrar,
            desdeSegundoPlano: true,
          ),
        ),
      );
    } finally {
      _alertaEnPantalla = false;
      AlertaPorteroScreen.estaAbierta = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget pantallaInicial;
    if (widget.alertaInicial != null) {
      final viviendaMostrar = viviendaIdActual > 0
          ? viviendaIdActual.toString()
          : widget.alertaInicial!.viviendaId;
      pantallaInicial = AlertaPorteroScreen(
        tipo: widget.alertaInicial!.tipo,
        titulo: widget.alertaInicial!.titulo,
        mensaje: widget.alertaInicial!.cuerpo,
        viviendaId: viviendaMostrar,
        desdeSegundoPlano: true,
      );
    } else if (widget.sesionActiva) {
      pantallaInicial = const HomeScreen();
    } else {
      pantallaInicial = const LoginScreen();
    }

    return MaterialApp(
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2563EB),
          brightness: Brightness.light,
        ),
        cardTheme: const CardThemeData(
          elevation: 3,
          margin: EdgeInsets.symmetric(
            vertical: 8,
            horizontal: 4,
          ),
        ),
      ),
      home: pantallaInicial,
    );
  }
}

class HomeScreen extends StatefulWidget {
  final int indiceInicial;

  const HomeScreen({super.key, this.indiceInicial = 0});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late int paginaActual;

  @override
  void initState() {
    super.initState();
    paginaActual = widget.indiceInicial;
  }

  void _cambiarPestana(int index) {
    setState(() {
      paginaActual = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final paginas = [
      DashboardScreen(onCambiarTab: _cambiarPestana),
      const NotificacionesScreen(),
      const CamaraScreen(),
      const HistorialScreen(),
      const EvidenciasScreen(),
      const CodigoScreen(),
    ];

    return Scaffold(
      body: paginas[paginaActual],
      bottomNavigationBar: NavigationBar(
        height: 70,
        selectedIndex: paginaActual,
        onDestinationSelected: _cambiarPestana,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard),
            label: "Inicio",
          ),
          NavigationDestination(
            icon: Icon(Icons.notifications),
            label: "Alertas",
          ),
          NavigationDestination(
            icon: Icon(Icons.videocam),
            label: "Cámara",
          ),
          NavigationDestination(
            icon: Icon(Icons.history),
            label: "Historial",
          ),
          NavigationDestination(
            icon: Icon(Icons.photo),
            label: "Fotos",
          ),
          NavigationDestination(
            icon: Icon(Icons.key),
            label: "Código",
          ),
        ],
      ),
    );
  }
}