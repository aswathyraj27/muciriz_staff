package com.muciriz.staff

import android.view.MotionEvent
import io.flutter.embedding.android.FlutterActivity
import com.muciriz.alarm_controller.AlarmControllerPlugin

class MainActivity : FlutterActivity() {
    override fun dispatchTouchEvent(ev: MotionEvent?): Boolean {
        if (ev?.action == MotionEvent.ACTION_DOWN) {
            if (AlarmControllerPlugin.isPlayingInternal()) {
                AlarmControllerPlugin.stopAlarmInternal(applicationContext)
            }
        }
        return super.dispatchTouchEvent(ev)
    }

    override fun onDestroy() {
        AlarmControllerPlugin.stopAlarmInternal(applicationContext)
        super.onDestroy()
    }
}
