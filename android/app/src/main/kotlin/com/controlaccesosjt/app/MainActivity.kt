package com.controlaccesosjt.app

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.controlaccesosjt.app/ringtone"
    private var methodChannel: MethodChannel? = null
    private var alertaPendiente: Map<String, String>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        habilitarPantallaBloqueada()

        // Si falta el permiso "Aparecer encima" en Samsung, lleva directo a activarlo
        if (!Settings.canDrawOverlays(this)) {
            val intent = Intent(
                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                Uri.parse("package:$packageName")
            )
            startActivity(intent)
        }

        capturarIntentAlerta(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)

        methodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "iniciarTimbre" -> {
                    TimbreAlertManager.iniciarSonidoYVibracion(this)
                    result.success(true)
                }
                "detenerTimbre" -> {
                    TimbreAlertManager.detenerAlerta(this)
                    alertaPendiente = null
                    result.success(true)
                }
                "getAlertaPendiente" -> {
                    val pendiente = alertaPendiente
                    alertaPendiente = null
                    result.success(pendiente)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        habilitarPantallaBloqueada()
        setIntent(intent)
        capturarIntentAlerta(intent)
    }

    private fun habilitarPantallaBloqueada() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                        WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                        WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
            )
        }
    }

    private fun capturarIntentAlerta(intent: Intent?) {
        if (intent?.getBooleanExtra("abrir_alerta_portero", false) == true) {
            val datos = mapOf(
                "tipo" to (intent.getStringExtra("tipo") ?: "timbre"),
                "titulo" to (intent.getStringExtra("titulo") ?: "Timbre de Portería"),
                "mensaje" to (intent.getStringExtra("mensaje") ?: "Alguien está llamando a la puerta"),
                "viviendaId" to (intent.getStringExtra("viviendaId") ?: "2")
            )
            alertaPendiente = datos
            methodChannel?.invokeMethod("abrirAlertaPortero", datos)
        }
    }
}