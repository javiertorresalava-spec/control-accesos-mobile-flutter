import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../global.dart';
import 'package:share_plus/share_plus.dart';
import 'package:intl/intl.dart';

class CodigoScreen extends StatefulWidget {
  const CodigoScreen({super.key});

  @override
  State<CodigoScreen> createState() => _CodigoScreenState();
}

class _CodigoScreenState extends State<CodigoScreen> {
  final nombreVisitanteController = TextEditingController();
  final codigoPermanenteController = TextEditingController();

  String codigo = "";
  String expiracion = "";
  String visitanteRegistrado = "";
  bool cargandoCodigo = false;
  bool identidadVerificada = false;

  final List<String> sugerenciasVisitante = [
    "Familiar",
    "Delivery",
    "Técnico",
    "Amigo",
  ];

  String get _residenteAutoriza {
    if (usuarioActual.trim().isNotEmpty) {
      return usuarioActual.trim();
    }
    return "Residente Casa $viviendaIdActual";
  }

  String formatearFecha(String fechaIso) {
    if (fechaIso.isEmpty) return "--/--/---- --:--";
    final fecha = DateTime.tryParse(fechaIso.replaceFirst(' ', 'T'));
    if (fecha == null) return fechaIso;
    return DateFormat('dd/MM/yyyy HH:mm').format(fecha);
  }

  @override
  void dispose() {
    nombreVisitanteController.dispose();
    codigoPermanenteController.dispose();
    super.dispose();
  }

  void compartirCodigo() {
    Share.share(
      '''
Hola $visitanteRegistrado!! Bienvenido a Control de Accesos JT 🏠

Su código de acceso temporal para Casa $viviendaIdActual es:
🔑 $codigo
⏰ Expira: ${formatearFecha(expiracion)}
⚠️ Recordatorio: Este código es de un solo uso y expira en 10 minutos.

Por favor no comparta este código con terceros.
''',
    );
  }

  Future<void> generarCodigoConTrazabilidad() async {
    final nombre = nombreVisitanteController.text.trim();

    if (nombre.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Por favor ingrese el nombre del visitante"),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() {
      cargandoCodigo = true;
    });

    try {
      final resultado = await ApiService.registrarVisitante(
        nombre: nombre,
        viviendaId: viviendaIdActual,
        autorizadoPor: _residenteAutoriza,
      );

      if (!mounted) return;

      setState(() {
        codigo = (resultado["codigo"] ?? "").toString();
        expiracion = (resultado["expira"] ??
                resultado["fecha_expiracion"] ??
                "")
            .toString();
        visitanteRegistrado = nombre;
      });

      nombreVisitanteController.clear();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Visitante '$visitanteRegistrado' registrado con éxito"),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("No se pudo generar el código: $e"),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          cargandoCodigo = false;
        });
      }
    }
  }

  Future<void> verificarIdentidad() async {
    final token = await AuthService.login();

    if (token != null && mounted) {
      setState(() {
        identidadVerificada = true;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("MFA verificado correctamente"),
        ),
      );
    }
  }

  Future<void> cambiarCodigoPermanente() async {
    final respuesta = await ApiService.cambiarCodigoPermanente(
      viviendaIdActual,
      codigoPermanenteController.text,
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(respuesta["mensaje"] ?? "Código actualizado"),
      ),
    );

    setState(() {
      identidadVerificada = false;
    });

    codigoPermanenteController.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Acceso Visitantes • Casa $viviendaIdActual"),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(
                Icons.vpn_key_rounded,
                size: 72,
                color: Colors.orange,
              ),
              const SizedBox(height: 12),
              const Text(
                "Autorizar Nuevo Visitante",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                "Autorizado por: $_residenteAutoriza",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade700,
                ),
              ),
              const SizedBox(height: 18),

              // Campo obligatorio para identificar al visitante
              TextField(
                controller: nombreVisitanteController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: "Nombre del visitante",
                  hintText: "Ej. Carlos Pérez / Pedido Rappi",
                  prefixIcon: Icon(Icons.person_outline),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),

              // Etiquetas rápidas para agilizar el registro
              Wrap(
                spacing: 8,
                children: sugerenciasVisitante.map((tipo) {
                  return ActionChip(
                    label: Text(tipo),
                    onPressed: () {
                      nombreVisitanteController.text = tipo;
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              SizedBox(
                height: 48,
                child: ElevatedButton.icon(
                  onPressed:
                      cargandoCodigo ? null : generarCodigoConTrazabilidad,
                  icon: cargandoCodigo
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.qr_code_2),
                  label: Text(
                    cargandoCodigo
                        ? "Registrando visita..."
                        : "Registrar Visitante y Generar Código",
                  ),
                ),
              ),
              const SizedBox(height: 24),

              if (codigo.isNotEmpty)
                Card(
                  elevation: 5,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Text(
                          "Pase para: $visitanteRegistrado",
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          codigo,
                          style: const TextStyle(
                            fontSize: 40,
                            fontWeight: FontWeight.bold,
                            color: Colors.blue,
                            letterSpacing: 4,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          "Expira: ${formatearFecha(expiracion)}",
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          "⚠️ Válido por 10 minutos (un solo uso)",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.red,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 14),
                        ElevatedButton.icon(
                          onPressed: compartirCodigo,
                          icon: const Icon(Icons.share),
                          label: const Text("Compartir por WhatsApp"),
                        ),
                      ],
                    ),
                  ),
                ),

              const SizedBox(height: 36),
              const Divider(),
              const SizedBox(height: 16),

              const Text(
                "Código Permanente",
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: codigoPermanenteController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: "Nuevo código permanente",
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: verificarIdentidad,
                child: const Text("Verificar identidad (MFA)"),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed:
                    identidadVerificada ? cambiarCodigoPermanente : null,
                child: const Text("Guardar código permanente"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}