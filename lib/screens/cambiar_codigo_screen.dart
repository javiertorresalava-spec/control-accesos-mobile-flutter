import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../services/auth_service.dart';
import '../global.dart';

class CambiarCodigoScreen extends StatefulWidget {
  const CambiarCodigoScreen({
    super.key,
  });

  @override
  State<CambiarCodigoScreen> createState() =>
      _CambiarCodigoScreenState();
}

class _CambiarCodigoScreenState
    extends State<CambiarCodigoScreen> {

  final codigoController =
      TextEditingController();

  bool mfaValidado = false;

  Future<void> verificarIdentidad() async {

    final token =
        await AuthService.login();

    if (token != null) {

      setState(() {
        mfaValidado = true;
      });

      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            "Identidad verificada correctamente",
          ),
        ),
      );
    }
  }

  Future<void> cambiarCodigo() async {

    await http.post(
      Uri.parse(
        "$servidorBackend/usuario/cambiar-codigo",
      ),

      body: {
        "vivienda_id": "1",
        "nuevo_codigo":
            codigoController.text,
      },
    );

    ScaffoldMessenger.of(context)
        .showSnackBar(
      const SnackBar(
        content: Text(
          "Código actualizado",
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {

    return Scaffold(

      appBar: AppBar(
        title: const Text(
          "Cambiar código permanente",
        ),
      ),

      body: Padding(
        padding:
            const EdgeInsets.all(20),

        child: Column(
          children: [

            TextField(

              controller:
                  codigoController,

              decoration:
                  const InputDecoration(
                labelText:
                    "Nuevo código",
              ),
            ),

            const SizedBox(
              height: 20,
            ),

            ElevatedButton(
              onPressed:
                  verificarIdentidad,

              child: const Text(
                "Verificar identidad (MFA)",
              ),
            ),

            const SizedBox(
              height: 20,
            ),

            ElevatedButton(

              onPressed:
                  mfaValidado
                      ? cambiarCodigo
                      : null,

              child: const Text(
                "Guardar nuevo código",
              ),
            ),
          ],
        ),
      ),
    );
  }
}