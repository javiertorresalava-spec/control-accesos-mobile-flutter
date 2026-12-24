package com.controlaccesosjt.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

class TimbreReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != "com.google.android.c2dm.intent.RECEIVE") return

        val extras = intent.extras ?: return
        val tipo = extras.getString("tipo") ?: return
        Log.d("TimbreDebug", "FCM recibido en TimbreReceiver tipo=$tipo")

        if (tipo == "timbre" || tipo == "bloqueo" || tipo == "bloqueo_casa") {
            val viviendaId = extras.getString("viviendaId")
                ?: extras.getString("vivienda_id")
                ?: extras.getString("vivienda")
                ?: "0"

            val defaultTitulo = when (tipo) {
                "bloqueo" -> "🚨 Sistema Bloqueado"
                "bloqueo_casa" -> "🚨 Teclado Bloqueado - Casa $viviendaId"
                else -> "Timbre - Casa $viviendaId"
            }

            val defaultMensaje = when (tipo) {
                "bloqueo" -> "Ingreso principal bloqueado por 30 segundos (3 intentos fallidos)"
                "bloqueo_casa" -> "Teclado de Casa $viviendaId bloqueado por 30 segundos (3 intentos fallidos)"
                else -> "Alguien está llamando a la puerta de Casa $viviendaId"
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