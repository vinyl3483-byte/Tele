package com.telefam.company.app.smart

import android.app.DownloadManager
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Environment
import android.provider.ContactsContract
import android.webkit.URLUtil
import java.util.Locale

object TelefamClipboardManager {
    fun copyText(context: Context, label: String, value: String): Boolean {
        if (value.isEmpty()) return false
        return runCatching {
            val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as android.content.ClipboardManager
            cm.setPrimaryClip(ClipData.newPlainText(label, value))
            true
        }.getOrDefault(false)
    }
}

object ContactActionHandler {
    fun saveContact(context: Context, phone: String? = null, email: String? = null): Boolean {
        return runCatching {
            val intent = Intent(ContactsContract.Intents.Insert.ACTION).apply {
                type = ContactsContract.RawContacts.CONTENT_TYPE
                if (!phone.isNullOrBlank()) {
                    putExtra(ContactsContract.Intents.Insert.PHONE, phone)
                }
                if (!email.isNullOrBlank()) {
                    putExtra(ContactsContract.Intents.Insert.EMAIL, email)
                }
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
            true
        }.getOrDefault(false)
    }
}

object ExternalIntentHandler {
    private val allowedWebSchemes = setOf("https", "http")
    private val blockedSchemes = setOf("javascript", "file", "data", "vbscript", "content", "about", "blob")

    fun validateSafeHttpUri(rawUrl: String): Uri? {
        val trimmed = rawUrl.trim()
        if (trimmed.isEmpty()) return null
        val lower = trimmed.lowercase(Locale.US)
        if (blockedSchemes.any { lower.startsWith("$it:") }) return null
        val normalized = if (lower.startsWith("http://") || lower.startsWith("https://")) {
            trimmed
        } else {
            "https://$trimmed"
        }
        val uri = runCatching { Uri.parse(normalized) }.getOrNull() ?: return null
        val scheme = uri.scheme?.lowercase(Locale.US).orEmpty()
        if (scheme !in allowedWebSchemes) return null
        if (uri.host.isNullOrBlank()) return null
        return uri
    }

    fun isBlockedScheme(rawUrl: String): Boolean {
        val lower = rawUrl.trim().lowercase(Locale.US)
        return blockedSchemes.any { lower.startsWith("$it:") }
    }

    fun openExternalBrowser(context: Context, rawUrl: String): Boolean {
        val safeUri = validateSafeHttpUri(rawUrl) ?: return false
        return runCatching {
            val intent = Intent(Intent.ACTION_VIEW, safeUri).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
            true
        }.getOrDefault(false)
    }

    fun openDialer(context: Context, phoneNumber: String): Boolean {
        val cleaned = phoneNumber.trim()
        if (cleaned.isEmpty()) return false
        return runCatching {
            val intent = Intent(Intent.ACTION_DIAL, Uri.parse("tel:${Uri.encode(cleaned)}")).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
            true
        }.getOrDefault(false)
    }

    fun openSmsComposer(context: Context, phoneNumber: String): Boolean {
        val cleaned = phoneNumber.trim()
        if (cleaned.isEmpty()) return false
        return runCatching {
            val intent = Intent(Intent.ACTION_SENDTO, Uri.parse("smsto:${Uri.encode(cleaned)}")).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
            true
        }.getOrDefault(false)
    }

    fun openEmailApp(context: Context, emailAddress: String): Boolean {
        val cleaned = emailAddress.trim()
        if (cleaned.isEmpty()) return false
        return runCatching {
            val intent = Intent(Intent.ACTION_SENDTO, Uri.parse("mailto:${Uri.encode(cleaned)}")).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
            true
        }.getOrDefault(false)
    }

    fun shareText(context: Context, text: String, chooserTitle: String = "Share"): Boolean {
        if (text.isBlank()) return false
        return runCatching {
            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                type = "text/plain"
                putExtra(Intent.EXTRA_TEXT, text)
            }
            val chooser = Intent.createChooser(sendIntent, chooserTitle).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(chooser)
            true
        }.getOrDefault(false)
    }

    fun openExternalUriSafely(context: Context, uri: Uri): Boolean {
        val scheme = uri.scheme?.lowercase(Locale.US).orEmpty()
        if (scheme in blockedSchemes) return false
        if (scheme == "tel" || scheme == "mailto" || scheme == "smsto" || scheme == "sms" || scheme == "geo") {
            return runCatching {
                val intent = Intent(Intent.ACTION_VIEW, uri).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                context.startActivity(intent)
                true
            }.getOrDefault(false)
        }
        return false
    }

    fun enqueueDownload(
        context: Context,
        url: String,
        userAgent: String,
        contentDisposition: String?,
        mimeType: String?
    ): Boolean {
        val safeUri = validateSafeHttpUri(url) ?: return false
        return runCatching {
            val fileName = URLUtil.guessFileName(safeUri.toString(), contentDisposition, mimeType)
                .replace(Regex("""[^A-Za-z0-9._-]"""), "_")
                .ifBlank { "telefam_download" }
            val request = DownloadManager.Request(safeUri).apply {
                setTitle(fileName)
                setDescription(safeUri.host ?: "Telefam download")
                addRequestHeader("User-Agent", userAgent)
                setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED)
                setDestinationInExternalPublicDir(Environment.DIRECTORY_DOWNLOADS, fileName)
            }
            val dm = context.getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
            dm.enqueue(request)
            true
        }.getOrDefault(false)
    }
}
