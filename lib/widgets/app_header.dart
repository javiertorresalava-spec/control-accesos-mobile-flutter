import 'package:flutter/material.dart';

class AppHeader extends StatelessWidget {

  final String titulo;

  const AppHeader({
    super.key,
    required this.titulo,
  });

  @override
  Widget build(BuildContext context) {

    return Padding(

      padding:
          const EdgeInsets.all(20),

      child: Column(

        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [

          Text(

            titulo,

            style:
                const TextStyle(

              fontSize: 28,

              fontWeight:
                  FontWeight.bold,

            ),

          ),

          const SizedBox(height: 5),

          const Text(
            "Sistema Inteligente de Control de Accesos",
          ),

        ],

      ),

    );

  }

}