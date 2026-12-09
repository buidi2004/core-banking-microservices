package com.senhong.bank.nativeapp.feature.qr

import android.Manifest
import android.content.pm.PackageManager
import android.util.Log
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.annotation.OptIn
import androidx.camera.core.Camera
import androidx.camera.core.CameraSelector
import androidx.camera.core.ExperimentalGetImage
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.Preview
import androidx.camera.core.UseCase
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.FlashOff
import androidx.compose.material.icons.rounded.FlashOn
import androidx.compose.material.icons.rounded.Group
import androidx.compose.material.icons.rounded.Image
import androidx.compose.material.icons.rounded.Keyboard
import androidx.compose.material.icons.rounded.QrCode2
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.content.ContextCompat
import androidx.lifecycle.compose.LocalLifecycleOwner
import com.google.mlkit.vision.barcode.BarcodeScannerOptions
import com.google.mlkit.vision.barcode.BarcodeScanning
import com.google.mlkit.vision.barcode.common.Barcode
import com.google.mlkit.vision.common.InputImage
import com.senhong.bank.core.data.repository.BeneficiaryItem
import com.senhong.bank.core.data.repository.TransferRepository
import com.senhong.bank.core.designsystem.components.LiquidGlassSurface
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.ekyc.qr.ParsedQrPayment
import com.senhong.bank.core.ekyc.qr.VietQrParser
import com.senhong.bank.core.model.AppResult
import com.senhong.ekyc_sdk.internal.SafeTaskExecutor
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicReference

private val QR_CYAN = Color(0xFF06B6D4)

/**
 * Màn Quét mã QR khớp 100% với `11_scan_qr.png` của bản Flutter:
 * - Top bar: Nút tròn trắng `×` + `Quét mã QR` + pill `Chuẩn Napas 24/7 & EMVCo` + đèn pin.
 * - 3-Tab Mode Pill (`VietQR 24/7`, `VNPAY-QR`, `Đăng nhập Web`).
 * - Khung viewfinder 4 góc L-bracket xanh cyan dày + tia laser quét chuyển động.
 * - Nhãn chuẩn thanh toán + chip người thụ hưởng đã lưu + Dock kính xám 4 nút ở đáy.
 */
