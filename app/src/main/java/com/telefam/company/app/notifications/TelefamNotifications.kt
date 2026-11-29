package com.telefam.company.app.notifications

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.RemoteInput
import com.google.firebase.FirebaseApp
import com.google.firebase.messaging.FirebaseMessaging
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import com.telefam.company.app.MainActivity
import com.telefam.company.app.R
import com.telefam.company.app.TelefamApplication
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch

object TelefamNotificationHelper {
    const val CHANNEL_ID = "telefam_messages_v1"
    const val ACTION_DIRECT_REPLY = "com.telefam.company.app.ACTION_DIRECT_REPLY"
    const val ACTION_MARK_READ = "com.telefam.company.app.ACTION_MARK_READ"
    const val EXTRA_CONVERSATION_ID = "conversation_id"
    const val EXTRA_PEER_USER_ID = "peer_user_id"
    const val EXTRA_REPLY_EVENT_ID = "reply_event_id"
    const val KEY_TEXT_REPLY = "key_text_reply"

    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (nm.getNotificationChannel(CHANNEL_ID) == null) {
                val ch = NotificationChannel(
                    CHANNEL_ID,
                    "Encrypted Chats",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "End-to-end encrypted Telefam messages"
                    enableVibration(true)
                }
                nm.createNotificationChannel(ch)
            }
        }
    }

    fun registerCurrentFcmToken(context: Context) {
        runCatching {
            if (FirebaseApp.getApps(context).isEmpty()) return
            FirebaseMessaging.getInstance().token.addOnSuccessListener { token ->
                if (!token.isNullOrBlank()) {
                    val app = context.applicationContext as? TelefamApplication ?: return@addOnSuccessListener
                    CoroutineScope(SupervisorJob() + Dispatchers.IO).launch {
                        app.repository.registerPushToken(token)
                    }
                }
            }
        }
    }

    fun showChatNotification(
        context: Context,
        conversationId: String,
        peerUserId: String,
        title: String,
        preview: String,
        notificationMessageId: String = ""
    ) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ActivityCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            return
        }
        ensureChannel(context)
        val notifId = conversationId.hashCode()

        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_CONVERSATION_ID, conversationId)
        }
        val openPending = PendingIntent.getActivity(
            context,
            notifId,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val replyFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val replyIntent = Intent(context, TelefamNotificationActionReceiver::class.java).apply {
            action = ACTION_DIRECT_REPLY
            putExtra(EXTRA_CONVERSATION_ID, conversationId)
            putExtra(EXTRA_PEER_USER_ID, peerUserId)
            putExtra(EXTRA_REPLY_EVENT_ID, notificationMessageId)
            data = android.net.Uri.parse("telefam://reply/$conversationId/$notificationMessageId")
        }
        val replyPending = PendingIntent.getBroadcast(context, notifId + 1, replyIntent, replyFlags)
        val remoteInput = RemoteInput.Builder(KEY_TEXT_REPLY)
            .setLabel("Reply")
            .build()
        val replyAction = NotificationCompat.Action.Builder(
            R.drawable.ic_send,
            "Reply",
            replyPending
        ).addRemoteInput(remoteInput).build()

        val readIntent = Intent(context, TelefamNotificationActionReceiver::class.java).apply {
            action = ACTION_MARK_READ
            putExtra(EXTRA_CONVERSATION_ID, conversationId)
        }
        val readPending = PendingIntent.getBroadcast(
            context,
            notifId + 2,
            readIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val readAction = NotificationCompat.Action.Builder(
            R.drawable.ic_check,
            "Mark as Read",
            readPending
        ).build()

        val builder = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_chat_plus_white)
            .setContentTitle(title.ifBlank { "Telefam" })
            .setContentText(preview.ifBlank { "New encrypted message" })
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(openPending)
            .addAction(replyAction)
            .addAction(readAction)

        runCatching {
            NotificationManagerCompat.from(context).notify(notifId, builder.build())
        }
    }

    fun cancelConversationNotification(context: Context, conversationId: String) {
        if (conversationId.isBlank()) return
        runCatching {
            NotificationManagerCompat.from(context).cancel(conversationId.hashCode())
        }
    }
}

