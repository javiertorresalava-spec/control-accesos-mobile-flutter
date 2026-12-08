import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';

class SesionUsuario {
  final int viviendaId;
  final String usuario;
  final String correo;
  final String proveedor;

  SesionUsuario({
    required this.viviendaId,
    required this.usuario,
    required this.correo,
    required this.proveedor,
  });

  Map<String, dynamic> toJson() => {
        'vivienda_id': viviendaId,
        'usuario': usuario,
        'correo': correo,
        'proveedor': proveedor,
      };

  factory SesionUsuario.fromJson(Map<String, dynamic> json) {
    return SesionUsuario(
      viviendaId: (json['vivienda_id'] is int)
          ? json['vivienda_id']
          : int.tryParse(json['vivienda_id']?.toString() ?? '0') ?? 0,
      usuario: (json['usuario'] ?? '').toString(),
      correo: (json['correo'] ?? '').toString(),
      proveedor: (json['proveedor'] ?? '').toString(),
    );
  }
}

class SessionService {
  static File _obtenerArchivoSesion() {
    try {
      final dirAndroid =
          Directory('/data/user/0/com.controlaccesosjt.app/files');
      if (!dirAndroid.existsSync()) {
        dirAndroid.createSync(recursive: true);
      }
      return File('${dirAndroid.path}/sesion_residente.json');
    } catch (_) {
      return File('${Directory.systemTemp.path}/sesion_residente.json');
    }
  }

  static Future<void> guardarSesion({
    required int viviendaId,
    required String usuario,
    required String correo,
    required String proveedor,
  }) async {
    try {
      final archivo = _obtenerArchivoSesion();
      final sesion = SesionUsuario(
        viviendaId: viviendaId,
        usuario: usuario,
        correo: correo,
        proveedor: proveedor,
      );
      await archivo.writeAsString(jsonEncode(sesion.toJson()), flush: true);
    } catch (e) {
      debugPrint("Error guardando sesión local: $e");
    }
  }

  static Future<SesionUsuario?> cargarSesion() async {
    try {
      final archivo = _obtenerArchivoSesion();
      if (!await archivo.exists()) return null;

      final contenido = await archivo.readAsString();
      if (contenido.trim().isEmpty) return null;

      final data = jsonDecode(contenido) as Map<String, dynamic>;
      final sesion = SesionUsuario.fromJson(data);
      if (sesion.viviendaId <= 0) return null;

      return sesion;
    } catch (e) {
      debugPrint("Error cargando sesión local: $e");
      return null;
    }
  }

  static Future<void> cerrarSesion() async {
    try {
      final archivo = _obtenerArchivoSesion();
      if (await archivo.exists()) {
        await archivo.delete();
      }
    } catch (e) {
      debugPrint("Error eliminando sesión local: $e");
    }
  }
}