@kotlin.OptIn(ExperimentalLayoutApi::class)
@Composable
fun ScanQrScreen(
    transferRepository: TransferRepository? = null,
    onQrParsed: (ParsedQrPayment) -> Unit,
    onOpenManualTransfer: () -> Unit = {},
    onOpenMyQr: () -> Unit = {},
    onOpenRequestTransfer: (() -> Unit)? = null,
    onClose: () -> Unit,
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val tokens = SenTheme.tokens
    var hasCameraPermission by remember {
        mutableStateOf(
            ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) ==
                PackageManager.PERMISSION_GRANTED,
        )
    }
    var torchEnabled by remember { mutableStateOf(false) }
    var boundCamera by remember { mutableStateOf<Camera?>(null) }
    var selectedMode by rememberSaveable { mutableIntStateOf(0) }
    var statusText by remember { mutableStateOf("Căn chỉnh mã VietQR / VNPAY-QR vào chính giữa khung hình") }
    var isDecoding by remember { mutableStateOf(false) }
    var resetScanNonce by remember { mutableIntStateOf(0) }
    var savedBeneficiaries by remember { mutableStateOf<List<BeneficiaryItem>>(emptyList()) }

    LaunchedEffect(transferRepository) {
        if (transferRepository != null) {
            when (val res = transferRepository.getBeneficiaries()) {
                is AppResult.Success -> savedBeneficiaries = res.data.take(6)
                is AppResult.Failure -> Unit
            }
        }
    }

    fun processDecodedQr(raw: String) {
        if (isDecoding) return
        scope.launch {
            isDecoding = true
            statusText = "Đang giải mã chuẩn VietQR / SenBank..."
            val serverDecoded = transferRepository?.scanOrDecodeQr(raw)
            val parsed = when {
                serverDecoded is AppResult.Success &&
                    (!serverDecoded.data.accountNumber.isBlank() || !serverDecoded.data.resolvedUserId.isNullOrBlank()) -> {
                    ParsedQrPayment(
                        rawPayload = raw,
                        recipientIdentifier = serverDecoded.data.accountNumber.ifBlank { serverDecoded.data.resolvedUserId.orEmpty() },
                        amount = serverDecoded.data.amount,
                        note = serverDecoded.data.purpose,
                    )
                }
                else -> VietQrParser.parse(raw)
            }
            if (parsed != null) {
                onQrParsed(parsed)
            } else {
                statusText = "Mã QR không phải chuẩn thanh toán VietQR / Sen Hồng"
                delay(1500L)
                resetScanNonce++
                isDecoding = false
            }
        }
    }

    val photoPickerLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.PickVisualMedia(),
    ) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        runCatching {
            val image = InputImage.fromFilePath(context, uri)
            val scanner = BarcodeScanning.getClient(
                BarcodeScannerOptions.Builder()
                    .setBarcodeFormats(Barcode.FORMAT_QR_CODE)
                    .build(),
            )
            scanner.process(image)
                .addOnSuccessListener { barcodes ->
                    val raw = barcodes.firstOrNull()?.rawValue
                    if (!raw.isNullOrBlank()) {
                        processDecodedQr(raw)
                    } else {
                        Toast.makeText(context, "Không tìm thấy mã QR hợp lệ trong ảnh đã chọn", Toast.LENGTH_SHORT).show()
                    }
                }
                .addOnFailureListener {
                    Toast.makeText(context, "Không thể đọc ảnh mã QR", Toast.LENGTH_SHORT).show()
                }
                .addOnCompleteListener {
                    scanner.close()
                }
        }.onFailure {
            Toast.makeText(context, "Không thể mở ảnh đã chọn", Toast.LENGTH_SHORT).show()
        }
    }

    val scanTransition = rememberInfiniteTransition(label = "qr_laser")
    val laserProgressState = scanTransition.animateFloat(
        initialValue = 0.08f,
        targetValue = 0.92f,
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 1900, easing = LinearEasing),
            repeatMode = RepeatMode.Reverse,
        ),
        label = "laser_y",
    )

    val permissionLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.RequestPermission(),
    ) { granted ->
        hasCameraPermission = granted
    }

    LaunchedEffect(Unit) {
        if (!hasCameraPermission) {
            permissionLauncher.launch(Manifest.permission.CAMERA)
        }
    }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .then(if (!hasCameraPermission) Modifier.background(Color.Black) else Modifier),
    ) {
        if (hasCameraPermission) {
            CameraQrPreview(
                resetNonce = resetScanNonce,
                onCameraBound = { boundCamera = it },
                onBarcodeRawValue = ::processDecodedQr,
            )
        } else {
            Box(
                modifier = Modifier.fillMaxSize().padding(24.dp),
                contentAlignment = Alignment.Center,
            ) {
                LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                    Column(
                        modifier = Modifier.padding(24.dp),
                        verticalArrangement = Arrangement.spacedBy(12.dp),
                        horizontalAlignment = Alignment.CenterHorizontally,
                    ) {
                        Text("Cần quyền Camera để quét VietQR", style = MaterialTheme.typography.titleMedium, color = tokens.textPrimary)
                        SenActionButton(
                            text = "Cấp quyền Camera",
                            onClick = { permissionLauncher.launch(Manifest.permission.CAMERA) },
                            modifier = Modifier.fillMaxWidth(),
                        )
                    }
                }
            }
        }

        Column(
            modifier = Modifier
                .fillMaxSize()
                .statusBarsPadding()
                .navigationBarsPadding()
                .padding(horizontal = 16.dp, vertical = 10.dp),
            verticalArrangement = Arrangement.SpaceBetween,
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            // Top Bar + 3-Tab Mode Pill
            Column(
                modifier = Modifier.fillMaxWidth(),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Box(
                        modifier = Modifier
                            .size(40.dp)
                            .clip(CircleShape)
                            .background(Color.White)
                            .clickable(onClick = onClose),
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(Icons.Rounded.Close, contentDescription = "Đóng", tint = Color(0xFF0F172A), modifier = Modifier.size(22.dp))
                    }
                    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Text("Quét mã QR", fontSize = 19.sp, fontWeight = FontWeight.Bold, color = Color.White)
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(12.dp))
                                .background(Color.Black.copy(alpha = 0.55f))
                                .border(0.75.dp, QR_CYAN.copy(alpha = 0.5f), RoundedCornerShape(12.dp))
                                .padding(horizontal = 10.dp, vertical = 3.dp),
                        ) {
                            Text("Chuẩn Napas 24/7 & EMVCo", fontSize = 10.5.sp, fontWeight = FontWeight.SemiBold, color = QR_CYAN)
                        }
                    }
                    IconButton(
                        onClick = {
                            val next = !torchEnabled
                            torchEnabled = next
                            boundCamera?.cameraControl?.enableTorch(next)
                        },
                    ) {
                        Icon(
                            imageVector = if (torchEnabled) Icons.Rounded.FlashOn else Icons.Rounded.FlashOff,
                            contentDescription = "Đèn pin",
                            tint = Color.White,
                        )
                    }
                }

                // 3-Tab Mode Pill
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(22.dp))
                        .background(Color.Black.copy(alpha = 0.55f))
                        .border(0.75.dp, Color.White.copy(alpha = 0.22f), RoundedCornerShape(22.dp))
                        .padding(4.dp),
                    horizontalArrangement = Arrangement.spacedBy(4.dp),
                ) {
                    listOf("VietQR 24/7", "VNPAY-QR", "Đăng nhập Web").forEachIndexed { idx, label ->
                        val active = idx == selectedMode
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .clip(RoundedCornerShape(18.dp))
                                .background(if (active) Color(0xFF0066CC) else Color.Transparent)
                                .clickable { selectedMode = idx }
                                .padding(vertical = 8.dp),
                            contentAlignment = Alignment.Center,
                        ) {
                            Text(
                                text = label,
                                fontSize = 12.sp,
                                fontWeight = if (active) FontWeight.Bold else FontWeight.Medium,
                                color = Color.White,
                                maxLines = 1,
                            )
                        }
                    }
                }
            }

            // Viewfinder with 4 Cyan L-brackets + Animated Laser Line (cached in drawWithCache -> 0 allocs/frame)
            Box(
                modifier = Modifier.size(246.dp),
                contentAlignment = Alignment.Center,
            ) {
                Spacer(
                    modifier = Modifier
                        .fillMaxSize()
                        .drawWithCache {
                            val corner = 34.dp.toPx()
                            val stroke = 4.dp.toPx()
                            val laserStroke = 3.dp.toPx()
                            val w = size.width
                            val h = size.height
                            val laserBrush = Brush.horizontalGradient(
                                colors = listOf(Color.Transparent, QR_CYAN, Color.Transparent),
                                startX = 12f,
                                endX = (w - 12f).coerceAtLeast(13f),
                            )

                            onDrawBehind {
                                // Top-left
                                drawLine(QR_CYAN, Offset(0f, 0f), Offset(corner, 0f), stroke, StrokeCap.Round)
                                drawLine(QR_CYAN, Offset(0f, 0f), Offset(0f, corner), stroke, StrokeCap.Round)
                                // Top-right
                                drawLine(QR_CYAN, Offset(w, 0f), Offset(w - corner, 0f), stroke, StrokeCap.Round)
                                drawLine(QR_CYAN, Offset(w, 0f), Offset(w, corner), stroke, StrokeCap.Round)
                                // Bottom-left
                                drawLine(QR_CYAN, Offset(0f, h), Offset(corner, h), stroke, StrokeCap.Round)
                                drawLine(QR_CYAN, Offset(0f, h), Offset(0f, h - corner), stroke, StrokeCap.Round)
                                // Bottom-right
                                drawLine(QR_CYAN, Offset(w, h), Offset(w - corner, h), stroke, StrokeCap.Round)
                                drawLine(QR_CYAN, Offset(w, h), Offset(w, h - corner), stroke, StrokeCap.Round)

                                // Animated laser beam
                                val y = h * laserProgressState.value
                                drawLine(
                                    brush = laserBrush,
                                    start = Offset(12f, y),
                                    end = Offset(w - 12f, y),
                                    strokeWidth = laserStroke,
                                    cap = StrokeCap.Round,
                                )
                            }
                        },
                )
            }

            // Helper Text + Badges + Saved Recipient + Bottom Glass Dock
            Column(
                modifier = Modifier.fillMaxWidth(),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    Icon(Icons.Rounded.QrCode2, contentDescription = null, tint = QR_CYAN, modifier = Modifier.size(18.dp))
                    Text(
                        text = statusText,
                        fontSize = 12.5.sp,
                        color = Color.White.copy(alpha = 0.92f),
                        textAlign = TextAlign.Center,
                    )
                }

                FlowRow(
                    horizontalArrangement = Arrangement.spacedBy(6.dp, Alignment.CenterHorizontally),
                    verticalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    listOf("• Napas 24/7", "• VietQR", "• VNPAY-QR", "• EMVCo QRCPS").forEach { badge ->
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(12.dp))
                                .background(Color.Black.copy(alpha = 0.55f))
                                .border(0.75.dp, Color.White.copy(alpha = 0.22f), RoundedCornerShape(12.dp))
                                .padding(horizontal = 9.dp, vertical = 4.dp),
                        ) {
                            Text(badge, fontSize = 10.5.sp, color = QR_CYAN, fontWeight = FontWeight.Medium)
                        }
                    }
                }

                // Saved recipient quick chips
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Text("Đã lưu:", fontSize = 11.5.sp, color = Color.White.copy(alpha = 0.78f))
                    if (savedBeneficiaries.isEmpty()) {
                        Text(
                            text = "Quét mã hoặc chọn Nhập STK",
                            fontSize = 11.5.sp,
                            color = Color.White.copy(alpha = 0.7f),
                        )
                    } else {
                        LazyRow(
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                            modifier = Modifier.weight(1f),
                        ) {
                            items(savedBeneficiaries, key = { it.id }) { ben ->
                                val identifier = ben.accountNumber
                                val initial = ben.name.trim().firstOrNull()?.uppercaseChar()?.toString() ?: "S"
                                Row(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(18.dp))
                                        .background(Color.Black.copy(alpha = 0.55f))
                                        .border(0.75.dp, Color.White.copy(alpha = 0.25f), RoundedCornerShape(18.dp))
                                        .clickable {
                                            onQrParsed(
                                                ParsedQrPayment(
                                                    rawPayload = identifier,
                                                    recipientIdentifier = identifier,
                                                    amount = null,
                                                    note = null,
                                                ),
                                            )
                                        }
                                        .padding(horizontal = 8.dp, vertical = 4.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                                ) {
                                    Box(
                                        modifier = Modifier.size(20.dp).clip(CircleShape).background(Color(0xFF0066CC)),
                                        contentAlignment = Alignment.Center,
                                    ) {
                                        Text(initial, fontSize = 10.sp, fontWeight = FontWeight.Bold, color = Color.White)
                                    }
                                    Text(ben.name, fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold, color = Color.White)
                                }
                            }
                        }
                    }
                }

                // Bottom Floating Grey Glass Dock (4 actions)
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(22.dp))
                        .background(Color(0xCC6B7280))
                        .border(0.75.dp, Color.White.copy(alpha = 0.35f), RoundedCornerShape(22.dp))
                        .padding(vertical = 10.dp, horizontal = 8.dp),
                    horizontalArrangement = Arrangement.SpaceEvenly,
                ) {
                    QrDockAction(Icons.Rounded.Image, "Thư viện ảnh") {
                        photoPickerLauncher.launch(
                            PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly),
                        )
                    }
                    QrDockAction(Icons.Rounded.Keyboard, "Nhập STK", onOpenManualTransfer)
                    QrDockAction(Icons.Rounded.QrCode2, "QR của tôi", onOpenMyQr)
                    QrDockAction(Icons.Rounded.Group, "Chia tiền") {
                        (onOpenRequestTransfer ?: onOpenManualTransfer).invoke()
                    }
                }
            }
        }
    }
}

