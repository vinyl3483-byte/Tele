package com.telefam.company.app.smart

import android.annotation.SuppressLint
import android.graphics.Bitmap
import android.net.Uri
import android.webkit.CookieManager
import android.webkit.WebChromeClient
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.ArrowForward
import androidx.compose.material.icons.automirrored.rounded.OpenInNew
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.DesktopWindows
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.MoreVert
import androidx.compose.material.icons.rounded.PublicOff
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.WarningAmber
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.telefam.company.app.R

private data class PendingDownloadRequest(
    val url: String,
    val userAgent: String,
    val contentDisposition: String?,
    val mimeType: String?
)

@SuppressLint("SetJavaScriptEnabled")
@Composable
fun TelefamInAppBrowser(
    initialUrl: String,
    onClose: () -> Unit,
    onShowToast: (String) -> Unit
) {
    val context = LocalContext.current
    val initialUri = remember(initialUrl) { ExternalIntentHandler.validateSafeHttpUri(initialUrl) }
    val validatedStartUrl = initialUri?.toString() ?: "about:blank"

    var currentUrl by remember(initialUrl) { mutableStateOf(validatedStartUrl) }
    var addressInput by remember(initialUrl) { mutableStateOf(validatedStartUrl) }
    var editingAddress by remember { mutableStateOf(false) }
    var pageTitle by remember(initialUrl) { mutableStateOf(initialUri?.host ?: "Telefam Browser") }
    var progress by remember { mutableIntStateOf(10) }
    var isLoading by remember { mutableStateOf(true) }
    var hasInitialLoadCompleted by remember(initialUrl) { mutableStateOf(false) }
    var canGoBack by remember { mutableStateOf(false) }
    var canGoForward by remember { mutableStateOf(false) }
    var hasError by remember { mutableStateOf(initialUri == null) }
    var failedUrl by remember(initialUrl) { mutableStateOf(validatedStartUrl) }
    var desktopMode by remember { mutableStateOf(false) }
    var showOverflowMenu by remember { mutableStateOf(false) }
    var pendingDownload by remember { mutableStateOf<PendingDownloadRequest?>(null) }
    var pendingExternalAppUri by remember { mutableStateOf<Uri?>(null) }
    var webViewRef by remember { mutableStateOf<WebView?>(null) }

    val isHttps = currentUrl.startsWith("https://", ignoreCase = true)

    val animatedProgress by animateFloatAsState(
        targetValue = if (isLoading) (progress.coerceIn(5, 98) / 100f) else 1f,
        animationSpec = tween(durationMillis = 240, easing = FastOutSlowInEasing),
        label = "browser_progress"
    )
    val contentAlpha by animateFloatAsState(
        targetValue = if (hasInitialLoadCompleted && !hasError) 1f else 0f,
        animationSpec = tween(durationMillis = 260),
        label = "browser_fade_in"
    )

    val spinInf = rememberInfiniteTransition(label = "browser_refresh_spin")
    val refreshAngle by spinInf.animateFloat(
        initialValue = 0f,
        targetValue = 360f,
        animationSpec = infiniteRepeatable(tween(900, easing = LinearEasing), RepeatMode.Restart),
        label = "refresh_rotation"
    )

    fun loadValidatedAddress(raw: String) {
        val safe = ExternalIntentHandler.validateSafeHttpUri(raw)
        if (safe == null) {
            onShowToast("Unsupported URL")
            return
        }
        hasError = false
        isLoading = true
        progress = 12
        currentUrl = safe.toString()
        addressInput = currentUrl
        failedUrl = currentUrl
        webViewRef?.loadUrl(currentUrl)
    }

    Dialog(
        onDismissRequest = onClose,
        properties = DialogProperties(
            usePlatformDefaultWidth = false,
            decorFitsSystemWindows = false
        )
    ) {
        BackHandler {
            val wv = webViewRef
            if (wv != null && wv.canGoBack()) {
                wv.goBack()
            } else {
                onClose()
            }
        }

        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(MaterialTheme.colorScheme.scrim.copy(alpha = 0.55f)),
            contentAlignment = Alignment.Center
        ) {
            Surface(
                color = MaterialTheme.colorScheme.background,
                modifier = Modifier
                    .fillMaxSize()
                    .widthIn(max = 1040.dp)
                    .testTag("telefam_in_app_browser")
            ) {
                Column(
                    modifier = Modifier
                        .fillMaxSize()
                        .windowInsetsPadding(WindowInsets.statusBars)
                        .windowInsetsPadding(WindowInsets.navigationBars)
                ) {
                    // Top Navigation Toolbar
                    Surface(
                        color = MaterialTheme.colorScheme.surface,
                        tonalElevation = 2.dp,
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Column(modifier = Modifier.fillMaxWidth()) {
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(horizontal = 6.dp, vertical = 6.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(2.dp)
                            ) {
                                IconButton(
                                    onClick = onClose,
                                    modifier = Modifier
                                        .size(44.dp)
                                        .testTag("browser_close_button")
                                ) {
                                    Icon(
                                        imageVector = Icons.Rounded.Close,
                                        contentDescription = stringResource(id = R.string.smart_browser_close)
                                    )
                                }

                                IconButton(
                                    onClick = { webViewRef?.goBack() },
                                    enabled = canGoBack,
                                    modifier = Modifier
                                        .size(40.dp)
                                        .testTag("browser_back_button")
                                ) {
                                    Icon(
                                        imageVector = Icons.AutoMirrored.Rounded.ArrowBack,
                                        contentDescription = stringResource(id = R.string.smart_browser_back)
                                    )
                                }

                                IconButton(
                                    onClick = { webViewRef?.goForward() },
                                    enabled = canGoForward,
                                    modifier = Modifier
                                        .size(40.dp)
                                        .testTag("browser_forward_button")
                                ) {
                                    Icon(
                                        imageVector = Icons.AutoMirrored.Rounded.ArrowForward,
                                        contentDescription = stringResource(id = R.string.smart_browser_forward)
                                    )
                                }

                                // Address & Title Pill
                                Surface(
                                    shape = RoundedCornerShape(16.dp),
                                    color = MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.72f),
                                    modifier = Modifier
                                        .weight(1f)
                                        .height(44.dp)
                                        .clickable {
                                            editingAddress = true
                                            addressInput = currentUrl
                                        }
                                ) {
                                    Row(
                                        modifier = Modifier
                                            .fillMaxSize()
                                            .padding(horizontal = 10.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.spacedBy(7.dp)
                                    ) {
                                        Icon(
                                            imageVector = if (isHttps) Icons.Rounded.Lock else Icons.Rounded.WarningAmber,
                                            contentDescription = if (isHttps) "HTTPS" else "HTTP",
                                            tint = if (isHttps) Color(0xFF16A34A) else Color(0xFFD97706),
                                            modifier = Modifier.size(16.dp)
                                        )
                                        if (editingAddress) {
                                            BasicTextField(
                                                value = addressInput,
                                                onValueChange = { addressInput = it },
                                                singleLine = true,
                                                textStyle = MaterialTheme.typography.bodyMedium.copy(
                                                    color = MaterialTheme.colorScheme.onSurface
                                                ),
                                                cursorBrush = SolidColor(MaterialTheme.colorScheme.primary),
                                                keyboardOptions = KeyboardOptions(imeAction = ImeAction.Go),
                                                keyboardActions = KeyboardActions(
                                                    onGo = {
                                                        editingAddress = false
                                                        loadValidatedAddress(addressInput)
                                                    }
                                                ),
                                                modifier = Modifier
                                                    .weight(1f)
                                                    .testTag("browser_address_input")
                                            )
                                        } else {
                                            Column(modifier = Modifier.weight(1f)) {
                                                Text(
                                                    text = pageTitle.ifBlank { Uri.parse(currentUrl).host ?: currentUrl },
                                                    style = MaterialTheme.typography.labelLarge.copy(fontWeight = FontWeight.SemiBold),
                                                    maxLines = 1,
                                                    overflow = TextOverflow.Ellipsis
                                                )
                                                Text(
                                                    text = currentUrl,
                                                    style = MaterialTheme.typography.labelSmall,
                                                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                                                    maxLines = 1,
                                                    overflow = TextOverflow.Ellipsis
                                                )
                                            }
                                        }
                                    }
                                }

                                IconButton(
                                    onClick = {
                                        if (isLoading) {
                                            webViewRef?.stopLoading()
                                            isLoading = false
                                        } else if (hasError) {
                                            loadValidatedAddress(failedUrl)
                                        } else {
                                            hasError = false
                                            isLoading = true
                                            webViewRef?.reload()
                                        }
                                    },
                                    modifier = Modifier
                                        .size(40.dp)
                                        .testTag("browser_refresh_button")
                                ) {
                                    Icon(
                                        imageVector = Icons.Rounded.Refresh,
                                        contentDescription = stringResource(id = R.string.smart_browser_refresh),
                                        modifier = Modifier.rotate(if (isLoading) refreshAngle else 0f)
                                    )
                                }

                                IconButton(
                                    onClick = {
                                        ExternalIntentHandler.shareText(context, currentUrl, pageTitle)
                                    },
                                    modifier = Modifier
                                        .size(40.dp)
                                        .testTag("browser_share_button")
                                ) {
                                    Icon(
                                        imageVector = Icons.Rounded.Share,
                                        contentDescription = stringResource(id = R.string.smart_browser_share)
                                    )
                                }

                                Box {
                                    IconButton(
                                        onClick = { showOverflowMenu = true },
                                        modifier = Modifier
                                            .size(40.dp)
                                            .testTag("browser_more_button")
                                    ) {
                                        Icon(
                                            imageVector = Icons.Rounded.MoreVert,
                                            contentDescription = stringResource(id = R.string.smart_browser_more)
                                        )
                                    }
                                    DropdownMenu(
                                        expanded = showOverflowMenu,
                                        onDismissRequest = { showOverflowMenu = false }
                                    ) {
                                        DropdownMenuItem(
                                            leadingIcon = { Icon(Icons.Rounded.ContentCopy, null) },
                                            text = { Text(stringResource(id = R.string.smart_action_copy_link)) },
                                            onClick = {
                                                showOverflowMenu = false
                                                TelefamClipboardManager.copyText(context, "URL", currentUrl)
                                                onShowToast(context.getString(R.string.feed_link_copied))
                                            }
                                        )
                                        DropdownMenuItem(
                                            leadingIcon = { Icon(Icons.AutoMirrored.Rounded.OpenInNew, null) },
                                            text = { Text(stringResource(id = R.string.smart_action_open_external)) },
                                            onClick = {
                                                showOverflowMenu = false
                                                ExternalIntentHandler.openExternalBrowser(context, currentUrl)
                                            }
                                        )
                                        DropdownMenuItem(
                                            leadingIcon = { Icon(Icons.Rounded.DesktopWindows, null) },
                                            text = { Text(if (desktopMode) "Mobile view" else "Desktop view") },
                                            onClick = {
                                                showOverflowMenu = false
                                                desktopMode = !desktopMode
                                                webViewRef?.let { wv ->
                                                    wv.settings.userAgentString = if (desktopMode) {
                                                        "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"
                                                    } else {
                                                        WebSettings.getDefaultUserAgent(context)
                                                    }
                                                    wv.settings.useWideViewPort = true
                                                    wv.settings.loadWithOverviewMode = desktopMode
                                                    wv.reload()
                                                }
                                            }
                                        )
                                    }
                                }
                            }

                            // Smooth animated loading progress bar below toolbar
                            Box(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .height(3.dp)
                                    .background(Color.Transparent)
                            ) {
                                if (isLoading) {
                                    Box(
                                        modifier = Modifier
                                            .fillMaxWidth(animatedProgress)
                                            .fillMaxHeight()
                                            .background(
                                                Brush.horizontalGradient(
                                                    listOf(
                                                        MaterialTheme.colorScheme.primary,
                                                        MaterialTheme.colorScheme.tertiary
                                                    )
                                                )
                                            )
                                    )
                                }
                            }
                        }
                    }

                    // Browser Viewport + Skeleton + Error View
                    Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
                        if (initialUri != null) {
                            AndroidView(
                                factory = { ctx ->
                                    WebView(ctx).apply {
                                        val cookieMgr = CookieManager.getInstance()
                                        cookieMgr.setAcceptCookie(true)
                                        cookieMgr.setAcceptThirdPartyCookies(this, true)

                                        settings.javaScriptEnabled = true
                                        settings.domStorageEnabled = true
                                        settings.loadsImagesAutomatically = true
                                        settings.useWideViewPort = true
                                        settings.loadWithOverviewMode = false
                                        settings.builtInZoomControls = true
                                        settings.displayZoomControls = false
                                        settings.allowFileAccess = false
                                        settings.allowContentAccess = false
                                        @Suppress("DEPRECATION")
                                        settings.allowFileAccessFromFileURLs = false
                                        @Suppress("DEPRECATION")
                                        settings.allowUniversalAccessFromFileURLs = false
                                        settings.setSupportMultipleWindows(false)
                                        settings.mixedContentMode = WebSettings.MIXED_CONTENT_COMPATIBILITY_MODE

                                        webChromeClient = object : WebChromeClient() {
                                            override fun onProgressChanged(view: WebView?, newProgress: Int) {
                                                progress = newProgress
                                                isLoading = newProgress < 100
                                                if (newProgress >= 85) {
                                                    hasInitialLoadCompleted = true
                                                }
                                            }

                                            override fun onReceivedTitle(view: WebView?, title: String?) {
                                                if (!title.isNullOrBlank()) {
                                                    pageTitle = title
                                                }
                                            }
                                        }

                                        webViewClient = object : WebViewClient() {
                                            override fun shouldOverrideUrlLoading(
                                                view: WebView?,
                                                request: WebResourceRequest?
                                            ): Boolean {
                                                val targetUri = request?.url ?: return true
                                                val raw = targetUri.toString()
                                                if (ExternalIntentHandler.isBlockedScheme(raw)) {
                                                    onShowToast("Blocked unsafe link")
                                                    return true
                                                }
                                                val scheme = targetUri.scheme?.lowercase().orEmpty()
                                                if (scheme == "https" || scheme == "http") {
                                                    return false
                                                }
                                                pendingExternalAppUri = targetUri
                                                return true
                                            }

                                            override fun onPageStarted(view: WebView?, url: String?, favicon: Bitmap?) {
                                                if (!url.isNullOrBlank() && !ExternalIntentHandler.isBlockedScheme(url)) {
                                                    currentUrl = url
                                                    addressInput = url
                                                    failedUrl = url
                                                }
                                                hasError = false
                                                isLoading = true
                                                canGoBack = view?.canGoBack() == true
                                                canGoForward = view?.canGoForward() == true
                                            }

                                            override fun onPageFinished(view: WebView?, url: String?) {
                                                if (!url.isNullOrBlank() && !ExternalIntentHandler.isBlockedScheme(url)) {
                                                    currentUrl = url
                                                    addressInput = url
                                                }
                                                isLoading = false
                                                hasInitialLoadCompleted = true
                                                canGoBack = view?.canGoBack() == true
                                                canGoForward = view?.canGoForward() == true
                                            }

                                            override fun onReceivedError(
                                                view: WebView?,
                                                request: WebResourceRequest?,
                                                error: WebResourceError?
                                            ) {
                                                if (request?.isForMainFrame == true) {
                                                    failedUrl = request.url?.toString() ?: currentUrl
                                                    hasError = true
                                                    isLoading = false
                                                }
                                            }
                                        }

                                        setDownloadListener { url, userAgent, contentDisposition, mimeType, _ ->
                                            if (!ExternalIntentHandler.isBlockedScheme(url)) {
                                                pendingDownload = PendingDownloadRequest(
                                                    url = url,
                                                    userAgent = userAgent,
                                                    contentDisposition = contentDisposition,
                                                    mimeType = mimeType
                                                )
                                            }
                                        }

                                        webViewRef = this
                                        loadUrl(validatedStartUrl)
                                    }
                                },
                                modifier = Modifier
                                    .fillMaxSize()
                                    .alpha(contentAlpha)
                            )
                        }

                        // Shimmering Skeleton while initial page loads
                        androidx.compose.animation.AnimatedVisibility(
                            visible = !hasInitialLoadCompleted && !hasError,
                            enter = fadeIn(tween(150)),
                            exit = fadeOut(tween(220))
                        ) {
                            BrowserSkeletonPlaceholder()
                        }

                        // Connection Error View preserving original URL
                        androidx.compose.animation.AnimatedVisibility(
                            visible = hasError,
                            enter = fadeIn(tween(200)),
                            exit = fadeOut(tween(150))
                        ) {
                            Box(
                                modifier = Modifier
                                    .fillMaxSize()
                                    .background(MaterialTheme.colorScheme.background)
                                    .padding(28.dp),
                                contentAlignment = Alignment.Center
                            ) {
                                Column(
                                    horizontalAlignment = Alignment.CenterHorizontally,
                                    verticalArrangement = Arrangement.spacedBy(12.dp),
                                    modifier = Modifier.widthIn(max = 360.dp)
                                ) {
                                    Box(
                                        modifier = Modifier
                                            .size(64.dp)
                                            .clip(CircleShape)
                                            .background(MaterialTheme.colorScheme.errorContainer),
                                        contentAlignment = Alignment.Center
                                    ) {
                                        Icon(
                                            imageVector = Icons.Rounded.PublicOff,
                                            contentDescription = null,
                                            tint = MaterialTheme.colorScheme.onErrorContainer,
                                            modifier = Modifier.size(30.dp)
                                        )
                                    }
                                    Text(
                                        text = stringResource(id = R.string.smart_browser_error_title),
                                        style = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.Bold)
                                    )
                                    Text(
                                        text = failedUrl,
                                        style = MaterialTheme.typography.bodySmall,
                                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                                        maxLines = 2,
                                        overflow = TextOverflow.Ellipsis
                                    )
                                    Spacer(modifier = Modifier.height(4.dp))
                                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                                        OutlinedButton(
                                            onClick = {
                                                ExternalIntentHandler.openExternalBrowser(context, failedUrl)
                                            }
                                        ) {
                                            Text(stringResource(id = R.string.smart_action_open_external))
                                        }
                                        Button(
                                            onClick = { loadValidatedAddress(failedUrl) },
                                            modifier = Modifier.testTag("browser_retry_button")
                                        ) {
                                            Text(stringResource(id = R.string.smart_browser_retry))
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    DisposableEffect(Unit) {
        onDispose {
            webViewRef?.stopLoading()
            webViewRef?.destroy()
            webViewRef = null
        }
    }

    pendingDownload?.let { dl ->
        AlertDialog(
            onDismissRequest = { pendingDownload = null },
            title = { Text(stringResource(id = R.string.smart_browser_download_title)) },
            text = {
                Text(
                    text = dl.url,
                    maxLines = 3,
                    overflow = TextOverflow.Ellipsis
                )
            },
            confirmButton = {
                Button(
                    onClick = {
                        pendingDownload = null
                        val started = ExternalIntentHandler.enqueueDownload(
                            context = context,
                            url = dl.url,
                            userAgent = dl.userAgent,
                            contentDisposition = dl.contentDisposition,
                            mimeType = dl.mimeType
                        )
                        onShowToast(if (started) "Download started" else "Download failed")
                    }
                ) {
                    Text(stringResource(id = R.string.smart_browser_download_confirm))
                }
            },
            dismissButton = {
                TextButton(onClick = { pendingDownload = null }) {
                    Text(stringResource(id = R.string.feed_cancel))
                }
            }
        )
    }

    pendingExternalAppUri?.let { extUri ->
        AlertDialog(
            onDismissRequest = { pendingExternalAppUri = null },
            title = { Text("Open external app?") },
            text = {
                Text(
                    text = extUri.toString(),
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis
                )
            },
            confirmButton = {
                Button(
                    onClick = {
                        pendingExternalAppUri = null
                        if (!ExternalIntentHandler.openExternalUriSafely(context, extUri)) {
                            onShowToast("No app available")
                        }
                    }
                ) {
                    Text("Open")
                }
            },
            dismissButton = {
                TextButton(onClick = { pendingExternalAppUri = null }) {
                    Text(stringResource(id = R.string.feed_cancel))
                }
            }
        )
    }
}

@Composable
private fun BrowserSkeletonPlaceholder() {
    val inf = rememberInfiniteTransition(label = "browser_skeleton")
    val alphaPulse by inf.animateFloat(
        initialValue = 0.35f,
        targetValue = 0.78f,
        animationSpec = infiniteRepeatable(tween(750), RepeatMode.Reverse),
        label = "skeleton_alpha"
    )
    val blockColor = MaterialTheme.colorScheme.surfaceVariant.copy(alpha = alphaPulse)
    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(MaterialTheme.colorScheme.background)
            .padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth(0.68f)
                .height(26.dp)
                .clip(RoundedCornerShape(8.dp))
                .background(blockColor)
        )
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(170.dp)
                .clip(RoundedCornerShape(14.dp))
                .background(blockColor)
        )
        repeat(4) { idx ->
            Box(
                modifier = Modifier
                    .fillMaxWidth(if (idx == 3) 0.55f else 0.94f)
                    .height(16.dp)
                    .clip(RoundedCornerShape(6.dp))
                    .background(blockColor)
            )
        }
    }
}
