import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:jwt_decoder/jwt_decoder.dart';
import '../services/auth_service.dart';
import '../services/session_service.dart';
import '../main.dart';
import '../global.dart';
import '../services/api_service.dart';
import '../services/push_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  String? _proveedorEnProceso;

  Future<void> _iniciarSesionEntraID(String proveedor) async {
    if (_proveedorEnProceso != null) return;

    setState(() {
      _proveedorEnProceso = proveedor;
    });

    try {
      final token = await AuthService.login(proveedor: proveedor);

      if (token != null) {
        final decoded = JwtDecoder.decode(token);

        final correo = (decoded["email"] ??
                decoded["preferred_username"] ??
                decoded["upn"])
            ?.toString()
            .trim()
            .toLowerCase();

        final response = await http.post(
          Uri.parse("$servidorBackend/auth/login"),
          headers: {"Content-Type": "application/json"},
          body: jsonEncode({"correo": correo}),
        );

        if (response.statusCode != 200) {
          throw Exception("Error de servidor (${response.statusCode})");
        }

        final data = jsonDecode(response.body);
        final viviendaId = data["vivienda_id"];

        if (data["error"] != null || viviendaId == null) {
          throw Exception(
            "El correo '$correo' no está autorizado en ninguna vivienda. Solicita el alta al administrador.",
          );
        }

        final tokenFCM = await PushService.obtenerToken();
        if (tokenFCM != null) {
          await ApiService.registrarTokenFCM(
            viviendaId,
            tokenFCM,
          );
        }

        viviendaIdActual = viviendaId;
        usuarioActual = (data["nombre"] ??
                decoded["name"] ??
                correo ??
                "Residente Casa $viviendaId")
            .toString();

        // Guarda la sesión de forma permanente hasta que el usuario cierre sesión
        await SessionService.guardarSesion(
          viviendaId: viviendaIdActual,
          usuario: usuarioActual,
          correo: correo ?? "",
          proveedor: proveedor,
        );

        if (!mounted) return;

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => const HomeScreen(),
          ),
        );
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Inicio de sesión cancelado o sin token recibido"),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("$e".replaceFirst("Exception: ", "")),
          backgroundColor: Colors.red.shade700,
          duration: const Duration(seconds: 5),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _proveedorEnProceso = null;
        });
      }
    }
  }

  Widget _construirLogoMicrosoft() {
    return SizedBox(
      width: 20,
      height: 20,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(width: 9, height: 9, color: const Color(0xFFF25022)),
              Container(width: 9, height: 9, color: const Color(0xFF7FBA00)),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(width: 9, height: 9, color: const Color(0xFF00A4EF)),
              Container(width: 9, height: 9, color: const Color(0xFFFFB900)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _construirLogoGoogle() {
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: const Text(
        "G",
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w900,
          color: Color(0xFF4285F4),
        ),
      ),
    );
  }

  Widget _construirCaracteristica({
    required IconData icono,
    required String titulo,
    required String subtitulo,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: const Color(0xFF1E3A8A).withOpacity(0.10),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              icono,
              color: const Color(0xFF1E3A8A),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitulo,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _botonProveedor({
    required String idProveedor,
    required String texto,
    required Widget icono,
    required Color fondo,
    required Color textoColor,
    Color? bordeColor,
  }) {
    final cargandoEste = _proveedorEnProceso == idProveedor;
    final ocupado = _proveedorEnProceso != null;

    return SizedBox(
      height: 50,
      child: ElevatedButton(
        onPressed: ocupado ? null : () => _iniciarSesionEntraID(idProveedor),
        style: ElevatedButton.styleFrom(
          backgroundColor: fondo,
          foregroundColor: textoColor,
          elevation: bordeColor != null ? 0 : 2,
          side: bordeColor != null ? BorderSide(color: bordeColor) : null,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: cargandoEste
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: textoColor,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Flexible(
                    child: Text(
                      "Verificando identidad...",
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  icono,
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      texto,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF0F172A),
              Color(0xFF1E3A8A),
              Color(0xFFF1F5F9),
            ],
            stops: [0.0, 0.38, 0.38],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.12),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withOpacity(0.25),
                      width: 1.5,
                    ),
                  ),
                  child: const Icon(
                    Icons.shield_outlined,
                    size: 46,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  "Control de Accesos JT",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "Portal Inteligente para Residentes",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white.withOpacity(0.85),
                  ),
                ),
                const SizedBox(height: 22),

                Card(
                  elevation: 8,
                  shadowColor: Colors.black26,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          "Bienvenido a tu vivienda",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 18.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "Gestiona el acceso de tus visitantes y supervisa la portería de tu hogar.",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey.shade600,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Divider(),
                        const SizedBox(height: 4),

                        _construirCaracteristica(
                          icono: Icons.vpn_key_outlined,
                          titulo: "Pases Temporales con Trazabilidad",
                          subtitulo:
                              "Genera códigos de un solo uso válidos por 10 min",
                        ),
                        _construirCaracteristica(
                          icono: Icons.videocam_outlined,
                          titulo: "Videoportero y Evidencias",
                          subtitulo:
                              "Visualiza la entrada en vivo y registros fotográficos",
                        ),
                        _construirCaracteristica(
                          icono: Icons.notifications_active_outlined,
                          titulo: "Alertas Críticas en Tiempo Real",
                          subtitulo:
                              "Notificaciones inmediatas de timbre y seguridad",
                        ),

                        const SizedBox(height: 14),
                        const Divider(),
                        const SizedBox(height: 12),

                        _botonProveedor(
                          idProveedor: "microsoft",
                          texto: "Continuar con Microsoft",
                          icono: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: _construirLogoMicrosoft(),
                          ),
                          fondo: const Color(0xFF0F172A),
                          textoColor: Colors.white,
                        ),

                        const SizedBox(height: 10),

                        _botonProveedor(
                          idProveedor: "google",
                          texto: "Continuar con Google",
                          icono: _construirLogoGoogle(),
                          fondo: Colors.white,
                          textoColor: const Color(0xFF1E293B),
                          bordeColor: Colors.grey.shade300,
                        ),

                        const SizedBox(height: 10),

                        _botonProveedor(
                          idProveedor: "otro",
                          texto: "Continuar con otro correo",
                          icono: const Icon(
                            Icons.alternate_email_rounded,
                            size: 21,
                            color: Color(0xFF1E3A8A),
                          ),
                          fondo: const Color(0xFFEFF6FF),
                          textoColor: const Color(0xFF1E3A8A),
                          bordeColor: const Color(0xFFBFDBFE),
                        ),

                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey.shade200),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.admin_panel_settings_outlined,
                                size: 20,
                                color: Color(0xFF1E3A8A),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  "Por seguridad, solo pueden acceder correos previamente registrados y vinculados a una vivienda por el administrador.",
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: Colors.grey.shade700,
                                    height: 1.3,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.verified_user_outlined,
                      size: 16,
                      color: Colors.grey.shade600,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        "Identidad y MFA gestionados por Microsoft Entra ID",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}