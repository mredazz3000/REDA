package com.mredazz.reda.adhan

/**
 * مسارات أصوات الأذان المدمجة في التطبيق.
 *
 * الصوت بيتحفظ مع كل أذان وقت التسجيل، والنظام بيرجّعه للخدمة وقت الصلاة.
 * القايمة دي هي الحد الوحيد المسموح: أي مسار مش منها بيرجع للصوت الافتراضي،
 * والخدمة بتقول للمستخدم إن ده حصل بدل ما تبدّل الصوت في السكات.
 */
object AdhanAssets {

    const val DEFAULT = "flutter_assets/assets/adhan/adhan.mp3"

    private val KNOWN = setOf(
        DEFAULT,
        "flutter_assets/assets/adhan/adhan_asim.mp3",
        "flutter_assets/assets/adhan/adhan_isaac.ogg",
        "flutter_assets/assets/adhan/adhan_fajr.mp3",
    )

    fun isKnown(path: String?): Boolean = path != null && KNOWN.contains(path)

    /** بيرجّع مسار معروف، أو الافتراضي لو المسار مش من القايمة. */
    fun normalize(path: String?): String = if (isKnown(path)) path!! else DEFAULT

    /** هل ده بديل اضطراري لصوت المستخدم؟ */
    fun isFallback(requested: String?, used: String): Boolean =
        isKnown(requested).not() && used == DEFAULT
}
