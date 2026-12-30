package com.virtualsphere.tasksphere

import android.content.Context
import android.graphics.drawable.ColorDrawable
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.view.HapticFeedbackConstants
import android.view.Surface
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "tasksphere/phone").setMethodCallHandler { call, result ->
            when (call.method) {
                "night" -> startLooks(call.arguments == true)
                "feel" -> window.decorView.performHapticFeedback(knock(call.arguments as String))
                else -> return@setMethodCallHandler result.notImplemented()
            }
            result.success(null)
        }
        EventChannel(messenger, "tasksphere/tilt").setStreamHandler(Tilt())
    }

    /**
     * The app has its own day and night look. The start screen is drawn before the app runs,
     * so the app says how it looks and Android remembers it for the next start.
     */
    private fun startLooks(night: Boolean) {
        window.setBackgroundDrawable(ColorDrawable(getColor(if (night) R.color.page_night else R.color.page_day)))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            splashScreen.setSplashScreenTheme(if (night) R.style.LaunchNight else R.style.LaunchTheme)
        }
    }

    /** Newer phones know finer knocks; older ones get the nearest one they have. */
    private fun knock(name: String): Int {
        val fine = Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE
        val newer = Build.VERSION.SDK_INT >= Build.VERSION_CODES.R
        return when (name) {
            "grab" -> if (fine) HapticFeedbackConstants.DRAG_START else HapticFeedbackConstants.LONG_PRESS
            "ready" -> if (fine) HapticFeedbackConstants.GESTURE_THRESHOLD_ACTIVATE else HapticFeedbackConstants.VIRTUAL_KEY
            "unready" -> if (fine) HapticFeedbackConstants.GESTURE_THRESHOLD_DEACTIVATE else HapticFeedbackConstants.CLOCK_TICK
            "done" -> if (newer) HapticFeedbackConstants.CONFIRM else HapticFeedbackConstants.VIRTUAL_KEY
            "on" -> if (fine) HapticFeedbackConstants.TOGGLE_ON else HapticFeedbackConstants.VIRTUAL_KEY
            "off" -> if (fine) HapticFeedbackConstants.TOGGLE_OFF else HapticFeedbackConstants.CLOCK_TICK
            "no" -> if (newer) HapticFeedbackConstants.REJECT else HapticFeedbackConstants.LONG_PRESS
            else -> if (fine) HapticFeedbackConstants.SEGMENT_TICK else HapticFeedbackConstants.CLOCK_TICK
        }
    }

    /** Tells which way is down on the screen, only while someone listens. */
    private inner class Tilt : EventChannel.StreamHandler, SensorEventListener {
        private val sensors get() = getSystemService(Context.SENSOR_SERVICE) as SensorManager
        private var out: EventChannel.EventSink? = null

        override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
            val sensor = sensors.getDefaultSensor(Sensor.TYPE_GRAVITY)
                ?: sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER) ?: return
            out = events
            sensors.registerListener(this, sensor, SensorManager.SENSOR_DELAY_UI)
        }

        override fun onCancel(arguments: Any?) {
            sensors.unregisterListener(this)
            out = null
        }

        override fun onSensorChanged(event: SensorEvent) {
            val x = event.values[0].toDouble()
            val y = event.values[1].toDouble()
            // The sensor counts from the phone, the app from the screen, which may be turned.
            @Suppress("DEPRECATION")
            val down = when (windowManager.defaultDisplay.rotation) {
                Surface.ROTATION_90 -> listOf(y, x)
                Surface.ROTATION_180 -> listOf(x, -y)
                Surface.ROTATION_270 -> listOf(-y, -x)
                else -> listOf(-x, y)
            }
            out?.success(down)
        }

        override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit
    }
}
