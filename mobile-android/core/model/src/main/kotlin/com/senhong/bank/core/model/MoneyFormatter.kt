package com.senhong.bank.core.model

import java.math.BigDecimal
import java.math.RoundingMode
import java.text.DecimalFormat
import java.text.DecimalFormatSymbols
import java.util.Locale

object MoneyFormatter {
    private val vietnameseSymbols = DecimalFormatSymbols(Locale("vi", "VN")).apply {
        groupingSeparator = '.'
        decimalSeparator = ','
    }

    fun formatVnd(amount: BigDecimal, includeSymbol: Boolean = true): String {
        val rounded = amount.setScale(0, RoundingMode.HALF_UP)
        val formatter = DecimalFormat("#,##0", vietnameseSymbols)
        val formatted = formatter.format(rounded)
        return if (includeSymbol) "$formatted đ" else formatted
    }

    fun formatSignedVnd(amount: BigDecimal, isCredit: Boolean): String {
        val absValue = amount.abs()
        val sign = if (isCredit) "+" else "-"
        return "$sign${formatVnd(absValue)}"
    }
}
