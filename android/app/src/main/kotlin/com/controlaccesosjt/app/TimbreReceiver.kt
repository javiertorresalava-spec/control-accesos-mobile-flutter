package com.controlaccesosjt.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class TimbreReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != "com.google.android.c2dm.intent.RECEIVE") return

        val extras = intent.extras ?: return
        val tipo = extras.getString("tipo") ?: return

        if (tipo == "timbre" || tipo == "bloqueo") {
            val defaultVivienda = if (tipo == "bloqueo") "0" else "2"
            val viviendaId = extras.getString("viviendaId")
                ?: extras.getString("vivienda_id")
                ?: extras.getString("vivienda")
                ?: defaultVivienda

            val defaultTitulo = if (tipo == "bloqueo") {
                "🚨 Alerta de Seguridad: Sistema Bloqueado"
            } else {
                "Timbre - Casa $viviendaId"
            }

            val defaultMensaje = if (tipo == "bloqueo") {
                "Sistema bloqueado por 30 segundos debido a 3 intentos fallidos"
            } else {
                "Alguien está llamando a la puerta de Casa $viviendaId"
            }

            val titulo = extras.getString("titulo")
                ?: extras.getString("title")
                ?: defaultTitulo

            val mensaje = extras.getString("cuerpo")
                ?: extras.getString("mensaje")
                ?: extras.getString("body")
                ?: defaultMensaje

            TimbreAlertManager.iniciarAlertaCompleta(
                context = context.applicationContext,
                tipo = tipo,
                titulo = titulo,
                mensaje = mensaje,
                viviendaId = viviendaId
            )
        }
    }
}