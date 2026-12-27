package com.controlaccesosjt.app

import android.app.KeyguardManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        @Volatile
        var estaEnPrimerPlano: Boolean = false
    }

    private val CHANNEL = "com.controlaccesosjt.app/ringtone"
    private var methodChannel: MethodChannel? = null
    private var alertaPendiente: Map<String, String>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        deshabilitarPantallaBloqueada()
        capturarIntentAlerta(intent)
    }

    override fun onResume() {
        super.onResume()
        estaEnPrimerPlano = true
    }

    override fun onPause() {
        estaEnPrimerPlano = false
        super.onPause()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)

        methodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "iniciarTimbre" -> {
                    habilitarPantallaBloqueada()
                    TimbreAlertManager.iniciarSonidoYVibracion(this)
                    result.success(true)
                }
                "detenerTimbre" -> {
                    window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    TimbreAlertManager.detenerAlerta(this)
                    alertaPendiente = null
                    result.success(true)
                }
                "enviarAlFondo" -> {
                    deshabilitarPantallaBloqueada()
                    moveTaskToBack(true)
                    result.success(true)
                }
                "prepararMenuPrincipal" -> {
                    val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
                    deshabilitarPantallaBloqueada()
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && km.isKeyguardLocked) {
                        km.requestDismissKeyguard(this, null)
                    }
                    result.success(true)
                }
                "getAlertaPendiente" -> {
                    val pendiente = alertaPendiente
                    alertaPendiente = null
                    result.success(pendiente)
                }
                "solicitarPermisoSobreApps" -> {
                    if (!Settings.canDrawOverlays(this)) {
                        val intentPermiso = Intent(
                            Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                            Uri.parse("package:$packageName")
                        )
                        startActivity(intentPermiso)
                        result.success(false)
                    } else {
                        result.success(true)
                    }
                }
                "solicitarPermisoPantallaCompleta" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                        val nm = getSystemService(NotificationManager::class.java)
                        if (!nm.canUseFullScreenIntent()) {
                            val intentFsi = Intent(
                                Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT,
                                Uri.parse("package:$packageName")
                            )
                            startActivity(intentFsi)
                            result.success(false)
                        } else {
                            result.success(true)
                        }
                    } else {
                        result.success(true)
                    }
                }
                "abrirPermisosMiui" -> {
                    try {
                        val intentMiui = Intent("miui.intent.action.APP_PERM_EDITOR").apply {
                            setClassName(
                                "com.miui.securitycenter",
                                "com.miui.permcenter.permissions.PermissionsEditorActivity"
                            )
                            putExtra("extra_pkgname", packageName)
                        }
                        startActivity(intentMiui)
                    } catch (_: Exception) {
                        val fallback = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                            data = Uri.parse("package:$packageName")
                        }
                        startActivity(fallback)
                    }
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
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
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            )
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }

    private fun deshabilitarPantallaBloqueada() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(false)
            setTurnScreenOn(false)
        }
        @Suppress("DEPRECATION")
        window.clearFlags(
            WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
        )
    }

    private fun capturarIntentAlerta(intent: Intent?) {
        if (intent?.getBooleanExtra("abrir_alerta_portero", false) != true) return

        val ts = intent.getLongExtra("alerta_ts", 0L)
        val esReciente = ts == 0L || (System.currentTimeMillis() - ts) <= 45_000L

        val tipo = intent.getStringExtra("tipo") ?: "timbre"
        val viviendaId = intent.getStringExtra("viviendaId") ?: "0"
        val titulo = intent.getStringExtra("titulo") ?: "Alerta de Portero"
        val mensaje = intent.getStringExtra("mensaje") ?: ""
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        val desdeSegundoPlano = intent.getBooleanExtra(
            "desde_segundo_plano",
            !(estaEnPrimerPlano && pm.isInteractive && !km.isKeyguardLocked)
        )

        // Limpiar extras de inmediato para que no se reabra al volver a la app
        intent.removeExtra("abrir_alerta_portero")
        intent.removeExtra("tipo")
        intent.removeExtra("titulo")
        intent.removeExtra("mensaje")
        intent.removeExtra("viviendaId")
        intent.removeExtra("alerta_ts")
        intent.removeExtra("desde_segundo_plano")

        if (!esReciente) {
            Log.d("TimbreDebug", "Intent de alerta descartado por antiguo (ts=$ts)")
            return
        }

        habilitarPantallaBloqueada()

        val datos = mapOf(
            "tipo" to tipo,
            "titulo" to titulo,
            "mensaje" to mensaje,
            "viviendaId" to viviendaId,
            "timestamp" to ts.toString(),
            "desdeSegundoPlano" to desdeSegundoPlano.toString()
        )
        alertaPendiente = datos
        methodChannel?.invokeMethod("abrirAlertaPortero", datos)
    }
}