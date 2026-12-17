package com.galarmenhanced.app.stickynote

import android.Manifest
import android.accessibilityservice.AccessibilityServiceInfo
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.view.accessibility.AccessibilityManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class StickyNoteChannel(private val activity: Activity) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL_NAME = "com.galarmenhanced/sticky_note"
    }

    private var channel: MethodChannel? = null

    fun register(flutterEngine: FlutterEngine) {
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME).also {
            it.setMethodCallHandler(this)
        }
    }

    fun dispose() {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getNotes" -> {
                val notes = StickyNoteStore.getNotes(activity).map { it.toMap() }
                result.success(notes)
            }
            "addNote" -> {
                val text = call.argument<String>("text")?.trim().orEmpty()
                if (text.isEmpty()) {
                    result.error("EMPTY", "Note text is empty", null)
                    return
                }
                val item = StickyNoteStore.addNote(activity, text, null)
                if (StickyNoteStore.isServiceEnabled(activity)) {
                    StickyNoteOverlayService.startOrRefresh(activity)
                }
                result.success(item.toMap())
            }
            "setNoteVisible" -> {
                val id = call.argument<String>("id").orEmpty()
                val visible = call.argument<Boolean>("visible") ?: true
                StickyNoteStore.setVisibleOnScreen(activity, id, visible)
                if (visible) {
                    StickyNoteStore.setServiceEnabled(activity, true)
                }
                if (StickyNoteStore.isServiceEnabled(activity)) {
                    StickyNoteOverlayService.startOrRefresh(activity)
                }
                result.success(true)
            }
            "deleteNote" -> {
                val id = call.argument<String>("id").orEmpty()
                StickyNoteStore.deleteNote(activity, id)
                if (StickyNoteStore.isServiceEnabled(activity)) {
                    StickyNoteOverlayService.startOrRefresh(activity)
                }
                result.success(true)
            }
            "openCapture" -> {
                val intent = Intent(activity, StickyNoteCaptureActivity::class.java)
                activity.startActivity(intent)
                result.success(true)
            }
            "openFullNote" -> {
                val id = call.argument<String>("id").orEmpty()
                val intent = Intent(activity, StickyNoteFullActivity::class.java).apply {
                    putExtra(StickyNoteFullActivity.EXTRA_NOTE_ID, id)
                }
                activity.startActivity(intent)
                result.success(true)
            }
            "getSettings" -> {
                result.success(
                    mapOf(
                        "serviceEnabled" to StickyNoteStore.isServiceEnabled(activity),
                        "tripleTapEnabled" to StickyNoteStore.isTripleTapEnabled(activity),
                        "homeScreenOnly" to StickyNoteStore.isHomeScreenOnly(activity),
                        "edgeTriggerEnabled" to StickyNoteStore.isEdgeTriggerEnabled(activity),
                        "notifActionEnabled" to StickyNoteStore.isNotifActionEnabled(activity),
                    )
                )
            }
            "updateSettings" -> {
                call.argument<Boolean>("serviceEnabled")?.let { enabled ->
                    StickyNoteStore.setServiceEnabled(activity, enabled)
                    if (enabled) {
                        StickyNoteOverlayService.startOrRefresh(activity)
                    } else {
                        StickyNoteOverlayService.stop(activity)
                    }
                }
                call.argument<Boolean>("tripleTapEnabled")?.let {
                    StickyNoteStore.setTripleTapEnabled(activity, it)
                }
                call.argument<Boolean>("homeScreenOnly")?.let {
                    StickyNoteStore.setHomeScreenOnly(activity, it)
                    if (StickyNoteStore.isServiceEnabled(activity)) {
                        StickyNoteOverlayService.startOrRefresh(activity)
                    }
                }
                call.argument<Boolean>("edgeTriggerEnabled")?.let {
                    StickyNoteStore.setEdgeTriggerEnabled(activity, it)
                    if (StickyNoteStore.isServiceEnabled(activity)) {
                        StickyNoteOverlayService.startOrRefresh(activity)
                    }
                }
                call.argument<Boolean>("notifActionEnabled")?.let {
                    StickyNoteStore.setNotifActionEnabled(activity, it)
                    if (StickyNoteStore.isServiceEnabled(activity)) {
                        StickyNoteOverlayService.startOrRefresh(activity)
                    }
                }
                result.success(true)
            }
            "checkPermissions" -> {
                val overlayGranted = Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
                    Settings.canDrawOverlays(activity)
                val micGranted = ContextCompat.checkSelfPermission(
                    activity,
                    Manifest.permission.RECORD_AUDIO
                ) == PackageManager.PERMISSION_GRANTED
                val accessibilityEnabled = isAccessibilityServiceEnabled()
                result.success(
                    mapOf(
                        "overlayGranted" to overlayGranted,
                        "micGranted" to micGranted,
                        "accessibilityEnabled" to accessibilityEnabled,
                    )
                )
            }
            "requestOverlayPermission" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(activity)) {
                    val intent = Intent(
                        Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                        Uri.parse("package:${activity.packageName}")
                    )
                    activity.startActivity(intent)
                }
                result.success(true)
            }
            "requestMicPermission" -> {
                ActivityCompat.requestPermissions(
                    activity,
                    arrayOf(Manifest.permission.RECORD_AUDIO),
                    4103
                )
                result.success(true)
            }
            "openAccessibilitySettings" -> {
                activity.startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    private fun isAccessibilityServiceEnabled(): Boolean {
        val am = activity.getSystemService(Context.ACCESSIBILITY_SERVICE) as? AccessibilityManager
            ?: return false
        val enabled = am.getEnabledAccessibilityServiceList(AccessibilityServiceInfo.FEEDBACK_ALL_MASK)
        return enabled.any {
            it.resolveInfo?.serviceInfo?.packageName == activity.packageName &&
                it.resolveInfo?.serviceInfo?.name == StickyNoteAccessibilityService::class.java.name
        }
    }
}
