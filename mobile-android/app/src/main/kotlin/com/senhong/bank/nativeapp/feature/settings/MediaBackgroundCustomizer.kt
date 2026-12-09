package com.senhong.bank.nativeapp.feature.settings

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.CameraAlt
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.PhotoLibrary
import androidx.compose.material.icons.rounded.RestartAlt
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import coil.compose.AsyncImage
import coil.request.ImageRequest
import coil.size.Precision
import com.senhong.bank.core.designsystem.components.LiquidGlassSurface
import com.senhong.bank.core.designsystem.components.softPressScale
import com.senhong.bank.core.designsystem.kits.SenAssetImage
import com.senhong.bank.core.designsystem.kits.SenMediaPaths
import com.senhong.bank.core.designsystem.theme.SenTheme
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.io.FileOutputStream

@Immutable
data class BackdropPresetOption(
    val id: String,
    val title: String,
    val subtitle: String,
    val linkedThemePresetId: String? = null,
)

object SenBackdropCatalog {
    val heroBannerOptions: List<BackdropPresetOption> = listOf(
        BackdropPresetOption("tropical_beach", "Biển Nhiệt Đới", "Xanh biển nắng vàng · Sen Hồng Classic", "sen_sapphire"),
        BackdropPresetOption("crimson_forest", "Rừng Đỏ Hoàng Hôn", "Sắc đỏ son · Hào khí Việt Nam", "vietnam_crimson"),
        BackdropPresetOption("emerald_forest", "Rừng Ngọc Bích", "Xanh ngọc sâu · Ngọc bích Hạ Long", "halong_emerald"),
        BackdropPresetOption("amber_sunset", "Hoàng Hôn Hoàng Kim", "Vàng hổ phách · Hoàng Kim Sen Vàng", "lotus_amber"),
        BackdropPresetOption("violet_sakura", "Anh Đào Hoàng Hôn Tím", "Tím mộng mơ · Tím Tràng An", "trang_an_violet"),
        BackdropPresetOption("obsidian_peak", "Đỉnh Đêm Obsidian", "Đêm than chì · Obsidian Thanh Lịch", "obsidian_slate"),
        BackdropPresetOption("crimson_aura", "Đêm Đỏ Hào Quang", "Nền đen tuyền · Hào quang đỏ chế độ tối"),
        BackdropPresetOption("senbank_festival", "Lễ hội SenBank", "Tòa nhà Sen Hồng & hoa sen vàng"),
        BackdropPresetOption("vietnam_spirit", "Hào khí Việt Nam", "Kỳ đài Hà Nội, Cầu Rồng & Landmark 81"),
        BackdropPresetOption("halong_bay", "Vịnh Hạ Long", "Di sản thiên nhiên thế giới · Quảng Ninh"),
        BackdropPresetOption("trang_an", "Non nước Tràng An", "Danh thắng di sản · Ninh Bình"),
        BackdropPresetOption("golden_bridge", "Cầu Vàng Bà Nà", "Kỳ quan trên mây · Đà Nẵng"),
        BackdropPresetOption("sapa_terraces", "Ruộng bậc thang Sa Pa", "Sắc xanh Tây Bắc · Lào Cai"),
    )

