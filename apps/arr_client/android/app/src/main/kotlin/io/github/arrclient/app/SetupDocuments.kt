package io.github.arrclient.app

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import android.widget.Toast
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.io.InputStream

class SetupDocuments(private val activity: Activity, messenger: BinaryMessenger) {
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

    fun onActivityResult(request: Int, resultCode: Int, data: Intent?): Boolean {
        if (request != CREATE && request != OPEN) return false
        val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
        val content = bytes
        if (request == CREATE && content == null) {
            if (uri != null) abandon(uri)
            return true
        }
        val result = pending ?: return true
        pending = null
        bytes = null
        if (uri == null) {
            result.success(if (request == CREATE) false else null)
        } else if (request == CREATE) {
            inBackground(result) {
                write(uri, content!!)
                true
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

    private fun abandon(uri: Uri) {
        Toast.makeText(activity, R.string.export_interrupted, Toast.LENGTH_LONG).show()
        Thread { deleteIfEmpty(uri) }.start()
    }

    private fun write(uri: Uri, content: ByteArray) {
        val stream =
            try {
                activity.contentResolver.openOutputStream(uri, "wt") ?: throw IOException()
            } catch (e: Exception) {
                deleteIfEmpty(uri)
                throw e
            }
        try {
            stream.use { it.write(content) }
        } catch (e: Exception) {
            delete(uri)
            throw e
        }
    }

    private fun deleteIfEmpty(uri: Uri) {
        val empty =
            try {
                activity.contentResolver.openInputStream(uri)?.use { it.read() < 0 } == true
            } catch (e: Exception) {
                false
            }
        if (empty) delete(uri)
    }

    private fun delete(uri: Uri) {
        try {
            DocumentsContract.deleteDocument(activity.contentResolver, uri)
        } catch (ignored: Exception) {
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

    private fun inBackground(result: MethodChannel.Result, work: () -> Any) {
        Thread {
                try {
                    val value = work()
                    activity.runOnUiThread { result.success(value) }
                } catch (e: Exception) {
                    activity.runOnUiThread { result.error("failed", e.javaClass.simpleName, null) }
                }
            }
            .start()
    }

    private companion object {
        const val CREATE = 0x6172
        const val OPEN = 0x6173
    }
}