class TelefamFirebaseMessagingService : FirebaseMessagingService() {
    override fun onNewToken(token: String) {
        val app = applicationContext as? TelefamApplication ?: return
        CoroutineScope(SupervisorJob() + Dispatchers.IO).launch {
            app.repository.registerPushToken(token)
        }
    }

    override fun onMessageReceived(message: RemoteMessage) {
        val cid = message.data["conversation_id"] ?: return
        val msgType = message.data["type"].orEmpty()
        if (msgType == "message_unsent") {
            TelefamNotificationHelper.cancelConversationNotification(applicationContext, cid)
            val msgId = message.data["message_id"].orEmpty()
            if (msgId.isNotBlank()) {
                val app = applicationContext as? TelefamApplication
                if (app != null) {
                    CoroutineScope(SupervisorJob() + Dispatchers.IO).launch {
                        app.repository.purgeUnsentMessageLocally(cid, msgId)
                    }
                }
            }
            return
        }
        val peerId = message.data["sender_id"].orEmpty()
        val app = applicationContext as? TelefamApplication
        if (app != null) {
            CoroutineScope(SupervisorJob() + Dispatchers.IO).launch {
                app.repository.ackConversationDelivered(cid)
            }
        }
        val title = message.notification?.title ?: message.data["sender_name"] ?: "Telefam"
        val body = message.notification?.body ?: message.data["preview"] ?: "Encrypted message"
        TelefamNotificationHelper.showChatNotification(
            applicationContext, cid, peerId, title, body, message.data["message_id"].orEmpty()
        )
    }
}

class TelefamNotificationActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val cid = intent.getStringExtra(TelefamNotificationHelper.EXTRA_CONVERSATION_ID) ?: return
        val peerId = intent.getStringExtra(TelefamNotificationHelper.EXTRA_PEER_USER_ID).orEmpty()
        val app = context.applicationContext as? TelefamApplication ?: return
        val pendingResult = goAsync()

        CoroutineScope(SupervisorJob() + Dispatchers.IO).launch {
            try {
                when (intent.action) {
                    TelefamNotificationHelper.ACTION_MARK_READ -> {
                        app.repository.ackConversationSeen(cid)
                        NotificationManagerCompat.from(context).cancel(cid.hashCode())
                    }
                    TelefamNotificationHelper.ACTION_DIRECT_REPLY -> {
                        val replyText = RemoteInput.getResultsFromIntent(intent)
                            ?.getCharSequence(TelefamNotificationHelper.KEY_TEXT_REPLY)
                            ?.toString()
                            ?.trim()
                            .orEmpty()
                        if (replyText.isNotEmpty()) {
                            val eventId = intent.getStringExtra(TelefamNotificationHelper.EXTRA_REPLY_EVENT_ID).orEmpty()
                            if (!claimNotificationReply(context, cid, eventId)) return@launch
                            app.repository.sendE2EETextDirectFromNotification(cid, peerId, replyText)
                            app.repository.ackConversationSeen(cid)
                            NotificationManagerCompat.from(context).cancel(cid.hashCode())
                        }
                    }
                }
            } finally {
                pendingResult.finish()
            }
        }
    }
}

private val notificationReplyLock = Any()

/** Claims one reply action per source notification, preventing duplicate receiver delivery. */
private fun claimNotificationReply(context: Context, conversationId: String, eventId: String): Boolean {
    if (eventId.isBlank()) return true
    val key = "reply:$conversationId:$eventId"
    val prefs = context.getSharedPreferences("notification_reply_dedupe", Context.MODE_PRIVATE)
    synchronized(notificationReplyLock) {
        if (prefs.contains(key)) return false
        val now = System.currentTimeMillis()
        val stale = prefs.all.filter { (_, value) ->
            value is Long && now - value > 30L * 24L * 60L * 60L * 1000L
        }.map { it.key }
        val editor = prefs.edit().putLong(key, now)
        stale.forEach(editor::remove)
        return editor.commit()
    }
}
