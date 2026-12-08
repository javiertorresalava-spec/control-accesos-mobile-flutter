import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../global.dart';

class CamaraScreen extends StatefulWidget {
  const CamaraScreen({super.key});

  @override
  State<CamaraScreen> createState() => _CamaraScreenState();
}

class _CamaraScreenState extends State<CamaraScreen> {
  http.Client? _client;
  StreamSubscription<List<int>>? _subscription;
  Uint8List? _frameActual;
  bool _conectando = true;
  String? _errorMensaje;

  @override
  void initState() {
    super.initState();
    _iniciarStream();
  }

  Future<void> _iniciarStream() async {
    _detenerStream();

    if (!mounted) return;
    setState(() {
      _conectando = true;
      _errorMensaje = null;
    });

    final client = http.Client();
    _client = client;

    try {
      final request = http.Request(
        'GET',
        Uri.parse('$servidorCamara/video_feed'),
      );
      final response = await client.send(request).timeout(
            const Duration(seconds: 6),
          );

      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }

      final List<int> buffer = [];

      _subscription = response.stream.listen(
        (chunk) {
          buffer.addAll(chunk);

          if (buffer.length > 500000) {
            buffer.clear();
            return;
          }

          Uint8List? frameMasReciente;

          while (true) {
            int inicio = -1;
            for (int i = 0; i < buffer.length - 1; i++) {
              if (buffer[i] == 0xFF && buffer[i + 1] == 0xD8) {
                inicio = i;
                break;
              }
            }

            if (inicio == -1) {
              buffer.clear();
              break;
            }

            if (inicio > 0) {
              buffer.removeRange(0, inicio);
            }

            int fin = -1;
            for (int i = 2; i < buffer.length - 1; i++) {
              if (buffer[i] == 0xFF && buffer[i + 1] == 0xD9) {
                fin = i;
                break;
              }
            }

            if (fin == -1) {
              break;
            }

            // Extrae el JPEG completo y continúa por si llegó otro más reciente en el mismo paquete
            frameMasReciente = Uint8List.fromList(
              buffer.sublist(0, fin + 2),
            );
            buffer.removeRange(0, fin + 2);
          }

          if (frameMasReciente != null && mounted) {
            setState(() {
              _frameActual = frameMasReciente;
              _conectando = false;
            });
          }
        },
        onError: (error) {
          if (mounted) {
            setState(() {
              _conectando = false;
              _errorMensaje = 'Se perdió la conexión con la cámara';
            });
          }
        },
        onDone: () {
          if (mounted) {
            setState(() {
              _conectando = false;
              _errorMensaje = 'Transmisión finalizada';
            });
          }
        },
        cancelOnError: true,
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _conectando = false;
          _errorMensaje = 'No se pudo conectar a la cámara ($e)';
        });
      }
    }
  }

  void _detenerStream() {
    _subscription?.cancel();
    _subscription = null;
    _client?.close();
    _client = null;
  }

  @override
  void dispose() {
    _detenerStream();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Cámara en Vivo'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Reconectar cámara',
            onPressed: _iniciarStream,
          ),
        ],
      ),
      body: Center(
        child: _frameActual != null
            ? InteractiveViewer(
                minScale: 1.0,
                maxScale: 5.0,
                child: Image.memory(
                  _frameActual!,
                  gaplessPlayback: true,
                  fit: BoxFit.contain,
                  width: double.infinity,
                  height: double.infinity,
                ),
              )
            : _conectando
                ? const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: Colors.white),
                      SizedBox(height: 12),
                      Text(
                        'Conectando con cámara en vivo...',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ],
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.videocam_off,
                        color: Colors.redAccent,
                        size: 48,
                      ),
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Text(
                          _errorMensaje ?? 'Sin señal de video',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: _iniciarStream,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Reintentar'),
                      ),
                    ],
                  ),
      ),
    );
  }
}