    val loginBgOptions: List<BackdropPresetOption> = listOf(
        BackdropPresetOption("tropical_beach", "Biển Nhiệt Đới", "Xanh biển nắng vàng · Sen Hồng Classic", "sen_sapphire"),
        BackdropPresetOption("crimson_forest", "Rừng Đỏ Hoàng Hôn", "Sắc đỏ son · Hào khí Việt Nam", "vietnam_crimson"),
        BackdropPresetOption("emerald_forest", "Rừng Ngọc Bích", "Xanh ngọc sâu · Ngọc bích Hạ Long", "halong_emerald"),
        BackdropPresetOption("amber_sunset", "Hoàng Hôn Hoàng Kim", "Vàng hổ phách · Hoàng Kim Sen Vàng", "lotus_amber"),
        BackdropPresetOption("violet_sakura", "Anh Đào Hoàng Hôn Tím", "Tím mộng mơ · Tím Tràng An", "trang_an_violet"),
        BackdropPresetOption("obsidian_peak", "Đỉnh Đêm Obsidian", "Đêm than chì · Obsidian Thanh Lịch", "obsidian_slate"),
        BackdropPresetOption("crimson_aura", "Đêm Đỏ Hào Quang", "Nền đen tuyền · Hào quang đỏ chế độ tối"),
        BackdropPresetOption("glass_liquid", "Kính Liquid Glass", "Nền kính hoa sen SenBank"),
        BackdropPresetOption("senbank_festival", "Lễ hội SenBank", "Tòa nhà Sen Hồng & sen vàng"),
        BackdropPresetOption("vietnam_spirit", "Hào khí Việt Nam", "Kỳ đài, Cầu Rồng, Landmark 81"),
        BackdropPresetOption("halong_bay", "Vịnh Hạ Long", "Di sản thiên nhiên thế giới"),
        BackdropPresetOption("trang_an", "Non nước Tràng An", "Danh thắng di sản · Ninh Bình"),
        BackdropPresetOption("golden_bridge", "Cầu Vàng Bà Nà", "Kỳ quan trên mây · Đà Nẵng"),
        BackdropPresetOption("sapa_terraces", "Ruộng bậc thang Sa Pa", "Sắc xanh Tây Bắc · Lào Cai"),
    )

    fun resolveHeroDisplayLabel(heroBannerId: String, customPath: String?): String {
        if (heroBannerId == "custom" && !customPath.isNullOrBlank() && File(customPath).exists()) {
            return "Ảnh tùy chỉnh từ thiết bị"
        }
        return heroBannerOptions.firstOrNull { it.id == heroBannerId }?.title ?: "Biển Nhiệt Đới"
    }

    fun resolveLoginDisplayLabel(loginBgId: String, customPath: String?): String {
        if (loginBgId == "custom" && !customPath.isNullOrBlank() && File(customPath).exists()) {
            return "Ảnh tùy chỉnh từ thiết bị"
        }
        return loginBgOptions.firstOrNull { it.id == loginBgId }?.title ?: "Biển Nhiệt Đới"
    }
}

private val CRIMSON_AURA_THUMB_BRUSH = Brush.verticalGradient(
    colorStops = arrayOf(
        0.0f to Color(0xFF000000),
        0.45f to Color(0xFF140000),
        0.82f to Color(0xFF800002),
        1.0f to Color(0xFF280001),
    ),
)

@Composable
fun BackdropPresetSurface(
    id: String,
    customFilePath: String?,
    isHeroMode: Boolean,
    modifier: Modifier = Modifier,
    maxWidthPx: Int = 480,
    maxHeightPx: Int = 360,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val hasCustomFile = remember(customFilePath) {
        !customFilePath.isNullOrBlank() && File(customFilePath).exists()
    }
    when {
        id == "custom" && !customFilePath.isNullOrBlank() && hasCustomFile -> {
            val customReq = remember(customFilePath, maxWidthPx, maxHeightPx, context) {
                ImageRequest.Builder(context)
                    .data(File(customFilePath))
                    .size(maxWidthPx, maxHeightPx)
                    .precision(Precision.INEXACT)
                    .crossfade(false)
                    .build()
            }
            AsyncImage(
                model = customReq,
                contentDescription = "Ảnh tùy chỉnh",
                contentScale = ContentScale.Crop,
                modifier = modifier,
            )
        }
        id == "crimson_aura" -> {
            Spacer(
                modifier = modifier.drawWithCache {
                    val w = size.width.coerceAtLeast(1f)
                    val h = size.height.coerceAtLeast(1f)
                    val center = Offset(w * 0.50f, h * 0.28f)
                    val radius = (w * 0.72f).coerceAtLeast(1f)
                    val orbBrush = Brush.radialGradient(
                        colors = listOf(Color(0x88FB0208), Color(0x33800002), Color.Transparent),
                        center = center,
                        radius = radius,
                    )
                    onDrawBehind {
                        drawRect(brush = CRIMSON_AURA_THUMB_BRUSH)
                        drawCircle(brush = orbBrush, radius = radius, center = center)
                    }
                },
            )
        }
        !isHeroMode && id == "glass_liquid" -> {
            Box(
                modifier = modifier.background(
                    Brush.verticalGradient(
                        listOf(
                            tokens.balanceCardColors.first(),
                            tokens.balanceCardColors.getOrElse(1) { tokens.brandPrimary },
                        ),
                    ),
                ),
            )
        }
        else -> {
            val assetRel = if (isHeroMode) {
                SenMediaPaths.heroBannerForPreset(id)
            } else {
                SenMediaPaths.loginBackgroundForPreset(id)
            }
            SenAssetImage(
                relativePath = assetRel,
                contentDescription = null,
                contentScale = ContentScale.Crop,
                modifier = modifier,
                maxWidthPx = maxWidthPx,
                maxHeightPx = maxHeightPx,
            )
        }
    }
}

