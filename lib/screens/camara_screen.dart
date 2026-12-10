import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../global.dart';
import '../services/api_service.dart';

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
  bool _enviandoAudio = false;
  String? _errorMensaje;

  @override
  void initState() {
    super.initState();
    _iniciarStream();
  }

  Future<void> _enviarMensajeVoz(String clave, String etiqueta) async {
    if (_enviandoAudio) return;

    setState(() => _enviandoAudio = true);
    final ok = await ApiService.emitirAudioPortero(clave);

    if (!mounted) return;
    setState(() => _enviandoAudio = false);

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          backgroundColor:
              ok ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
          content: Text(
            ok
                ? '🔊 Emitido: "$etiqueta"'
                : '⚠️ No se pudo conectar con el parlante del portero',
          ),
        ),
      );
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
      body: Column(
        children: [
          Expanded(
            child: Center(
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
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 24),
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
          ),
          SafeArea(
            top: false,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              decoration: const BoxDecoration(
                color: Color(0xFF0F172A),
                border: Border(
                  top: BorderSide(color: Colors.white12),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.record_voice_over,
                        color: Color(0xFF60A5FA),
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Mensajes de voz en portería',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      if (_enviandoAudio)
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF60A5FA),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: _enviandoAudio
                        ? null
                        : () => _enviarMensajeVoz(
                              'acomodar_camara',
                              'Párese bien frente a la cámara',
                            ),
                    icon: const Icon(Icons.center_focus_strong, size: 20),
                    label: const Text(
                      'Párese bien frente a la cámara',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _enviandoAudio
                              ? null
                              : () => _enviarMensajeVoz(
                                    'un_momento',
                                    'Un momento por favor',
                                  ),
                          icon: const Icon(Icons.access_time, size: 18),
                          label: const Text('Un momento'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white24),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _enviandoAudio
                              ? null
                              : () => _enviarMensajeVoz(
                                    'no_autorizado',
                                    'No autorizado',
                                  ),
                          icon: const Icon(
                            Icons.block,
                            size: 18,
                            color: Color(0xFFF87171),
                          ),
                          label: const Text(
                            'No autorizado',
                            style: TextStyle(color: Color(0xFFF87171)),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Color(0xFF7F1D1D)),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}