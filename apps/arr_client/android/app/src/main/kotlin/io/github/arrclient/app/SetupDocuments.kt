package io.github.arrclient.app

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.io.InputStream

/**
 * SystemSetupDocuments in lib/features/settings/backup/setup_documents.dart: writes and reads one
 * file the user places or chooses with the system's document screens. No permission is needed, and
 * no copy is left in the app's directories.
 */
class SetupDocuments(private val activity: Activity, messenger: BinaryMessenger) {
    // What is waiting for the document screen: one at a time.
    private var pending: MethodChannel.Result? = null
    private var bytes: ByteArray? = null
    private var limit = 0

    init {
        MethodChannel(messenger, "io.github.arrclient.app/documents")
            .setMethodCallHandler { call, result -> handle(call, result) }
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "createDocument" -> {
                val name = call.argument<String>("name")
                val content = call.argument<ByteArray>("bytes")
                if (name == null || content == null) {
                    result.error("arguments", null, null)
                    return
                }
                val intent =
                    Intent(Intent.ACTION_CREATE_DOCUMENT)
                        .addCategory(Intent.CATEGORY_OPENABLE)
                        .setType("application/json")
                        .putExtra(Intent.EXTRA_TITLE, name)
                if (start(intent, CREATE, result)) bytes = content
            }
            "openDocument" -> {
                val most = call.argument<Int>("limit")
                if (most == null) {
                    result.error("arguments", null, null)
                    return
                }
                // Any type: providers give a .arrclient.json file various ones.
                val intent =
                    Intent(Intent.ACTION_OPEN_DOCUMENT)
                        .addCategory(Intent.CATEGORY_OPENABLE)
                        .setType("*/*")
                if (start(intent, OPEN, result)) limit = most
            }
            else -> result.notImplemented()
        }
    }

    private fun start(intent: Intent, request: Int, result: MethodChannel.Result): Boolean {
        if (pending != null) {
            result.error("busy", null, null)
            return false
        }
        try {
            activity.startActivityForResult(intent, request)
        } catch (e: ActivityNotFoundException) {
            result.error("unavailable", null, null)
            return false
        }
        pending = result
        return true
    }

    /** True if the result was of a request made here. */
    fun onActivityResult(request: Int, resultCode: Int, data: Intent?): Boolean {
        if (request != CREATE && request != OPEN) return false
        val result = pending ?: return true
        val content = bytes
        pending = null
        bytes = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            // Nothing was chosen.
            result.success(if (request == CREATE) false else null)
        } else if (request == CREATE) {
            // The process may have been ended meanwhile, and the content with it.
            if (content == null) {
                result.error("lost", null, null)
            } else {
                inBackground(result) {
                    write(uri, content)
                    true
                }
            }
        } else {
            val most = limit
            inBackground(result) {
                activity.contentResolver.openInputStream(uri)?.use { read(it, most) }
                    ?: throw IOException()
            }
        }
        return true
    }

    private fun write(uri: Uri, content: ByteArray) {
        val stream = activity.contentResolver.openOutputStream(uri, "wt") ?: throw IOException()
        try {
            stream.use { it.write(content) }
        } catch (e: Exception) {
            // Part of a file would look like a backup and not be one.
            try {
                DocumentsContract.deleteDocument(activity.contentResolver, uri)
            } catch (ignored: Exception) {
                // The provider may not delete; the failure is reported either way.
            }
            throw e
        }
    }

    private fun read(stream: InputStream, most: Int): ByteArray {
        val read = ByteArrayOutputStream()
        val buffer = ByteArray(16 * 1024)
        while (read.size() < most) {
            val count = stream.read(buffer, 0, minOf(buffer.size, most - read.size()))
            if (count < 0) break
            read.write(buffer, 0, count)
        }
        return read.toByteArray()
    }

    /** Providers may be slow, as a cloud drive is: not on the main thread. */
    private fun inBackground(result: MethodChannel.Result, work: () -> Any) {
        Thread {
                try {
                    val value = work()
                    activity.runOnUiThread { result.success(value) }
                } catch (e: Exception) {
                    // Without the message, which may name the user's file.
                    activity.runOnUiThread { result.error("failed", e.javaClass.simpleName, null) }
                }
            }
            .start()
    }

    private companion object {
        // Apart from the codes that plugins use.
        const val CREATE = 0x6172
        const val OPEN = 0x6173
    }
}
