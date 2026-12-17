package com.galarmenhanced.app.stickynote

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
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
                        "notifActionEnabled" to StickyNoteStore.isNotifActionEnabled(activity),
                        "colorMode" to StickyNoteStore.getColorMode(activity),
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
                call.argument<Boolean>("notifActionEnabled")?.let {
                    StickyNoteStore.setNotifActionEnabled(activity, it)
                    if (StickyNoteStore.isServiceEnabled(activity)) {
                        StickyNoteOverlayService.startOrRefresh(activity)
                    }
                }
                call.argument<String>("colorMode")?.let { mode ->
                    StickyNoteStore.setColorMode(activity, mode)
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
                result.success(
                    mapOf(
                        "overlayGranted" to overlayGranted,
                        "micGranted" to micGranted,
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
            else -> result.notImplemented()
        }
    }
}
