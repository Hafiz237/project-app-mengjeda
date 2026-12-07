package com.example.project_pemmob

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent

/**
 * Fitur jadwal sudah dihapus. Objek ini tinggal dipakai untuk membatalkan alarm
 * jadwal lama yang mungkin masih terdaftar dari versi aplikasi sebelumnya.
 */
object JadwalAlarm {
    private const val KEY = "jadwal_alarms"
    const val ACTION = "com.example.project_pemmob.JADWAL_ALARM"

    fun cancel(ctx: Context, id: String) {
        val am = ctx.getSystemService(AlarmManager::class.java)
        val i = Intent(ctx, JadwalAlarmReceiver::class.java).setAction(ACTION)
        val pi = PendingIntent.getBroadcast(
            ctx, id.hashCode(), i,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        am.cancel(pi)
        ctx.getSharedPreferences(MonitorService.PREFS, Context.MODE_PRIVATE)
            .edit().remove(KEY).apply()
    }
}
