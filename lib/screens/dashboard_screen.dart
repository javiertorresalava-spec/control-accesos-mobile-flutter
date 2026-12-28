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
  String _periodoSeleccionado = 'hoy';
  JsonMap _resumen = {};
  List<dynamic> _historialCasa = [];

  @override
  void initState() {
    super.initState();
    _cargarDatosResidente();
  }

  bool _esAccesoValido(dynamic item) {
    final tipo = (item['tipo_usuario'] ?? item['tipo'] ?? '')
        .toString()
        .trim()
        .toLowerCase();

    final accesoOk = item['acceso'] == true ||
        item['acceso'].toString().trim().toLowerCase() == 'true';

    final viviendaItem = int.tryParse((item['vivienda_id'] ?? '').toString());
    final mismaVivienda = viviendaIdActual == 0 ||
        viviendaItem == null ||
        viviendaItem == viviendaIdActual;

    return accesoOk &&
        (tipo == 'residente' || tipo == 'visitante') &&
        mismaVivienda;
  }

  DateTime? _parsearFecha(dynamic item) {
    final raw = item['fecha'] ?? item['fecha_hora'] ?? item['created_at'];
    if (raw == null) return null;
    final texto = raw.toString().trim();
    if (texto.isEmpty) return null;
    return DateTime.tryParse(texto.replaceFirst(' ', 'T'));
  }

  JsonMap _construirResumenFallback({
    required List<dynamic> historial,
    required List<dynamic> notificaciones,
    required List<dynamic> evidencias,
  }) {
    final ahora = DateTime.now();
    final inicioHoy = DateTime(ahora.year, ahora.month, ahora.day);
    final inicioSemana = inicioHoy.subtract(Duration(days: inicioHoy.weekday - 1));
    final inicioMes = DateTime(ahora.year, ahora.month, 1);

    final accesosValidos = historial.where(_esAccesoValido).toList();

    int contar(List<dynamic> lista, DateTime? desde) {
      if (desde == null) return lista.length;
      return lista.where((item) {
        final dt = _parsearFecha(item);
        return dt != null && !dt.isBefore(desde);
      }).length;
    }

    return {
      'hoy': {
        'registros': contar(accesosValidos, inicioHoy),
        'alertas': contar(notificaciones, inicioHoy),
        'fotos': contar(evidencias, inicioHoy),
      },
      'semana': {
        'registros': contar(accesosValidos, inicioSemana),
        'alertas': contar(notificaciones, inicioSemana),
        'fotos': contar(evidencias, inicioSemana),
      },
      'mes': {
        'registros': contar(accesosValidos, inicioMes),
        'alertas': contar(notificaciones, inicioMes),
        'fotos': contar(evidencias, inicioMes),
      },
      'todo': {
        'registros': contar(accesosValidos, null),
        'alertas': contar(notificaciones, null),
        'fotos': contar(evidencias, null),
      },
    };
  }

  Future<void> _cargarDatosResidente() async {
    if (mounted) {
      setState(() {
        _cargando = true;
      });
    }

    try {
      final Future<List<dynamic>> futHistorial =
          ApiService.obtenerHistorial().catchError((_) => <dynamic>[]);

      JsonMap? resumenApi;
      try {
        resumenApi = await ApiService.obtenerResumen();
      } catch (e) {
        debugPrint("Endpoint /resumen no disponible, usando fallback: $e");
      }

      final historial = await futHistorial;

      JsonMap resumenFinal;
      if (resumenApi != null) {
        resumenFinal = resumenApi;
      } else {
        final notificaciones =
            await ApiService.obtenerNotificaciones().catchError((_) => <dynamic>[]);
        final evidencias =
            await ApiService.obtenerEvidencias().catchError((_) => <dynamic>[]);
        resumenFinal = _construirResumenFallback(
          historial: historial,
          notificaciones: notificaciones,
          evidencias: evidencias,
        );
      }

      if (!mounted) return;
      setState(() {
        _resumen = resumenFinal;
        _historialCasa = historial;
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

  int _obtenerConteoActual(String clave) {
    final bloque = _resumen[_periodoSeleccionado];
    if (bloque is Map) {
      final valor = bloque[clave];
      if (valor is int) return valor;
      return int.tryParse(valor?.toString() ?? '0') ?? 0;
    }
    return 0;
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

  Widget _selectorPeriodo() {
    const opciones = [
      ('hoy', 'Hoy'),
      ('semana', 'Semana'),
      ('mes', 'Mes'),
      ('todo', 'Todo'),
    ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFE2E8F0),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: opciones.map((op) {
          final clave = op.$1;
          final etiqueta = op.$2;
          final activo = _periodoSeleccionado == clave;

          return Expanded(
            child: InkWell(
              onTap: () {
                if (!activo) {
                  setState(() {
                    _periodoSeleccionado = clave;
                  });
                }
              },
              borderRadius: BorderRadius.circular(9),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: activo ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                  boxShadow: activo
                      ? const [
                          BoxShadow(
                            color: Colors.black12,
                            blurRadius: 4,
                            offset: Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  etiqueta,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: activo ? FontWeight.bold : FontWeight.w500,
                    color: activo
                        ? const Color(0xFF0F172A)
                        : Colors.grey.shade700,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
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

              // 3. Resumen exclusivo de la vivienda del residente con selector de periodo
              Text(
                "Actividad de Casa $viviendaIdActual",
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 10),
              _selectorPeriodo(),
              const SizedBox(height: 10),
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
                      valor: _obtenerConteoActual('registros').toString(),
                      color: Colors.blue.shade700,
                      onTap: () => widget.onCambiarTab?.call(3),
                    ),
                    const SizedBox(width: 8),
                    _tarjetaMetricaCasa(
                      icono: Icons.notifications_none_rounded,
                      etiqueta: "Alertas",
                      valor: _obtenerConteoActual('alertas').toString(),
                      color: Colors.amber.shade800,
                      onTap: () => widget.onCambiarTab?.call(1),
                    ),
                    const SizedBox(width: 8),
                    _tarjetaMetricaCasa(
                      icono: Icons.photo_camera_outlined,
                      etiqueta: "Fotos",
                      valor: _obtenerConteoActual('fotos').toString(),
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