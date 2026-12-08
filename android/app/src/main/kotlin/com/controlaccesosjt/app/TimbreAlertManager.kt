package com.controlaccesosjt.app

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
import androidx.core.app.NotificationCompat

object TimbreAlertManager {
    private const val CHANNEL_ID = "canal_timbre_critico_v2"
    private const val NOTIFICATION_ID = 2026

    private var mediaPlayer: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var alertaEnCurso = false

    fun iniciarAlertaCompleta(
        context: Context,
        tipo: String,
        titulo: String,
        mensaje: String,
        viviendaId: String
    ) {
        encenderPantallaSiApagada(context)
        iniciarSonidoYVibracion(context)
        mostrarNotificacionBarra(context, tipo, titulo, mensaje, viviendaId)
        abrirActividadEncima(context, tipo, titulo, mensaje, viviendaId)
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
                wakeLock.acquire(8000L)
            }
        } catch (e: Exception) {
            e.printStackTrace()
        }
    }

    fun iniciarSonidoYVibracion(context: Context) {
        // Evita reiniciar o duplicar el audio si ya está sonando desde TimbreReceiver
        if (alertaEnCurso && mediaPlayer?.isPlaying == true) return
        alertaEnCurso = true

        // 1. Iniciar Ringtone en bucle continuo con MediaPlayer
        try {
            mediaPlayer?.release()
            val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
            mediaPlayer = MediaPlayer().apply {
                setDataSource(context.applicationContext, uri)
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                )
                isLooping = true
                prepare()
                start()
            }
        } catch (e: Exception) {
            e.printStackTrace()
        }

        // 2. Iniciar Vibración continua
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
            e.printStackTrace()
        }
    }

    private fun crearIntentActividad(
        context: Context,
        tipo: String,
        titulo: String,
        mensaje: String,
        viviendaId: String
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
        }
    }

    private fun mostrarNotificacionBarra(
        context: Context,
        tipo: String,
        titulo: String,
        mensaje: String,
        viviendaId: String
    ) {
        val notificationManager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val canal = NotificationChannel(
                CHANNEL_ID,
                "Timbre de Portería",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Alertas inmediatas de llamada en puerta"
                setSound(null, null)
                enableVibration(false)
                lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
            }
            notificationManager.createNotificationChannel(canal)
        }

        val intent = crearIntentActividad(context, tipo, titulo, mensaje, viviendaId)
        val pendingIntent = PendingIntent.getActivity(
            context,
            NOTIFICATION_ID,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notificacion = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(titulo)
            .setContentText(mensaje)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_CALL)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setOngoing(true)
            .setContentIntent(pendingIntent)
            .setFullScreenIntent(pendingIntent, true)
            .build()

        notificationManager.notify(NOTIFICATION_ID, notificacion)
    }

    fun abrirActividadEncima(
        context: Context,
        tipo: String,
        titulo: String,
        mensaje: String,
        viviendaId: String
    ) {
        val intent = crearIntentActividad(context, tipo, titulo, mensaje, viviendaId)

        // Con SYSTEM_ALERT_WINDOW activo, startActivity tiene exención BAL en Android 14/15
        if (Settings.canDrawOverlays(context)) {
            try {
                context.startActivity(intent)
            } catch (e: Exception) {
                e.printStackTrace()
            }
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
            }
        } catch (e: Exception) {
            e.printStackTrace()
        }
    }
}