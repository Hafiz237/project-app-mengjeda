package com.example.project_pemmob

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

object JadwalAlarm {
    private const val KEY = "jadwal_alarms"
    const val ACTION = "com.example.project_pemmob.JADWAL_ALARM"

    fun schedule(ctx: Context, id: String, label: String, hour: Int, minute: Int, notifId: Int) {
        val prefs = ctx.getSharedPreferences(MonitorService.PREFS, Context.MODE_PRIVATE)
        val arr = JSONArray(prefs.getString(KEY, "[]"))
        val out = JSONArray()
        for (i in 0 until arr.length()) {
            val o = arr.getJSONObject(i)
            if (o.getString("id") != id) out.put(o)
        }
        out.put(JSONObject().put("id", id).put("label", label)
            .put("h", hour).put("m", minute).put("n", notifId))
        prefs.edit().putString(KEY, out.toString()).apply()
        arm(ctx, id, label, hour, minute, notifId, 0L)
    }

    fun cancel(ctx: Context, id: String) {
        val prefs = ctx.getSharedPreferences(MonitorService.PREFS, Context.MODE_PRIVATE)
        val arr = JSONArray(prefs.getString(KEY, "[]"))
        val out = JSONArray()
        for (i in 0 until arr.length()) {
            val o = arr.getJSONObject(i)
            if (o.getString("id") != id) out.put(o)
        }
        prefs.edit().putString(KEY, out.toString()).apply()
        val am = ctx.getSystemService(AlarmManager::class.java)
        am.cancel(pending(ctx, id, "", 0, 0, 0))
    }

    fun rescheduleAll(ctx: Context) {
        val prefs = ctx.getSharedPreferences(MonitorService.PREFS, Context.MODE_PRIVATE)
        val arr = JSONArray(prefs.getString(KEY, "[]"))
        for (i in 0 until arr.length()) {
            val o = arr.getJSONObject(i)
            arm(ctx, o.getString("id"), o.getString("label"),
                o.getInt("h"), o.getInt("m"), o.getInt("n"), 0L)
        }
    }

    /** minGapMs: dipakai receiver supaya alarm yang bunyi sedikit lebih awal tidak terjadwal ulang di hari yang sama. */
    fun arm(ctx: Context, id: String, label: String, h: Int, m: Int, n: Int, minGapMs: Long) {
        val cal = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, h); set(Calendar.MINUTE, m)
            set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
        }
        if (cal.timeInMillis <= System.currentTimeMillis() + minGapMs) cal.add(Calendar.DAY_OF_YEAR, 1)

        val am = ctx.getSystemService(AlarmManager::class.java)
        val pi = pending(ctx, id, label, h, m, n)
        val canExact = Build.VERSION.SDK_INT < 31 || am.canScheduleExactAlarms()
        Log.d(MonitorService.TAG, "alarm jadwal '$label' -> ${cal.time} exact=$canExact")
        if (canExact) am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, cal.timeInMillis, pi)
        else am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, cal.timeInMillis, pi)
    }

    private fun pending(ctx: Context, id: String, label: String, h: Int, m: Int, n: Int): PendingIntent {
        val i = Intent(ctx, JadwalAlarmReceiver::class.java).setAction(ACTION)
            .putExtra("id", id).putExtra("label", label)
            .putExtra("h", h).putExtra("m", m).putExtra("n", n)
        return PendingIntent.getBroadcast(
            ctx, id.hashCode(), i,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }
}
