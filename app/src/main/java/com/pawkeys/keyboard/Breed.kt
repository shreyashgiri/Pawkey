package com.pawkeys.keyboard

/**
 * A Breed is a keyboard style: key shapes, spacing, labels, bottom row and native
 * colours modelled on a familiar keyboard. Features stay PawKeys' own whatever the
 * breed. With the "Auto" coat each breed uses its own light/dark colours.
 */
enum class Breed(
    val id: String,
    val label: String,
    val radiusDp: Float,
    val gapHDp: Float,
    val gapVDp: Float,
    val rowDp: Float,
    val padSideDp: Float,
    val padTopDp: Float,
    val padBottomDp: Float,
    /** Classic iOS 1dp darker edge under each key (iOS 26 glass keys have none). */
    val keyShadow: Boolean,
    val enter: EnterStyle,
    val bottomRow: BottomRow,
    /** Spacebar text; null = PawKeys wordmark. */
    val spaceLabel: String?,
    val symbolsLabel: String,
    val moreSymbolsLabel: String,
    val alphaLabel: String,
    val lightCoat: KeyboardTheme,
    val darkCoat: KeyboardTheme,
) {
    PAWKEYS(
        "pawkeys", "PawKeys", radiusDp = 10f, gapHDp = 3f, gapVDp = 5f, rowDp = 56f,
        padSideDp = 5f, padTopDp = 6f, padBottomDp = 10f, keyShadow = false,
        enter = EnterStyle.ACCENT, bottomRow = BottomRow.STANDARD, spaceLabel = null,
        symbolsLabel = "123", moreSymbolsLabel = "=\\<", alphaLabel = "ABC",
        lightCoat = KeyboardTheme.CALICO, darkCoat = KeyboardTheme.TUXEDO,
    ),
    SAMSUNG(
        "samsung", "Samsung", radiusDp = 8f, gapHDp = 2.5f, gapVDp = 4.5f, rowDp = 54f,
        padSideDp = 3f, padTopDp = 4f, padBottomDp = 6f, keyShadow = false,
        enter = EnterStyle.FUNCTION, bottomRow = BottomRow.STANDARD, spaceLabel = "English (US)",
        symbolsLabel = "!#1", moreSymbolsLabel = "1/2", alphaLabel = "ABC",
        lightCoat = KeyboardTheme(
            id = "samsung_light", name = "Samsung light", isDark = false,
            background = 0xFFF0F1F3.toInt(), key = 0xFFFFFFFF.toInt(), functionKey = 0xFFDDDFE4.toInt(),
            keyPressed = 0xFFC8CBD2.toInt(), keyText = 0xFF111111.toInt(), hintText = 0xFF8A8C93.toInt(),
            accent = 0xFF3E91FF.toInt(), onAccent = 0xFFFFFFFF.toInt(), border = 0x14000000,
            stripText = 0xFF3C3D42.toInt(), popup = 0xFFFFFFFF.toInt(),
        ),
        darkCoat = KeyboardTheme(
            id = "samsung_dark", name = "Samsung dark", isDark = true,
            background = 0xFF171717.toInt(), key = 0xFF2F2F2F.toInt(), functionKey = 0xFF242424.toInt(),
            keyPressed = 0xFF454545.toInt(), keyText = 0xFFF5F5F5.toInt(), hintText = 0xFF8C8C8C.toInt(),
            accent = 0xFF4E9BFF.toInt(), onAccent = 0xFFFFFFFF.toInt(), border = 0x1FFFFFFF,
            stripText = 0xFFD6D6D6.toInt(), popup = 0xFF3A3A3A.toInt(),
        ),
    ),
    // Measured from an iOS 26 iPhone: keys 32×40.6pt on a 38.4 × 52.3pt grid,
    // radius ~9.5pt; every key (shift, delete, 123, return too) the same colour;
    // blank spacebar; emoji and mic in a strip under the keys.
    IPHONE(
        "iphone", "iPhone", radiusDp = 9.5f, gapHDp = 3.2f, gapVDp = 5.8f, rowDp = 52.3f,
        padSideDp = 3.8f, padTopDp = 4f, padBottomDp = 0f, keyShadow = false,
        enter = EnterStyle.IOS_TEXT, bottomRow = BottomRow.IOS, spaceLabel = "",
        symbolsLabel = "123", moreSymbolsLabel = "#+=", alphaLabel = "ABC",
        // iOS 26: flat keys on a softly shaded glass backdrop.
        lightCoat = KeyboardTheme(
            id = "ios_light", name = "iPhone light", isDark = false,
            background = 0xFFE4E5E9.toInt(), backgroundBottom = 0xFFD9DADE.toInt(), glass = true,
            key = 0xFFFFFFFF.toInt(), functionKey = 0xFFFFFFFF.toInt(), keyPressed = 0xFFC4C5CA.toInt(),
            keyText = 0xFF000000.toInt(), hintText = 0xFF6E6E73.toInt(),
            accent = 0xFF007AFF.toInt(), onAccent = 0xFFFFFFFF.toInt(), border = 0x00FFFFFF,
            stripText = 0xFF1C1C1E.toInt(), popup = 0xFFFFFFFF.toInt(),
        ),
        darkCoat = KeyboardTheme(
            id = "ios_dark", name = "iPhone dark", isDark = true,
            background = 0xFF242424.toInt(), backgroundBottom = 0xFF1E1E1E.toInt(), glass = true,
            key = 0xFF454545.toInt(), functionKey = 0xFF454545.toInt(), keyPressed = 0xFF6B6B6D.toInt(),
            keyText = 0xFFFFFFFF.toInt(), hintText = 0xFFAEAEB2.toInt(),
            accent = 0xFF0A84FF.toInt(), onAccent = 0xFFFFFFFF.toInt(), border = 0x12FFFFFF,
            stripText = 0xFFF2F2F7.toInt(), popup = 0xFF6B6B6D.toInt(),
        ),
    ),
    GOOGLE(
        "google", "Google", radiusDp = 7f, gapHDp = 3f, gapVDp = 5f, rowDp = 54f,
        padSideDp = 4f, padTopDp = 6f, padBottomDp = 8f, keyShadow = false,
        enter = EnterStyle.PILL, bottomRow = BottomRow.GBOARD, spaceLabel = "English",
        symbolsLabel = "?123", moreSymbolsLabel = "=\\<", alphaLabel = "ABC",
        lightCoat = KeyboardTheme(
            id = "gboard_light", name = "Google light", isDark = false,
            background = 0xFFE9EEF6.toInt(), key = 0xFFFFFFFF.toInt(), functionKey = 0xFFD3DCEC.toInt(),
            keyPressed = 0xFFC3CEE2.toInt(), keyText = 0xFF1F1F1F.toInt(), hintText = 0xFF747775.toInt(),
            accent = 0xFF0B57D0.toInt(), onAccent = 0xFFFFFFFF.toInt(), border = 0x141F1F1F,
            stripText = 0xFF444746.toInt(), popup = 0xFFFFFFFF.toInt(),
        ),
        darkCoat = KeyboardTheme(
            id = "gboard_dark", name = "Google dark", isDark = true,
            background = 0xFF1B1C1F.toInt(), key = 0xFF35373B.toInt(), functionKey = 0xFF2A2C30.toInt(),
            keyPressed = 0xFF4A4C51.toInt(), keyText = 0xFFE3E3E3.toInt(), hintText = 0xFF9AA0A6.toInt(),
            accent = 0xFFA8C7FA.toInt(), onAccent = 0xFF062E6F.toInt(), border = 0x1FFFFFFF,
            stripText = 0xFFC4C7C5.toInt(), popup = 0xFF3C3E42.toInt(),
        ),
    );

    enum class EnterStyle { ACCENT, FUNCTION, IOS_TEXT, PILL }
    enum class BottomRow { STANDARD, IOS, GBOARD }

    /** iPhone: emoji and mic sit in a strip under the keys, like iOS. */
    val homeStripDp: Float get() = if (this == IPHONE) 46f else 0f

    companion object {
        fun from(id: String?) = entries.firstOrNull { it.id == id } ?: PAWKEYS
    }
}
