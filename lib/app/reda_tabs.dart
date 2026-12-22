/// أقسام REDA الرئيسية الخمسة (قسم ٣ في المواصفات).
enum RedaTab {
  home('الرئيسية'),
  quran('القرآن'),
  adhkar('الأذكار'),
  circles('خاتمة قرآن'),
  more('المزيد');

  const RedaTab(this.label);

  final String label;
}
