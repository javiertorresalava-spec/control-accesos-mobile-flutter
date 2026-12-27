package com.controlaccesosjt.app

import android.app.ActivityOptions
import android.app.KeyguardManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.util.Log
import androidx.core.app.NotificationCompat

object TimbreAlertManager {
    private const val TAG = "TimbreDebug"
    private const val CHANNEL_ID = "canal_timbre_critico_v3"
    private const val NOTIFICATION_ID = 2026
    private const val LEGACY_FLUTTER_NOTIFICATION_ID = 999

    private var mediaPlayer: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var alertaEnCurso = false

    private fun estabaAppActivaEnPrimerPlano(context: Context): Boolean {
        val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
        val km = context.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        return MainActivity.estaEnPrimerPlano && pm.isInteractive && !km.isKeyguardLocked
    }

    fun iniciarAlertaCompleta(
        context: Context,
        tipo: String,
        titulo: String,
        mensaje: String,
        viviendaId: String
    ) {
        val ts = System.currentTimeMillis()
        // Evaluar antes de encender la pantalla para no falsificar primer plano
        val desdeSegundoPlano = !estabaAppActivaEnPrimerPlano(context)
        Log.d(
            TAG,
            "iniciarAlertaCompleta tipo=$tipo casa=$viviendaId ts=$ts desdeSegundoPlano=$desdeSegundoPlano"
        )
        encenderPantallaSiApagada(context)
        iniciarSonidoYVibracion(context)
        mostrarNotificacionBarra(context, tipo, titulo, mensaje, viviendaId, ts, desdeSegundoPlano)
        abrirActividadEncima(context, tipo, titulo, mensaje, viviendaId, ts, desdeSegundoPlano)
    }

    private fun encenderPantallaSiApagada(context: Context) {
        try {
            val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
            if (!pm.isInteractive) {
                @Suppress("DEPRECATION")
                val wakeLock = pm.newWakeLock(
                    PowerManager.SCREEN_BRIGHT_WAKE_LOCK or
                        PowerManager.ACQUIRE_CAUSES_WAKEUP or
                        PowerManager.ON_AFTER_RELEASE,
                    "ControlAccesosJT:TimbreWakeLock"
                )
                wakeLock.acquire(15000L)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error WakeLock: ${e.message}", e)
        }
    }

    fun iniciarSonidoYVibracion(context: Context) {
        if (alertaEnCurso && mediaPlayer?.isPlaying == true) return
        alertaEnCurso = true

        try {
            mediaPlayer?.release()
            val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
            mediaPlayer = MediaPlayer().apply {
                setWakeMode(context.applicationContext, PowerManager.PARTIAL_WAKE_LOCK)
                setDataSource(context.applicationContext, uri)
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                )
                isLooping = true
                prepare()
                start()
            }
            Log.d(TAG, "Audio de alerta iniciado")
        } catch (e: Exception) {
            alertaEnCurso = false
            Log.e(TAG, "Error iniciando audio: ${e.message}", e)
        }

        try {
            vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
                vm.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                context.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            }

            val patron = longArrayOf(0, 800, 500, 800, 500)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vibrator?.vibrate(VibrationEffect.createWaveform(patron, 0))
            } else {
                @Suppress("DEPRECATION")
                vibrator?.vibrate(patron, 0)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error iniciando vibración: ${e.message}", e)
        }
    }

    private fun crearIntentActividad(
        context: Context,
        tipo: String,
        titulo: String,
        mensaje: String,
        viviendaId: String,
        ts: Long,
        desdeSegundoPlano: Boolean = true
    ): Intent {
        return Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra("abrir_alerta_portero", true)
            putExtra("tipo", tipo)
            putExtra("titulo", titulo)
            putExtra("mensaje", mensaje)
            putExtra("viviendaId", viviendaId)
            putExtra("alerta_ts", ts)
            putExtra("desde_segundo_plano", desdeSegundoPlano)
        }
    }

    private fun mostrarNotificacionBarra(
        context: Context,
        tipo: String,
        titulo: String,
        mensaje: String,
        viviendaId: String,
        ts: Long,
        desdeSegundoPlano: Boolean = true
    ) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val canal = NotificationChannel(
                CHANNEL_ID,
                "Alertas Críticas de Portería",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Timbre de puerta y bloqueo de 30 segundos"
                setSound(null, null)
                enableVibration(false)
                setBypassDnd(true)
                lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
            }
            nm.createNotificationChannel(canal)
        }

        val intent = crearIntentActividad(
            context, tipo, titulo, mensaje, viviendaId, ts, desdeSegundoPlano
        )
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

        val pendingIntent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val options = ActivityOptions.makeBasic().apply {
                pendingIntentCreatorBackgroundActivityStartMode =
                    ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED
            }
            PendingIntent.getActivity(context, NOTIFICATION_ID, intent, flags, options.toBundle())
        } else {
            PendingIntent.getActivity(context, NOTIFICATION_ID, intent, flags)
        }

        val categoria = if (tipo == "timbre") {
            NotificationCompat.CATEGORY_CALL
        } else {
            NotificationCompat.CATEGORY_ALARM
        }

        val canFsi = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            nm.canUseFullScreenIntent()
        } else {
            true
        }
        Log.d(TAG, "canUseFullScreenIntent=$canFsi canDrawOverlays=${Settings.canDrawOverlays(context)}")

        val notificacion = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(titulo)
            .setContentText(mensaje)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(categoria)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setOngoing(true)
            .setContentIntent(pendingIntent)
            .setFullScreenIntent(pendingIntent, true)
            .build()

        nm.notify(NOTIFICATION_ID, notificacion)
    }

    fun abrirActividadEncima(
        context: Context,
        tipo: String,
        titulo: String,
        mensaje: String,
        viviendaId: String,
        ts: Long,
        desdeSegundoPlano: Boolean = true
    ) {
        val intent = crearIntentActividad(
            context, tipo, titulo, mensaje, viviendaId, ts, desdeSegundoPlano
        )
        try {
            // Intenta abrir siempre (cubre SYSTEM_ALERT_WINDOW y permisos OEM de Xiaomi/HyperOS)
            context.startActivity(intent)
            Log.d(TAG, "startActivity(MainActivity) ejecutado")
        } catch (e: Exception) {
            Log.e(TAG, "startActivity bloqueado por el sistema: ${e.message}", e)
        }
    }

    fun detenerAlerta(context: Context? = null) {
        alertaEnCurso = false
        try {
            mediaPlayer?.let {
                if (it.isPlaying) it.stop()
                it.release()
            }
            mediaPlayer = null

            vibrator?.cancel()
            vibrator = null

            context?.let {
                val nm = it.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                nm.cancel(NOTIFICATION_ID)
                nm.cancel(LEGACY_FLUTTER_NOTIFICATION_ID)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error deteniendo alerta: ${e.message}", e)
        }
    }
}