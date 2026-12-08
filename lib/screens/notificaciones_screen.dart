import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'dart:async';
import 'package:intl/intl.dart';

class NotificacionesScreen extends StatefulWidget {

  const NotificacionesScreen({super.key});

  @override
  State<NotificacionesScreen> createState() =>
      _NotificacionesScreenState();
}

class _NotificacionesScreenState
    extends State<NotificacionesScreen> {

  List<dynamic> notificaciones = [];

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

  int cantidadAnterior = 0;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    cargarNotificaciones();

    timer = Timer.periodic(
      const Duration(seconds: 3),
      (timer) {
          cargarNotificaciones();
      },
    );
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> cargarNotificaciones() async {
    final datos =
        await ApiService.obtenerNotificaciones();
    if (
        mounted &&
        cantidadAnterior > 0 &&
        datos.length >
        cantidadAnterior
    ) {

      final nuevaNotificacion =
          datos.first["mensaje"];

      ScaffoldMessenger.of(context)
          .showSnackBar(

        SnackBar(
          content:
            Text(nuevaNotificacion),

          duration:
              const Duration(
            seconds: 3,
          ),
        ),
      );
    }

    cantidadAnterior =
        datos.length;
    if (mounted) {
        setState(() {
          notificaciones = datos;
        });
    }
  }

  @override
  Widget build(BuildContext context) {

    return Scaffold(

      appBar: AppBar(
        title: const Text(
          "Notificaciones"
        ),
      ),

      body: ListView.builder(

        itemCount: notificaciones.length,

        itemBuilder: (context, index) {

          final n =
              notificaciones[index];

          return Card(

            margin: const EdgeInsets.all(10),

            child: ListTile(

              leading: CircleAvatar(
                backgroundColor:
                  Colors.orange.shade100,
  
                child: const Icon(
                  Icons.notifications,
                  color: Colors.orange,
                ),
              ),

              title: Text(
                n["mensaje"]
              ),

              subtitle: Text(
                "🕒 ${formatearFecha(n["fecha"])}",
              ),

            ),

          );

        },

      ),

    );

  }

}