package com.healthtagram.healthtagram

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import org.json.JSONObject
import java.util.Calendar

/**
 * 홈 화면 위젯: 이번 주 운동 횟수 / 목표, 월~일 점, 연속 출석, 오늘 할 루틴.
 * 데이터는 앱이 SharedPreferences("flutter.widget.data")에 넣어 두고,
 * 주가 바뀌었는지·연속이 끊겼는지는 위젯이 직접 판단한다 (앱을 안 열어도 틀리지 않게).
 */
class WeekWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val views = build(context)
        for (id in ids) manager.updateAppWidget(id, views)
    }

    companion object {
        private val DOTS = intArrayOf(R.id.dot0, R.id.dot1, R.id.dot2, R.id.dot3, R.id.dot4, R.id.dot5, R.id.dot6)
        private val DAYS = intArrayOf(R.id.day0, R.id.day1, R.id.day2, R.id.day3, R.id.day4, R.id.day5, R.id.day6)

        /** 앱에서 데이터가 바뀌었을 때 호출 */
        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, WeekWidget::class.java))
            if (ids.isEmpty()) return
            val views = build(context)
            for (id in ids) manager.updateAppWidget(id, views)
        }

        private fun ymd(c: Calendar) =
            "%04d-%02d-%02d".format(c.get(Calendar.YEAR), c.get(Calendar.MONTH) + 1, c.get(Calendar.DAY_OF_MONTH))

        private fun build(context: Context): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_week)
            val raw = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                .getString("flutter.widget.data", null)
            val j = try {
                if (raw == null) null else JSONObject(raw)
            } catch (_: Exception) {
                null
            }

            val today = Calendar.getInstance()
            val todayIdx = (today.get(Calendar.DAY_OF_WEEK) + 5) % 7 // 월=0 … 일=6
            val monday = (today.clone() as Calendar).apply { add(Calendar.DAY_OF_MONTH, -todayIdx) }
            val yesterday = (today.clone() as Calendar).apply { add(Calendar.DAY_OF_MONTH, -1) }

            // 지난주에 저장된 데이터면 이번 주는 아직 0
            val sameWeek = j != null && j.optString("weekStart") == ymd(monday)
            val done = BooleanArray(7)
            if (sameWeek) {
                val arr = j!!.optJSONArray("days")
                if (arr != null) for (i in 0 until arr.length()) {
                    val d = arr.optInt(i, -1)
                    if (d in 0..6) done[d] = true
                }
            }
            val goal = j?.optInt("goal", 3) ?: 3
            views.setTextViewText(R.id.count, done.count { it }.toString())
            views.setTextViewText(R.id.goal, "/ ${goal}회")
            for (i in 0..6) {
                val res = when {
                    done[i] -> R.drawable.widget_dot_on
                    i == todayIdx -> R.drawable.widget_dot_today
                    else -> R.drawable.widget_dot_off
                }
                views.setImageViewResource(DOTS[i], res)
                views.setTextColor(DAYS[i], if (i == todayIdx) 0xFFC6FF3D.toInt() else 0xFF8C919B.toInt())
            }

            // 마지막 운동·출석이 오늘이나 어제여야 연속이 이어진다
            val last = j?.optString("lastActive")
            val alive = last == ymd(today) || last == ymd(yesterday)
            val streak = if (alive) j?.optInt("streak", 0) ?: 0 else 0
            views.setTextViewText(R.id.streak, if (streak > 0) "🔥 ${streak}일 연속" else "")

            val next = j?.optString("next")?.takeIf { it.isNotEmpty() && it != "null" }
            views.setTextViewText(
                R.id.next,
                when {
                    done[todayIdx] -> "오늘 운동 완료 💪"
                    next != null -> "오늘 · $next"
                    else -> "오늘 운동을 시작해 볼까요?"
                },
            )

            val open = context.packageManager.getLaunchIntentForPackage(context.packageName)?.apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            if (open != null) {
                views.setOnClickPendingIntent(
                    R.id.widget_root,
                    PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE),
                )
            }
            return views
        }
    }
}
