package com.example.boom

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        crearCanalNotificacionesPsicoBloom()
    }

    private fun crearCanalNotificacionesPsicoBloom() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val canal = NotificationChannel(
                "psicobloom_alertas",
                "Alertas de PsicoBloom",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Notificaciones de citas, solicitudes y cuenta de PsicoBloom"
            }
            val gestor = getSystemService(NotificationManager::class.java)
            gestor?.createNotificationChannel(canal)
        }
    }
}
