import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'package:intl/intl.dart';

class EvidenciasScreen extends StatefulWidget {

  const EvidenciasScreen({super.key});

  @override
  State<EvidenciasScreen> createState() =>
      _EvidenciasScreenState();

}

class _EvidenciasScreenState
    extends State<EvidenciasScreen> {

  List<dynamic> evidencias = [];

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

    cargarEvidencias();

  }

  Future<void> cargarEvidencias() async {

    final datos =
        await ApiService.obtenerEvidencias();

    setState(() {

      evidencias = datos;

    });

  }

  @override
  Widget build(BuildContext context) {

    return Scaffold(

      appBar: AppBar(
        title:
            const Text("Evidencias"),
      ),

      body: ListView.builder(

        itemCount: evidencias.length,

        itemBuilder:
            (context, index) {

          final evidencia =
              evidencias[index];

          return Card(

            margin:
                const EdgeInsets.all(12),

            elevation: 5,

            child: Column(

              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [

                GestureDetector(
                  onTap: () {
                    showDialog(
                      context: context,
                      builder: (_) {
                        return Dialog(
                          child: Image.network(
                            evidencia["foto"],
                            fit: BoxFit.contain,
                          ),
                        );
                      },
                    );
                  },

                  child: Image.network(
                    evidencia["foto"],
                    width: double.infinity,
                    height: 220,
                    fit: BoxFit.cover,
                  ),
                ),

                Padding(

                  padding:
                      const EdgeInsets.all(12),

                  child: Column(

                    crossAxisAlignment:
                        CrossAxisAlignment.start,

                    children: [

                      Text(

                        evidencia["usuario"],

                        style:
                            const TextStyle(

                          fontSize: 18,

                          fontWeight:
                              FontWeight.bold,

                        ),

                      ),

                      const SizedBox(
                        height: 5,
                      ),

                      Text(
                        "🕒 ${formatearFecha(evidencia["fecha"])}",
                      ),

                    ],

                  ),

                ),

              ],

            ),

          );

        },

      ),

    );

  }

}