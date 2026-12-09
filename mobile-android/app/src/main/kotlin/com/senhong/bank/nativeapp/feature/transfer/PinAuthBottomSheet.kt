package com.senhong.bank.nativeapp.feature.transfer

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Send
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Error
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.senhong.bank.core.designsystem.components.CustomPinNumpad
import com.senhong.bank.core.designsystem.components.PinDotsIndicator
import com.senhong.bank.core.designsystem.theme.BeVietnamProFontFamily
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.withTabularFigures

/**
 * Modal xác thực PIN trượt từ dưới lên khớp 1-1 `PinAuthBottomSheet` (`pin_auth_bottom_sheet.dart`):
 * - Nền kem ấm `#FFFFFDF9` (hoặc dark OLED tương ứng), bo góc trên `30.dp`, drag handle `40×4dp`.
 * - Header căn giữa `Xác Thực PIN` + nút đóng `44×44dp`.
 * - Pill tóm tắt giao dịch (`150.000 đ → NGUYEN VAN B`).
 * - `PinDotsIndicator` 6 chấm phát sáng + link `Quên mã PIN giao dịch? Cấp lại mã PIN`.
 * - `CustomPinNumpad` ở vùng ngón cái dưới đáy sheet + vòng quay loading khi ký số giao dịch.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PinAuthBottomSheet(
    pin: String,
    isSubmitting: Boolean,
    errorMessage: String?,
    summaryText: String,
    onPinDigit: (Char) -> Unit,
    onPinBackspace: () -> Unit,
    onBiometricPressed: () -> Unit,
    onForgotPin: () -> Unit,
    onDismiss: () -> Unit,
    errorActionLabel: String? = null,
    onErrorAction: (() -> Unit)? = null,
) {
    val tokens = SenTheme.tokens
    val sheetState = rememberModalBottomSheetState(
        skipPartiallyExpanded = true,
        confirmValueChange = { !isSubmitting },
    )
    val sheetBg = if (tokens.isDark) Color(0xFF140709) else Color(0xFFFFFDF9)
    val primaryText = if (tokens.isDark) Color.White else Color(0xFF0F172A)
    val secondaryText = if (tokens.isDark) Color.White.copy(alpha = 0.72f) else Color(0xFF475569)

    ModalBottomSheet(
        onDismissRequest = { if (!isSubmitting) onDismiss() },
        sheetState = sheetState,
        containerColor = sheetBg,
        shape = RoundedCornerShape(topStart = 30.dp, topEnd = 30.dp),
        dragHandle = {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 12.dp, bottom = 6.dp),
                contentAlignment = Alignment.Center,
            ) {
                Box(
                    modifier = Modifier
                        .size(width = 40.dp, height = 4.dp)
                        .clip(RoundedCornerShape(2.dp))
                        .background(Color(0xFFD0C5B4)),
                )
            }
        },
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding(),
        ) {
            // Header với nút đóng 44×44dp chuẩn Apple HIG
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(start = 20.dp, top = 2.dp, end = 10.dp, bottom = 4.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Spacer(modifier = Modifier.width(44.dp))
                Text(
                    text = "Xác Thực PIN",
                    textAlign = TextAlign.Center,
                    fontFamily = BeVietnamProFontFamily,
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Bold,
                    color = primaryText,
                    modifier = Modifier.weight(1f),
                )
                IconButton(
                    onClick = { if (!isSubmitting) onDismiss() },
                    enabled = !isSubmitting,
                    modifier = Modifier.size(44.dp),
                ) {
                    Icon(
                        imageVector = Icons.Rounded.Close,
                        contentDescription = "Đóng",
                        tint = if (isSubmitting) Color(0xFF94A3B8) else secondaryText,
                        modifier = Modifier.size(18.dp),
                    )
                }
            }

            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .verticalScroll(rememberScrollState())
                    .padding(start = 12.dp, top = 4.dp, end = 12.dp, bottom = 14.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                if (summaryText.isNotBlank()) {
                    Row(
                        modifier = Modifier
                            .padding(horizontal = 12.dp)
                            .clip(RoundedCornerShape(14.dp))
                            .background(if (tokens.isDark) Color(0xFF200A0C) else Color(0xFFF6EFE6))
                            .border(
                                1.dp,
                                if (tokens.isDark) tokens.surfaceHairlineBorder else Color(0xFFE8E2D8),
                                RoundedCornerShape(14.dp),
                            )
                            .padding(horizontal = 14.dp, vertical = 9.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Icon(
                            imageVector = Icons.AutoMirrored.Rounded.Send,
                            contentDescription = null,
                            tint = tokens.brandPrimaryText,
                            modifier = Modifier.size(15.dp),
                        )
                        Spacer(modifier = Modifier.width(8.dp))
                        Text(
                            text = summaryText,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                            style = TextStyle(
                                fontFamily = BeVietnamProFontFamily,
                                fontSize = 14.sp,
                                fontWeight = FontWeight.Bold,
                                color = primaryText,
                            ).withTabularFigures(),
                        )
                    }
                    Spacer(modifier = Modifier.height(14.dp))
                }

                Text(
                    text = if (isSubmitting) {
                        "Đang kết nối hệ thống & ký số giao dịch..."
                    } else {
                        "Nhập mã PIN 6 số để duyệt chuyển tiền"
                    },
                    textAlign = TextAlign.Center,
                    fontFamily = BeVietnamProFontFamily,
                    fontSize = 15.sp,
                    fontWeight = FontWeight.Bold,
                    color = primaryText,
                )
                Spacer(modifier = Modifier.height(4.dp))
                Text(
                    text = if (isSubmitting) {
                        "Vui lòng không tắt ứng dụng trong lúc xử lý"
                    } else {
                        "Bảo mật 2 lớp PCI-DSS • Ký số giao dịch"
                    },
                    textAlign = TextAlign.Center,
                    fontFamily = BeVietnamProFontFamily,
                    fontSize = 13.sp,
                    color = secondaryText,
                )

                if (!errorMessage.isNullOrBlank()) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(start = 12.dp, top = 10.dp, end = 12.dp)
                            .clip(RoundedCornerShape(12.dp))
                            .background(if (tokens.isDark) Color(0xFF3A0D12) else Color(0xFFFEF2F2))
                            .border(1.dp, Color(0xFFFCA5A5), RoundedCornerShape(12.dp))
                            .padding(horizontal = 12.dp, vertical = 9.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.Error,
                            contentDescription = null,
                            tint = if (tokens.isDark) Color(0xFFFCA5A5) else Color(0xFFDC2626),
                            modifier = Modifier.size(16.dp),
                        )
                        Spacer(modifier = Modifier.width(8.dp))
                        Text(
                            text = errorMessage,
                            color = if (tokens.isDark) Color(0xFFFCA5A5) else Color(0xFFB91C1C),
                            fontSize = 12.sp,
                            fontWeight = FontWeight.Medium,
                            modifier = Modifier.weight(1f),
                        )
                        if (errorActionLabel != null && onErrorAction != null) {
                            TextButton(onClick = onErrorAction) {
                                Text(
                                    text = errorActionLabel,
                                    color = if (tokens.isDark) Color(0xFFFCA5A5) else Color(0xFFB91C1C),
                                    fontWeight = FontWeight.Bold,
                                    fontSize = 12.sp,
                                )
                            }
                        }
                    }
                }

                Spacer(modifier = Modifier.height(16.dp))

                if (isSubmitting) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(vertical = 44.dp),
                        contentAlignment = Alignment.Center,
                    ) {
                        CircularProgressIndicator(
                            color = tokens.brandPrimary,
                            modifier = Modifier.size(34.dp),
                        )
                    }
                } else {
                    PinDotsIndicator(length = pin.length, maxDigits = 6)

                    Spacer(modifier = Modifier.height(8.dp))

                    Row(
                        modifier = Modifier
                            .defaultMinSize(minHeight = 40.dp)
                            .clip(RoundedCornerShape(10.dp))
                            .clickable(onClick = onForgotPin)
                            .padding(horizontal = 12.dp, vertical = 6.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.Center,
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.Lock,
                            contentDescription = null,
                            tint = tokens.brandPrimaryText,
                            modifier = Modifier.size(14.dp),
                        )
                        Spacer(modifier = Modifier.width(6.dp))
                        Text(
                            text = "Quên mã PIN giao dịch? Cấp lại mã PIN",
                            color = tokens.brandPrimaryText,
                            fontSize = 12.5.sp,
                            fontWeight = FontWeight.Bold,
                        )
                    }

                    Spacer(modifier = Modifier.height(4.dp))

                    CustomPinNumpad(
                        pinLength = pin.length,
                        maxLength = 6,
                        showDots = false,
                        showBiometricKey = true,
                        onDigit = onPinDigit,
                        onBackspace = onPinBackspace,
                        onBiometricClick = onBiometricPressed,
                    )
                }
            }
        }
    }
}
