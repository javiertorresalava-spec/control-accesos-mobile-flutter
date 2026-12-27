import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../global.dart';
import '../services/api_service.dart';

class HistorialScreen extends StatefulWidget {
  const HistorialScreen({super.key});

  @override
  State<HistorialScreen> createState() => _HistorialScreenState();
}

class _HistorialScreenState extends State<HistorialScreen> {
  List<dynamic> historial = [];

  String formatearFecha(String fechaIso) {
    final fecha = DateTime.tryParse(fechaIso.trim().replaceFirst(' ', 'T'));
    if (fecha == null) return fechaIso;
    return DateFormat('dd/MM/yyyy HH:mm').format(fecha);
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

  @override
  void initState() {
    super.initState();
    cargarHistorial();
  }

  Future<void> cargarHistorial() async {
    final datos = await ApiService.obtenerHistorial();
    final soloAccesosCorrectos = datos.where(_esAccesoValido).toList();

    if (!mounted) return;
    setState(() {
      historial = soloAccesosCorrectos;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          "Historial de Accesos",
        ),
      ),
      body: historial.isEmpty
          ? const Center(
              child: Text("Aún no hay accesos registrados."),
            )
          : ListView.builder(
              itemCount: historial.length,
              itemBuilder: (context, index) {
                final acceso = historial[index];

                return Card(
                  margin: const EdgeInsets.all(8),
                  child: ListTile(
                    leading: const Icon(
                      Icons.check_circle,
                      color: Colors.green,
                    ),
                    title: Text(
                      (acceso["usuario"] ?? "").toString(),
                    ),
                    subtitle: Text(
                      "${acceso["tipo_usuario"] ?? ""}\n🕒 ${formatearFecha((acceso["fecha"] ?? "").toString())}",
                    ),
                  ),
                );
              },
            ),
    );
  }
}