package com.example.project_pemmob

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import androidx.core.content.ContextCompat

class JadwalAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        val id = intent.getStringExtra("id") ?: return
        val label = intent.getStringExtra("label") ?: ""
        val h = intent.getIntExtra("h", 0)
        val m = intent.getIntExtra("m", 0)
        val n = intent.getIntExtra("n", 0)
        Log.d(MonitorService.TAG, "alarm jadwal bunyi: '$label' $h:$m")

        // jadwal berulang tiap hari
        JadwalAlarm.arm(ctx, id, label, h, m, n, 60_000L)

        val svc = Intent(ctx, MonitorService::class.java)
            .setAction(MonitorService.ACTION_JADWAL)
            .putExtra(MonitorService.EXTRA_LABEL, label)
            .putExtra(MonitorService.EXTRA_NOTIF_ID, n)
        try {
            ContextCompat.startForegroundService(ctx, svc)
        } catch (e: Exception) {
            Log.e(MonitorService.TAG, "gagal memulai jeda jadwal: $e")
        }
    }
}
