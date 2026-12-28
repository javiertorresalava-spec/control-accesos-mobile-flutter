import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../global.dart';

typedef JsonMap = Map<String, dynamic>;

class ApiService {
  static String get baseUrl => servidorBackend;

  static Future<JsonMap> obtenerDashboard() async {
    final response = await http.get(
      Uri.parse(
        '$baseUrl/dashboard',
      ),
    );

    return jsonDecode(response.body);
  }

  static Future<JsonMap> obtenerResumen() async {
    final response = await http
        .get(
          Uri.parse(
            '$baseUrl/resumen?vivienda_id=$viviendaIdActual',
          ),
        )
        .timeout(const Duration(seconds: 6));

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as JsonMap;
    }

    throw Exception('Error ${response.statusCode}: ${response.body}');
  }

  static Future<List<dynamic>> obtenerNotificaciones() async {
    final response = await http.get(
      Uri.parse(
        '$baseUrl/notificaciones'
        '?vivienda_id=$viviendaIdActual',
      ),
    );

    return jsonDecode(response.body);
  }

  static Future<List<dynamic>> obtenerHistorial() async {
    final response = await http.get(
      Uri.parse(
        '$baseUrl/historial'
        '?vivienda_id=$viviendaIdActual',
      ),
    );

    return jsonDecode(response.body);
  }

  static Future<JsonMap> generarCodigo(
    int viviendaId,
  ) async {
    final response = await http.post(
      Uri.parse(
        '$baseUrl/codigo/generar?vivienda_id=$viviendaId',
      ),
    );

    return jsonDecode(
      response.body,
    );
  }

  static Future<JsonMap> registrarVisitante({
    required String nombre,
    required int viviendaId,
    required String autorizadoPor,
  }) async {
    final uriQuery = Uri.parse('$baseUrl/visitante/registrar').replace(
      queryParameters: {
        'nombre': nombre,
        'vivienda_id': viviendaId.toString(),
        'autorizado_por': autorizadoPor,
      },
    );

    var response = await http.post(uriQuery);

    if (response.statusCode == 422) {
      response = await http.post(
        Uri.parse('$baseUrl/visitante/registrar'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'nombre': nombre,
          'vivienda_id': viviendaId,
          'autorizado_por': autorizadoPor,
        }),
      );
    }

    if (response.statusCode == 200 || response.statusCode == 201) {
      final dataVisitante = jsonDecode(response.body) as JsonMap;

      // Si /visitante/registrar solo inserta en 'visitantes' sin devolver código,
      // se invoca inmediatamente /codigo/generar para emitir el OTP de 10 minutos
      if (dataVisitante['codigo'] == null ||
          dataVisitante['codigo'].toString().isEmpty) {
        final dataCodigo = await generarCodigo(viviendaId);
        return {
          ...dataVisitante,
          ...dataCodigo,
        };
      }

      return dataVisitante;
    } else {
      throw Exception(
        'Error ${response.statusCode}: ${response.body}',
      );
    }
  }

  static Future<List<dynamic>> obtenerEvidencias() async {
    final response = await http.get(
      Uri.parse(
        '$baseUrl/evidencias'
        '?vivienda_id=$viviendaIdActual',
      ),
    );
    return jsonDecode(
      response.body,
    );
  }

  static Future<JsonMap> cambiarCodigoPermanente(
    int viviendaId,
    String nuevoCodigo,
  ) async {
    final response = await http.post(
      Uri.parse(
        '$baseUrl/usuario/cambiar-codigo'
        '?vivienda_id=$viviendaId'
        '&nuevo_codigo=$nuevoCodigo',
      ),
    );

    return jsonDecode(response.body);
  }

  static Future<bool> registrarTokenFCM(
    int viviendaId,
    String token,
  ) async {
    try {
      final uri = Uri.parse('$baseUrl/fcm/registrar').replace(
        queryParameters: {
          'vivienda_id': viviendaId.toString(),
          'token': token,
        },
      );
      final response = await http
          .post(uri)
          .timeout(const Duration(seconds: 6));

      if (response.statusCode == 200 || response.statusCode == 201) {
        return true;
      }
      debugPrint(
        'Error registrando token FCM (${response.statusCode}): ${response.body}',
      );
      return false;
    } catch (e) {
      debugPrint('Excepción registrando token FCM: $e');
      return false;
    }
  }

  static Future<bool> emitirAudioPortero(String claveMensaje) async {
    try {
      final uri = Uri.parse('$baseUrl/portero/audio').replace(
        queryParameters: {'mensaje': claveMensaje},
      );
      final response = await http
          .post(uri)
          .timeout(const Duration(seconds: 4));
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Error enviando audio al portero: $e');
      return false;
    }
  }
}