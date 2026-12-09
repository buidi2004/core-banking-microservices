package com.senhong.bank.core.designsystem.kits

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.senhong.bank.core.designsystem.components.LiquidGlassSurface
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.components.SenInnerTopBar
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.withTabularFigures
import com.senhong.bank.core.model.MoneyFormatter
import java.math.BigDecimal

/**
 * Kit dùng chung cho ~18 màn hình giao dịch dạng Form -> Xác nhận -> Biên lai
 * (Nạp/Rút, Rút ATM, Nạp ĐT, Yêu cầu chuyển tiền, FX/SWIFT, Đổi PIN, Quên mật khẩu).
 */
@Composable
fun BankingFlowScaffold(
    title: String,
    onBack: () -> Unit,
    subtitle: String? = null,
    content: @Composable ColumnScope.() -> Unit,
) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .imePadding(),
    ) {
        SenInnerTopBar(title = title, subtitle = subtitle, onBack = onBack)
        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 16.dp, vertical = 12.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            content()
            Spacer(modifier = Modifier.height(16.dp))
        }
    }
}

@Composable
fun QuickAmountChips(
    amounts: List<Pair<String, String>> = listOf(
        "100000" to "100k",
        "200000" to "200k",
        "500000" to "500k",
        "1000000" to "1tr",
    ),
    onSelect: (String) -> Unit,
) {
    val tokens = SenTheme.tokens
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        amounts.forEach { (raw, label) ->
            Box(
                modifier = Modifier
                    .weight(1f)
                    .clip(RoundedCornerShape(10.dp))
                    .background(tokens.buttonSecondaryBg)
                    .clickable { onSelect(raw) }
                    .padding(vertical = 9.dp),
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    text = label,
                    style = MaterialTheme.typography.labelSmall.withTabularFigures(),
                    color = tokens.buttonSecondaryFg,
                )
            }
        }
    }
}

@Composable
fun BankingReceiptCard(
    title: String,
    amount: BigDecimal,
    details: List<Pair<String, String>>,
    primaryButtonText: String = "Hoàn tất",
    onDone: () -> Unit,
) {
    val tokens = SenTheme.tokens
    LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
        Column(
            modifier = Modifier.padding(22.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Box(
                modifier = Modifier
                    .size(60.dp)
                    .clip(CircleShape)
                    .background(tokens.financialCredit.copy(alpha = 0.14f)),
                contentAlignment = Alignment.Center,
            ) {
                Icon(
                    imageVector = Icons.Rounded.CheckCircle,
                    contentDescription = null,
                    tint = tokens.financialCredit,
                    modifier = Modifier.size(36.dp),
                )
            }
            Text(text = title, style = MaterialTheme.typography.headlineSmall, color = tokens.textPrimary)
            Text(
                text = MoneyFormatter.formatVnd(amount),
                style = MaterialTheme.typography.displaySmall.withTabularFigures(),
                color = tokens.financialCredit,
            )
            Spacer(modifier = Modifier.height(4.dp))
            details.forEachIndexed { idx, (k, v) ->
                SettingsKeyValueRow(label = k, value = v, showDivider = idx < details.lastIndex)
            }
            Spacer(modifier = Modifier.height(8.dp))
            SenActionButton(
                text = primaryButtonText,
                onClick = onDone,
                modifier = Modifier.fillMaxWidth(),
            )
        }
    }
}
