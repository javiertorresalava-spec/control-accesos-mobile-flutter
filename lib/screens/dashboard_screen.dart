import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../global.dart';
import '../services/api_service.dart';
import 'login_screen.dart';
import '../services/auth_service.dart';
import '../services/session_service.dart';

class DashboardScreen extends StatefulWidget {
  final ValueChanged<int>? onCambiarTab;

  const DashboardScreen({
    super.key,
    this.onCambiarTab,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _cargando = true;
  List<dynamic> _historialCasa = [];
  List<dynamic> _notificacionesCasa = [];
  List<dynamic> _evidenciasCasa = [];

  @override
  void initState() {
    super.initState();
    _cargarDatosResidente();
  }

  Future<void> _cargarDatosResidente() async {
    if (mounted) {
      setState(() {
        _cargando = true;
      });
    }

    try {
      final resultados = await Future.wait([
        ApiService.obtenerHistorial().catchError((_) => <dynamic>[]),
        ApiService.obtenerNotificaciones().catchError((_) => <dynamic>[]),
        ApiService.obtenerEvidencias().catchError((_) => <dynamic>[]),
      ]);

      if (!mounted) return;
      setState(() {
        _historialCasa = resultados[0];
        _notificacionesCasa = resultados[1];
        _evidenciasCasa = resultados[2];
        _cargando = false;
      });
    } catch (e) {
      debugPrint("Error cargando inicio residente: $e");
      if (mounted) {
        setState(() {
          _cargando = false;
        });
      }
    }
  }

  String _formatearFechaCorta(dynamic fechaRaw) {
    if (fechaRaw == null) return "";
    final texto = fechaRaw.toString().trim();
    if (texto.isEmpty) return "";
    final dt = DateTime.tryParse(texto.replaceFirst(' ', 'T'));
    if (dt == null) return texto;
    return DateFormat('dd/MM HH:mm').format(dt);
  }

  Future<void> _confirmarCerrarSesion() async {
    final salir = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Cerrar sesión"),
        content: const Text(
          "¿Deseas salir de tu cuenta de residente en este dispositivo?",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Cancelar"),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Salir"),
          ),
        ],
      ),
    );

    if (salir == true && mounted) {
      await AuthService.logout();
      await SessionService.cerrarSesion();
      viviendaIdActual = 0;
      usuarioActual = "";
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  Widget _botonAccionRapida({
    required IconData icono,
    required String titulo,
    required String subtitulo,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
          decoration: BoxDecoration(
            color: color.withOpacity(0.10),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withOpacity(0.25)),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
                child: Icon(icono, color: Colors.white, size: 22),
              ),
              const SizedBox(height: 10),
              Text(
                titulo,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitulo,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey.shade700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tarjetaMetricaCasa({
    required IconData icono,
    required String etiqueta,
    required String valor,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            child: Column(
              children: [
                Icon(icono, color: color, size: 26),
                const SizedBox(height: 6),
                Text(
                  valor,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  etiqueta,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nombreMostrar = usuarioActual.trim().isNotEmpty
        ? usuarioActual.trim()
        : "Residente Casa $viviendaIdActual";

    final ultimosEventos = _historialCasa.take(3).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text(
          "Mi Vivienda",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: "Actualizar",
            onPressed: _cargarDatosResidente,
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: "Cerrar sesión",
            onPressed: _confirmarCerrarSesion,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _cargarDatosResidente,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Tarjeta de bienvenida personalizada del residente
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F172A), Color(0xFF1E3A8A)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 10,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.16),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.home_rounded,
                                color: Colors.white,
                                size: 16,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                "Casa $viviendaIdActual",
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green.withOpacity(0.22),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.greenAccent.withOpacity(0.5),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.circle,
                                color: Colors.greenAccent,
                                size: 9,
                              ),
                              SizedBox(width: 6),
                              Text(
                                "Portería activa",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      "Hola, $nombreMostrar",
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Gestiona el acceso de tus visitantes y supervisa tu entrada en tiempo real.",
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.82),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              // 2. Accesos directos de 1 toque
              const Text(
                "Acciones Rápidas",
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _botonAccionRapida(
                    icono: Icons.vpn_key_rounded,
                    titulo: "Nuevo Pase",
                    subtitulo: "Código 10 min",
                    color: Colors.orange.shade700,
                    onTap: () => widget.onCambiarTab?.call(5),
                  ),
                  const SizedBox(width: 10),
                  _botonAccionRapida(
                    icono: Icons.videocam_rounded,
                    titulo: "Ver Cámara",
                    subtitulo: "En vivo",
                    color: const Color(0xFF1E3A8A),
                    onTap: () => widget.onCambiarTab?.call(2),
                  ),
                  const SizedBox(width: 10),
                  _botonAccionRapida(
                    icono: Icons.notifications_active_rounded,
                    titulo: "Alertas",
                    subtitulo: "Avisos casa",
                    color: Colors.red.shade600,
                    onTap: () => widget.onCambiarTab?.call(1),
                  ),
                ],
              ),

              const SizedBox(height: 22),

              // 3. Resumen exclusivo de la vivienda del residente
              Text(
                "Actividad de Casa $viviendaIdActual",
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 8),
              if (_cargando)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(child: CircularProgressIndicator()),
                )
              else
                Row(
                  children: [
                    _tarjetaMetricaCasa(
                      icono: Icons.door_front_door_outlined,
                      etiqueta: "Registros",
                      valor: _historialCasa.length.toString(),
                      color: Colors.blue.shade700,
                      onTap: () => widget.onCambiarTab?.call(3),
                    ),
                    const SizedBox(width: 8),
                    _tarjetaMetricaCasa(
                      icono: Icons.notifications_none_rounded,
                      etiqueta: "Alertas",
                      valor: _notificacionesCasa.length.toString(),
                      color: Colors.amber.shade800,
                      onTap: () => widget.onCambiarTab?.call(1),
                    ),
                    const SizedBox(width: 8),
                    _tarjetaMetricaCasa(
                      icono: Icons.photo_camera_outlined,
                      etiqueta: "Fotos",
                      valor: _evidenciasCasa.length.toString(),
                      color: Colors.teal.shade700,
                      onTap: () => widget.onCambiarTab?.call(4),
                    ),
                  ],
                ),

              const SizedBox(height: 22),

              // 4. Últimos movimientos en la puerta de la vivienda
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "Últimos Movimientos",
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  TextButton(
                    onPressed: () => widget.onCambiarTab?.call(3),
                    child: const Text("Ver historial"),
                  ),
                ],
              ),

              if (!_cargando && ultimosEventos.isEmpty)
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      "Aún no hay movimientos registrados para Casa $viviendaIdActual.",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                  ),
                )
              else
                ...ultimosEventos.map((item) {
                  final usuario =
                      (item["usuario"] ?? item["nombre"] ?? "Evento").toString();
                  final tipo =
                      (item["tipo_usuario"] ?? item["tipo"] ?? "").toString();
                  final accesoOk = item["acceso"] == true ||
                      item["acceso"].toString().toLowerCase() == "true";
                  final fechaTexto = _formatearFechaCorta(
                    item["fecha"] ?? item["fecha_hora"] ?? item["created_at"],
                  );

                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: accesoOk
                            ? Colors.green.withOpacity(0.14)
                            : Colors.red.withOpacity(0.14),
                        child: Icon(
                          accesoOk
                              ? Icons.check_circle_outline
                              : Icons.error_outline,
                          color: accesoOk ? Colors.green.shade700 : Colors.red,
                        ),
                      ),
                      title: Text(
                        usuario,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        tipo.isNotEmpty
                            ? "$tipo • ${accesoOk ? 'Permitido' : 'Denegado'}"
                            : (accesoOk ? "Acceso permitido" : "Acceso denegado"),
                        style: const TextStyle(fontSize: 12.5),
                      ),
                      trailing: Text(
                        fechaTexto,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}