/**
 * Đọc, nén xuống giới hạn an toàn (tối đa 1600px / 15MB nguồn) và lưu cục bộ ảnh tùy chỉnh
 * dùng chung cho cả Hero Banner Trang chủ và Hình nền Màn Đăng nhập.
 */
suspend fun saveCustomBackdropImageFromUri(
    context: Context,
    uri: Uri,
    outputFileName: String,
    maxWidth: Int = 1600,
    maxHeight: Int = 2560,
): String? = withContext(Dispatchers.IO) {
    runCatching {
        val resolver = context.contentResolver
        val rawBytes = resolver.openInputStream(uri)?.use { it.readBytes() } ?: return@withContext null
        if (rawBytes.isEmpty() || rawBytes.size > 15 * 1024 * 1024) return@withContext null

        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(rawBytes, 0, rawBytes.size, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return@withContext null

        var sampleSize = 1
        while (bounds.outWidth / sampleSize > maxWidth || bounds.outHeight / sampleSize > maxHeight) {
            sampleSize *= 2
        }
        val decoded = BitmapFactory.decodeByteArray(
            rawBytes,
            0,
            rawBytes.size,
            BitmapFactory.Options().apply { inSampleSize = sampleSize },
        ) ?: return@withContext null

        val outFile = File(context.filesDir, outputFileName)
        FileOutputStream(outFile).use { fos ->
            decoded.compress(Bitmap.CompressFormat.JPEG, 90, fos)
        }
        decoded.recycle()
        outFile.absolutePath
    }.getOrNull()
}

@Immutable
data class MediaCustomizerConfig(
    val activeId: String,
    val customPath: String?,
    val isHeroMode: Boolean,
    val outputFileName: String,
    val statusTitle: String,
    val statusSubtitle: String,
    val presetsHeaderLabel: String,
    val presets: List<BackdropPresetOption>,
    val customAppliedFeedback: String,
    val defaultPresetId: String = "tropical_beach",
    val onSelectPreset: (BackdropPresetOption) -> Unit,
    val onSaveCustomPath: (String) -> Unit,
    val onClearCustomPath: () -> Unit,
    val onResetDefault: () -> Unit,
)

/**
 * Thẻ tùy biến ảnh nền/banner dùng lại (khớp 1-1 `MediaBackgroundCustomizerCard` Flutter):
 * chọn từ thư viện thiết bị, chụp ảnh mới bằng Camera, quản lý ảnh đã lưu, khôi phục mặc định
 * và lưới các mẫu tích hợp sẵn của SenBank.
 */
@Composable
fun MediaBackgroundCustomizerCard(
    config: MediaCustomizerConfig,
    modifier: Modifier = Modifier,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val haptics = LocalHapticFeedback.current

    var isPicking by remember { mutableStateOf(false) }
    var feedbackMessage by remember { mutableStateOf<String?>(null) }
    var feedbackIsError by remember { mutableStateOf(false) }
    var pendingCameraUri by remember { mutableStateOf<Uri?>(null) }

    val hasValidCustom = remember(config.customPath) {
        !config.customPath.isNullOrBlank() && File(config.customPath).exists()
    }
    val isCustomActive = config.activeId == "custom" && hasValidCustom
    val isDefault = config.activeId == config.defaultPresetId

    val galleryLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.PickVisualMedia(),
    ) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        scope.launch {
            isPicking = true
            val maxW = if (config.isHeroMode) 1600 else 1440
            val maxH = if (config.isHeroMode) 1000 else 2560
            val saved = saveCustomBackdropImageFromUri(
                context = context,
                uri = uri,
                outputFileName = config.outputFileName,
                maxWidth = maxW,
                maxHeight = maxH,
            )
            isPicking = false
            if (saved != null) {
                config.onSaveCustomPath(saved)
                feedbackMessage = config.customAppliedFeedback
                feedbackIsError = false
            } else {
                feedbackMessage = "Ảnh không hợp lệ hoặc vượt quá kích thước 15 MB."
                feedbackIsError = true
            }
        }
    }

    val cameraLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.TakePicture(),
    ) { success ->
        val uri = pendingCameraUri ?: return@rememberLauncherForActivityResult
        if (!success) return@rememberLauncherForActivityResult
        scope.launch {
            isPicking = true
            val maxW = if (config.isHeroMode) 1600 else 1440
            val maxH = if (config.isHeroMode) 1000 else 2560
            val saved = saveCustomBackdropImageFromUri(
                context = context,
                uri = uri,
                outputFileName = config.outputFileName,
                maxWidth = maxW,
                maxHeight = maxH,
            )
            isPicking = false
            if (saved != null) {
                config.onSaveCustomPath(saved)
                feedbackMessage = config.customAppliedFeedback
                feedbackIsError = false
            } else {
                feedbackMessage = "Không thể lưu ảnh chụp từ Camera."
                feedbackIsError = true
            }
        }
    }

    fun launchCameraCapture() {
        val tempFile = File(context.cacheDir, "camera_${config.outputFileName}_${System.currentTimeMillis()}.jpg")
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", tempFile)
        pendingCameraUri = uri
        cameraLauncher.launch(uri)
    }

    val cameraPermLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.RequestPermission(),
    ) { granted ->
        if (granted) {
            launchCameraCapture()
        } else {
            feedbackMessage = "Cần cấp quyền Camera để chụp ảnh nền."
            feedbackIsError = true
        }
    }

    LiquidGlassSurface(
        modifier = modifier.fillMaxWidth(),
        shape = RoundedCornerShape(22.dp),
    ) {
        Column(
            modifier = Modifier.padding(14.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            // Trạng thái hiện tại + nút Khôi phục mặc định
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Column(
                    modifier = Modifier.weight(1f),
                    verticalArrangement = Arrangement.spacedBy(2.dp),
                ) {
                    Text(
                        text = config.statusTitle,
                        fontSize = 13.5.sp,
                        fontWeight = FontWeight.Bold,
                        color = tokens.textPrimary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                    Text(
                        text = config.statusSubtitle,
                        fontSize = 11.5.sp,
                        color = tokens.textSecondary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
                if (!isDefault) {
                    Spacer(modifier = Modifier.width(8.dp))
                    Row(
                        modifier = Modifier
                            .clip(RoundedCornerShape(10.dp))
                            .background(tokens.buttonSecondaryBg)
                            .clickable {
                                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                config.onResetDefault()
                                feedbackMessage = "Đã khôi phục mẫu mặc định!"
                                feedbackIsError = false
                            }
                            .padding(horizontal = 10.dp, vertical = 6.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(4.dp),
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.RestartAlt,
                            contentDescription = null,
                            tint = tokens.brandPrimary,
                            modifier = Modifier.size(14.dp),
                        )
                        Text(
                            text = "Mặc định",
                            fontSize = 11.5.sp,
                            fontWeight = FontWeight.Bold,
                            color = tokens.brandPrimary,
                        )
                    }
                }
            }

            // 2 nút lấy ảnh từ thiết bị: Thư viện + Camera
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Row(
                    modifier = Modifier
                        .weight(1f)
                        .heightIn(min = 44.dp)
                        .softPressScale(pressedScale = 0.96f)
                        .clip(RoundedCornerShape(12.dp))
                        .background(tokens.buttonPrimaryBg)
                        .clickable(enabled = !isPicking) {
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            galleryLauncher.launch(
                                PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly),
                            )
                        }
                        .padding(horizontal = 10.dp, vertical = 10.dp),
                    horizontalArrangement = Arrangement.Center,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    if (isPicking) {
                        CircularProgressIndicator(modifier = Modifier.size(16.dp), strokeWidth = 2.dp, color = tokens.buttonPrimaryFg)
                    } else {
                        Icon(Icons.Rounded.PhotoLibrary, contentDescription = null, tint = tokens.buttonPrimaryFg, modifier = Modifier.size(17.dp))
                    }
                    Spacer(modifier = Modifier.width(6.dp))
                    Text(
                        text = "Tải từ thiết bị",
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.Bold,
                        color = tokens.buttonPrimaryFg,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                }

                Row(
                    modifier = Modifier
                        .weight(1f)
                        .heightIn(min = 44.dp)
                        .softPressScale(pressedScale = 0.96f)
                        .clip(RoundedCornerShape(12.dp))
                        .background(tokens.buttonSecondaryBg)
                        .border(0.75.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(12.dp))
                        .clickable(enabled = !isPicking) {
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            val granted = ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) ==
                                PackageManager.PERMISSION_GRANTED
                            if (granted) {
                                launchCameraCapture()
                            } else {
                                cameraPermLauncher.launch(Manifest.permission.CAMERA)
                            }
                        }
                        .padding(horizontal = 10.dp, vertical = 10.dp),
                    horizontalArrangement = Arrangement.Center,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(Icons.Rounded.CameraAlt, contentDescription = null, tint = tokens.textPrimary, modifier = Modifier.size(17.dp))
                    Spacer(modifier = Modifier.width(6.dp))
                    Text(
                        text = "Chụp ảnh mới",
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.Bold,
                        color = tokens.textPrimary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
            }

            feedbackMessage?.let { msg ->
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(10.dp))
                        .background(if (feedbackIsError) Color(0xFF991B1B) else Color(0xFF065F46))
                        .padding(horizontal = 12.dp, vertical = 8.dp),
                ) {
                    Text(msg, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Color.White)
                }
            }

            // Ảnh tùy chỉnh đã lưu từ thiết bị
            val customFilePath = config.customPath
            if (hasValidCustom && !customFilePath.isNullOrBlank()) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(14.dp))
                        .background(if (isCustomActive) tokens.brandPrimary.copy(alpha = 0.12f) else tokens.buttonSecondaryBg)
                        .border(
                            width = if (isCustomActive) 1.5.dp else 0.75.dp,
                            color = if (isCustomActive) tokens.brandPrimary else tokens.surfaceHairlineBorder,
                            shape = RoundedCornerShape(14.dp),
                        )
                        .clickable {
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            config.onSaveCustomPath(customFilePath)
                            feedbackMessage = "Đã áp dụng ảnh tùy chỉnh từ thiết bị!"
                            feedbackIsError = false
                        }
                        .padding(10.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    val savedThumbReq = remember(customFilePath, context) {
                        ImageRequest.Builder(context)
                            .data(File(customFilePath))
                            .size(160, 160)
                            .precision(Precision.INEXACT)
                            .crossfade(false)
                            .build()
                    }
                    AsyncImage(
                        model = savedThumbReq,
                        contentDescription = "Ảnh đã tải lên từ thiết bị",
                        contentScale = ContentScale.Crop,
                        modifier = Modifier
                            .size(56.dp)
                            .clip(RoundedCornerShape(10.dp)),
                    )
                    Column(
                        modifier = Modifier.weight(1f),
                        verticalArrangement = Arrangement.spacedBy(2.dp),
                    ) {
                        Text(
                            text = "Ảnh đã tải lên từ thiết bị",
                            fontSize = 13.sp,
                            fontWeight = FontWeight.Bold,
                            color = tokens.textPrimary,
                        )
                        Text(
                            text = if (isCustomActive) "Đang sử dụng hiện tại" else "Chạm để áp dụng lại ảnh này",
                            fontSize = 11.5.sp,
                            color = if (isCustomActive) tokens.brandPrimary else tokens.textSecondary,
                        )
                    }
                    Box(
                        modifier = Modifier
                            .size(34.dp)
                            .clip(CircleShape)
                            .background(tokens.financialDebit.copy(alpha = 0.12f))
                            .clickable {
                                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                config.onClearCustomPath()
                                feedbackMessage = "Đã xóa ảnh tải lên tùy chỉnh."
                                feedbackIsError = false
                            },
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.DeleteOutline,
                            contentDescription = "Xóa ảnh tùy chỉnh",
                            tint = tokens.financialDebit,
                            modifier = Modifier.size(18.dp),
                        )
                    }
                }
            }

            // Tiêu đề lưới các mẫu sẵn có của SenBank
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                Icon(Icons.Rounded.AutoAwesome, contentDescription = null, tint = tokens.brandPrimary, modifier = Modifier.size(15.dp))
                Text(
                    text = config.presetsHeaderLabel,
                    fontSize = 11.5.sp,
                    fontWeight = FontWeight.Bold,
                    color = tokens.textSecondary,
                    letterSpacing = 0.4.sp,
                )
            }

            // Lưới 2 cột ảnh mẫu (tỷ lệ 16:9 cho Hero hoặc 4:5 cho Login)
            val aspect = if (config.isHeroMode) 16f / 9f else 4f / 3f
            config.presets.chunked(2).forEach { pair ->
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    pair.forEach { preset ->
                        val selected = !isCustomActive && config.activeId == preset.id
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .aspectRatio(aspect)
                                .softPressScale(pressedScale = 0.97f)
                                .clip(RoundedCornerShape(14.dp))
                                .border(
                                    width = if (selected) 2.dp else 0.75.dp,
                                    color = if (selected) tokens.brandPrimary else tokens.surfaceHairlineBorder,
                                    shape = RoundedCornerShape(14.dp),
                                )
                                .clickable {
                                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                    config.onSelectPreset(preset)
                                    feedbackMessage = "Đã áp dụng \"${preset.title}\"!"
                                    feedbackIsError = false
                                },
                        ) {
                            BackdropPresetSurface(
                                id = preset.id,
                                customFilePath = null,
                                isHeroMode = config.isHeroMode,
                                modifier = Modifier.fillMaxSize(),
                            )
                            Box(
                                modifier = Modifier
                                    .fillMaxSize()
                                    .background(
                                        Brush.verticalGradient(
                                            colorStops = arrayOf(
                                                0.35f to Color.Transparent,
                                                1.0f to Color.Black.copy(alpha = 0.78f),
                                            ),
                                        ),
                                    ),
                            )
                            if (selected) {
                                Box(
                                    modifier = Modifier
                                        .align(Alignment.TopEnd)
                                        .padding(6.dp)
                                        .size(22.dp)
                                        .clip(CircleShape)
                                        .background(tokens.brandPrimary),
                                    contentAlignment = Alignment.Center,
                                ) {
                                    Icon(Icons.Rounded.Check, contentDescription = null, tint = Color.White, modifier = Modifier.size(14.dp))
                                }
                            } else if (preset.id == config.defaultPresetId) {
                                Box(
                                    modifier = Modifier
                                        .align(Alignment.TopStart)
                                        .padding(6.dp)
                                        .clip(RoundedCornerShape(6.dp))
                                        .background(Color.Black.copy(alpha = 0.56f))
                                        .padding(horizontal = 6.dp, vertical = 2.dp),
                                ) {
                                    Text("Mặc định", fontSize = 9.5.sp, fontWeight = FontWeight.Bold, color = Color.White)
                                }
                            }
                            Column(
                                modifier = Modifier
                                    .align(Alignment.BottomStart)
                                    .fillMaxWidth()
                                    .padding(horizontal = 8.dp, vertical = 7.dp),
                            ) {
                                Text(
                                    text = preset.title,
                                    fontSize = 12.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = Color.White,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                )
                                Text(
                                    text = preset.subtitle,
                                    fontSize = 10.sp,
                                    color = Color.White.copy(alpha = 0.80f),
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                )
                            }
                        }
                    }
                    if (pair.size == 1) Spacer(modifier = Modifier.weight(1f))
                }
            }
        }
    }
}
