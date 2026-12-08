import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'package:intl/intl.dart';

class HistorialScreen extends StatefulWidget {

  const HistorialScreen({super.key});

  @override
  State<HistorialScreen> createState() =>
      _HistorialScreenState();

}

class _HistorialScreenState
    extends State<HistorialScreen> {

  List<dynamic> historial = [];

  String formatearFecha(
  String fechaIso,
  ) {

    final fecha =
        DateTime.parse(
      fechaIso,
    );

    return DateFormat(
      'dd/MM/yyyy HH:mm',
    ).format(
      fecha,
    );
  }

  @override
  void initState() {

    super.initState();

    cargarHistorial();

  }

  Future<void> cargarHistorial() async {

    final datos =
        await ApiService.obtenerHistorial();

    setState(() {

      historial = datos;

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

      body: ListView.builder(

        itemCount: historial.length,

        itemBuilder: (context, index) {

          final acceso =
              historial[index];

          return Card(

            margin:
                const EdgeInsets.all(8),

            child: ListTile(

              leading: Icon(

                acceso["acceso"]
                    ? Icons.check_circle
                    : Icons.cancel,

                color:
                    acceso["acceso"]
                    ? Colors.green
                    : Colors.red,

              ),
              title: Text(
                acceso["usuario"],
              ),
              subtitle: Text(
                "${acceso["tipo_usuario"]}\n🕒 ${formatearFecha(acceso["fecha"])}"
              ),
            ),
          );
        },
      ),
    );
  }
}