@Composable
private fun QrDockAction(icon: ImageVector, label: String, onClick: () -> Unit) {
    Column(
        modifier = Modifier
            .clip(RoundedCornerShape(12.dp))
            .clickable(onClick = onClick)
            .padding(horizontal = 8.dp, vertical = 4.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        Icon(icon, contentDescription = label, tint = Color.White, modifier = Modifier.size(22.dp))
        Text(label, fontSize = 11.sp, fontWeight = FontWeight.Medium, color = Color.White)
    }
}

@OptIn(ExperimentalGetImage::class)
@Composable
private fun CameraQrPreview(
    resetNonce: Int,
    onCameraBound: (Camera) -> Unit,
    onBarcodeRawValue: (String) -> Unit,
) {
    val lifecycleOwner = LocalLifecycleOwner.current
    val analyzerExecutor = remember { SafeTaskExecutor.newDaemonSingleThreadExecutor("qr-scanner-analysis") }
    val handled = remember { AtomicBoolean(false) }
    val disposed = remember { AtomicBoolean(false) }
    val boundUseCases = remember { AtomicReference<Pair<ProcessCameraProvider, Array<UseCase>>?>(null) }
    LaunchedEffect(resetNonce) {
        handled.set(false)
    }
    val scanner = remember {
        BarcodeScanning.getClient(
            BarcodeScannerOptions.Builder()
                .setBarcodeFormats(Barcode.FORMAT_QR_CODE)
                .build(),
        )
    }

    DisposableEffect(Unit) {
        onDispose {
            disposed.set(true)
            boundUseCases.getAndSet(null)?.let { (provider, useCases) ->
                runCatching { provider.unbind(*useCases) }
            }
            scanner.close()
            analyzerExecutor.shutdown()
        }
    }

    AndroidView(
        modifier = Modifier.fillMaxSize(),
        factory = { ctx ->
            val previewView = PreviewView(ctx).apply {
                layoutParams = android.view.ViewGroup.LayoutParams(
                    android.view.ViewGroup.LayoutParams.MATCH_PARENT,
                    android.view.ViewGroup.LayoutParams.MATCH_PARENT,
                )
                implementationMode = PreviewView.ImplementationMode.PERFORMANCE
                scaleType = PreviewView.ScaleType.FILL_CENTER
                setBackgroundColor(android.graphics.Color.TRANSPARENT)
            }
            val providerFuture = ProcessCameraProvider.getInstance(ctx)
            providerFuture.addListener(
                {
                    runCatching {
                        if (!disposed.get()) {
                            val cameraProvider = providerFuture.get()
                            if (!disposed.get()) {
                                val preview = Preview.Builder().build().also {
                                    it.surfaceProvider = previewView.surfaceProvider
                                }
                                val analysis = ImageAnalysis.Builder()
                                    .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                                    .build()
                                    .also { imageAnalysis ->
                                        val safeExec = SafeTaskExecutor.wrap(analyzerExecutor)
                                        imageAnalysis.setAnalyzer(safeExec) { imageProxy ->
                                            val mediaImage = imageProxy.image
                                            if (mediaImage == null || handled.get() || disposed.get()) {
                                                imageProxy.close()
                                                return@setAnalyzer
                                            }
                                            val task = runCatching {
                                                val inputImage = InputImage.fromMediaImage(
                                                    mediaImage,
                                                    imageProxy.imageInfo.rotationDegrees,
                                                )
                                                scanner.process(inputImage)
                                            }.getOrNull()
                                            if (task == null) {
                                                imageProxy.close()
                                                return@setAnalyzer
                                            }
                                            task.addOnSuccessListener(safeExec) { barcodes ->
                                                val raw = barcodes.firstOrNull()?.rawValue
                                                if (!raw.isNullOrBlank() && !disposed.get() && handled.compareAndSet(false, true)) {
                                                    ContextCompat.getMainExecutor(ctx).execute {
                                                        if (!disposed.get()) onBarcodeRawValue(raw)
                                                    }
                                                }
                                            }.addOnCompleteListener(safeExec) {
                                                runCatching { imageProxy.close() }
                                            }
                                        }
                                    }

                                cameraProvider.unbindAll()
                                val useCases = arrayOf<UseCase>(preview, analysis)
                                val camera = cameraProvider.bindToLifecycle(
                                    lifecycleOwner,
                                    CameraSelector.DEFAULT_BACK_CAMERA,
                                    preview,
                                    analysis,
                                )
                                boundUseCases.set(cameraProvider to useCases)
                                if (disposed.get()) {
                                    boundUseCases.getAndSet(null)?.let { (provider, bound) ->
                                        runCatching { provider.unbind(*bound) }
                                    }
                                } else {
                                    onCameraBound(camera)
                                }
                            }
                        }
                    }.onFailure { err ->
                        Log.e("SenQrCam", "Bind QR camera failed", err)
                    }
                },
                ContextCompat.getMainExecutor(ctx),
            )
            previewView
        },
    )
}
