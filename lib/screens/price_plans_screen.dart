import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/payment_receipt_dialog.dart';

/// Plans & Payment page (native, single file): plan types, payment accounts
/// with copy buttons, how-to-pay steps, receipt upload, support and website.
class PricePlansScreen extends StatefulWidget {
  final int? grade;
  final String? subject;
  final int? unitNumber;
  final bool isLight;
  final String languageCode;

  const PricePlansScreen({
    super.key,
    this.grade,
    this.subject,
    this.unitNumber,
    this.isLight = false,
    this.languageCode = 'am',
  });

  static Future<void> open(
    BuildContext context, {
    int? grade,
    String? subject,
    int? unitNumber,
    bool isLight = false,
    String languageCode = 'am',
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PricePlansScreen(
          grade: grade,
          subject: subject,
          unitNumber: unitNumber,
          isLight: isLight,
          languageCode: languageCode,
        ),
      ),
    );
  }

  @override
  State<PricePlansScreen> createState() => _PricePlansScreenState();
}

class _PayAccount {
  final String bank;
  final String short;
  final String number;
  final String holder;
  final List<Color> colors;
  final IconData icon;
  final bool isPhone;

  const _PayAccount({
    required this.bank,
    required this.short,
    required this.number,
    required this.holder,
    required this.colors,
    required this.icon,
    this.isPhone = false,
  });
}

class _PricePlansScreenState extends State<PricePlansScreen> {
  static const String _telegramUrl = 'https://t.me/Ethioconcept_centerteam';
  static const String _telegramUser = '@Ethioconcept_centerteam';

  final ScrollController _scroll = ScrollController();
  final GlobalKey _payKey = GlobalKey();
  String _selectedPlan = 'full';

  static const List<_PayAccount> _accounts = [
    _PayAccount(
      bank: 'Commercial Bank of Ethiopia (CBE)',
      short: 'CBE',
      number: '1000618314565',
      holder: 'Eyuel Tesfalem',
      colors: [Color(0xFF8E3FA8), Color(0xFF5B1F73)],
      icon: Icons.account_balance_rounded,
    ),
    _PayAccount(
      bank: 'Bank of Abyssinia (BOA)',
      short: 'BOA',
      number: '223793077',
      holder: 'Eyuel Tesfalem',
      colors: [Color(0xFFD4A017), Color(0xFF8A6508)],
      icon: Icons.account_balance_rounded,
    ),
    _PayAccount(
      bank: 'telebirr',
      short: 'tele',
      number: '0991185424',
      holder: 'Eyuel Tesfalem',
      colors: [Color(0xFF1E9BE0), Color(0xFF0A5FA3)],
      icon: Icons.phone_android_rounded,
      isPhone: true,
    ),
  ];

  // Full Access durations: label (en, am), price, days.
  static const List<List<Object>> _fullAccess = [
    ['Weekly', 'ሳምንታዊ', 35, 7],
    ['Monthly', 'ወርሃዊ', 99, 30],
    ['Yearly', 'ዓመታዊ', 799, 365],
  ];

  int _fullIdx = 1;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _startPackage() {
    final ctx = _payKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx,
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOutCubic,
          alignment: 0.02);
    }
  }

  String get _selectedLabel {
    switch (_selectedPlan) {
      case 'subject':
        return t('One Subject', 'አንድ ትምህርት');
      case 'exam':
        return t('Exam Prep Pass', 'የፈተና ዝግጅት');
      case 'unit':
        return t('One Unit', 'አንድ ምዕራፍ');
      default:
        return t('Full Access', 'ሙሉ አገልግሎት');
    }
  }

  String get _selectedPrice {
    switch (_selectedPlan) {
      case 'subject':
        return '25 ETB';
      case 'exam':
        return '49 ETB';
      case 'unit':
        return '10 ETB';
      default:
        return '${_fullAccess[_fullIdx][2]} ETB';
    }
  }

  bool get _am => widget.languageCode == 'am';
  bool get _light => widget.isLight;

  Color get _bg => _light ? const Color(0xFFF4F7FB) : const Color(0xFF0B132B);
  Color get _card => _light ? Colors.white : const Color(0xFF16213E);
  Color get _text => _light ? const Color(0xFF0F172A) : Colors.white;
  Color get _sub => _light ? const Color(0xFF64748B) : const Color(0xFF9FB0C8);
  Color get _line => _light ? const Color(0xFFE2E8F0) : const Color(0xFF2A3A5C);

  String t(String en, String am) => _am ? am : en;

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? const Color(0xFFEF4444) : const Color(0xFF059669),
      ),
    );
  }

  Future<void> _copy(String value, String label) async {
    await Clipboard.setData(ClipboardData(text: value));
    _snack(t('$label copied', '$label ተቀድቷል'));
  }

  Future<void> _launch(String url) async {
    try {
      final ok = await launchUrl(Uri.parse(url),
          mode: LaunchMode.externalApplication);
      if (!ok) _snack(t('Could not open the link', 'ሊንኩን መክፈት አልተቻለም'), error: true);
    } catch (_) {
      _snack(t('Could not open the link', 'ሊንኩን መክፈት አልተቻለም'), error: true);
    }
  }

  Future<void> _openReceipt() async {
    await PaymentReceiptDialog.show(
      context,
      isDarkMode: !_light,
      languageCode: widget.languageCode,
      defaultGrade: widget.grade ?? 9,
    );
  }

  // ───────────────────────────── UI ─────────────────────────────

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return Scaffold(
      backgroundColor: _bg,
      body: Column(
        children: [
          Expanded(
            child: ListView(
              controller: _scroll,
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.zero,
              children: [
                _hero(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // E-commerce style: every package type is its own box.
                      _fullAccessCard(),
                      const SizedBox(height: 12),
                      _simplePlan(
                        id: 'subject',
                        icon: Icons.menu_book_rounded,
                        color: const Color(0xFF2563EB),
                        name: t('One Subject', 'አንድ ትምህርት'),
                        desc: t('One subject in your grade',
                            'በክፍልዎ ውስጥ አንድ ትምህርት'),
                        price: '25',
                        per: t('/ 30 days', '/ 30 ቀን'),
                        perks: [
                          t('All videos & notes of the subject',
                              'የትምህርቱ ሁሉም ቪዲዮዎች እና ማስታወሻዎች'),
                          t('Unit quizzes', 'የምዕራፍ ጥያቄዎች'),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _simplePlan(
                        id: 'exam',
                        icon: Icons.bolt_rounded,
                        color: const Color(0xFFEA580C),
                        name: t('Exam Prep Pass', 'የፈተና ዝግጅት'),
                        desc: t('Focused exam practice for 30 days',
                            'ለ30 ቀን ትኩረት የሰጠ የፈተና ልምምድ'),
                        price: '49',
                        per: t('/ 30 days', '/ 30 ቀን'),
                        perks: [
                          t('Full entrance exam questions & scores',
                              'ሙሉ የመግቢያ ፈተና ጥያቄዎች እና ውጤት'),
                          t('Leaderboard ranking', 'የደረጃ ሰንጠረዥ'),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _simplePlan(
                        id: 'unit',
                        icon: Icons.extension_rounded,
                        color: const Color(0xFF7C3AED),
                        name: t('One Unit', 'አንድ ምዕራፍ'),
                        desc: t('Unlock a single unit', 'አንድ ምዕራፍ ብቻ ይክፈቱ'),
                        price: '10',
                        per: t('one-time', 'አንድ ጊዜ'),
                        perks: [
                          t('Videos, notes and quiz of that unit',
                              'የዚያ ምዕራፍ ቪዲዮ፣ ማስታወሻ እና ጥያቄ'),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _simplePlan(
                        id: 'free',
                        icon: Icons.card_giftcard_rounded,
                        color: const Color(0xFF059669),
                        name: t('Free Starter', 'ነፃ'),
                        desc: t('Sample lesson, limited notes and questions',
                            'ናሙና ትምህርት፣ የተወሰኑ ማስታወሻዎች እና ጥያቄዎች'),
                        price: '0',
                        per: '',
                        perks: [
                          t('First 10 exam questions per subject',
                              'በእያንዳንዱ ትምህርት የመጀመሪያዎቹ 10 የፈተና ጥያቄዎች'),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _note(t(
                          'A plan covers the grade you selected. It does not unlock other grades.',
                          'ፓኬጁ የመረጡትን ክፍል ብቻ ይከፍታል። ሌሎች ክፍሎችን አይከፍትም።')),
                      const SizedBox(height: 24),
                      KeyedSubtree(
                        key: _payKey,
                        child: _sectionTitle(
                            t('How to pay', 'እንዴት እንደሚከፍሉ')),
                      ),
                      _steps(),
                      const SizedBox(height: 22),
                      _sectionTitle(
                          t('Payment accounts', 'የክፍያ አካውንቶች')),
                      for (final a in _accounts) ...[
                        _accountCard(a),
                        const SizedBox(height: 12),
                      ],
                      _note(t(
                          'Always check the account name is Eyuel Tesfalem before you send money.',
                          'ገንዘብ ከመላክዎ በፊት የአካውንቱ ስም Eyuel Tesfalem መሆኑን ያረጋግጡ።')),
                      const SizedBox(height: 18),
                      _supportCard(),
                      const SizedBox(height: 14),
                      _primaryButton(
                        icon: Icons.upload_file_rounded,
                        label: t('Upload payment receipt', 'የክፍያ ደረሰኝ ይላኩ'),
                        colors: const [Color(0xFF10B981), Color(0xFF047857)],
                        onTap: _openReceipt,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _checkoutBar(bottomInset),
        ],
      ),
    );
  }

  /// Sticky e-commerce style checkout bar.
  Widget _checkoutBar(double bottomInset) {
    final bool free = _selectedPlan == 'free';
    return Container(
      padding: EdgeInsets.fromLTRB(16, 10, 16, bottomInset + 10),
      decoration: BoxDecoration(
        color: _card,
        border: Border(top: BorderSide(color: _line)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: _light ? 0.07 : 0.3),
            blurRadius: 14,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _selectedLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: _sub),
                ),
                Text(
                  free ? t('Free', 'ነፃ') : _selectedPrice,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: _text),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              onPressed: free ? () => Navigator.of(context).maybePop() : _startPackage,
              icon: Icon(
                  free ? Icons.check_rounded : Icons.shopping_bag_rounded,
                  size: 19),
              label: Text(
                free
                    ? t('Continue free', 'በነፃ ቀጥል')
                    : t('Start your package', 'ፓኬጅዎን ይጀምሩ'),
                style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w900, fontSize: 14),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _supportCard() {
    const tg = Color(0xFF0088CC);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDeco(border: tg.withValues(alpha: 0.5)),
      child: Row(
        children: [
          _tile(Icons.support_agent_rounded, tg),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t('Support team', 'የድጋፍ ቡድን'),
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w900,
                      color: _text),
                ),
                const SizedBox(height: 2),
                Text(
                  t('Send your receipt or ask anything on Telegram',
                      'ደረሰኝዎን ይላኩ ወይም ጥያቄዎን በ Telegram ይጠይቁ'),
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: _sub),
                ),
                const SizedBox(height: 6),
                SelectableText(
                  _telegramUser,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 14, fontWeight: FontWeight.w900, color: tg),
                ),
              ],
            ),
          ),
          Column(
            children: [
              IconButton(
                tooltip: t('Copy username', 'ስሙን ቅዳ'),
                onPressed: () => _copy(_telegramUser, t('Username', 'ስም')),
                icon: const Icon(Icons.copy_rounded, color: tg, size: 20),
              ),
              IconButton(
                tooltip: t('Open Telegram', 'Telegram ክፈት'),
                onPressed: () => _launch(_telegramUrl),
                icon: const Icon(Icons.send_rounded, color: tg, size: 20),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _hero() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
          8, MediaQuery.of(context).padding.top + 8, 18, 26),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0D2353), Color(0xFF1D4ED8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconButton(
            tooltip: t('Back', 'ተመለስ'),
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: Colors.white, size: 20),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 2, 0, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t('Plans & Payment', 'ፓኬጆች እና ክፍያ'),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  t('Learn more. Practice more. Achieve more.',
                      'የበለጠ ይማሩ። የበለጠ ይለማመዱ። የበለጠ ያሳኩ።'),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String s) => Padding(
        padding: const EdgeInsets.only(bottom: 12, left: 2),
        child: Text(
          s,
          style: GoogleFonts.plusJakartaSans(
              fontSize: 17, fontWeight: FontWeight.w900, color: _text),
        ),
      );

  Widget _note(String s) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFF59E0B).withValues(alpha: _light ? 0.10 : 0.14),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.info_outline_rounded,
                size: 18, color: Color(0xFFD97706)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                s,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                    color: _text),
              ),
            ),
          ],
        ),
      );

  BoxDecoration _cardDeco({Color? border}) => BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border ?? _line, width: border == null ? 1 : 1.6),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: _light ? 0.05 : 0.2),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      );

  Widget _fullAccessCard() {
    final sel = _fullAccess[_fullIdx];
    final price = sel[2] as int;
    final days = sel[3] as int;
    const accent = Color(0xFF2563EB);
    final bool selected = _selectedPlan == 'full';
    return GestureDetector(
      onTap: () => setState(() => _selectedPlan = 'full'),
      child: Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDeco(border: selected ? accent : null),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _tile(Icons.workspace_premium_rounded, accent),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('Full Access', 'ሙሉ አገልግሎት'),
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 16, fontWeight: FontWeight.w900, color: _text),
                    ),
                    Text(
                      t('All subjects in your grade', 'በክፍልዎ ያሉ ሁሉም ትምህርቶች'),
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 12, fontWeight: FontWeight.w600, color: _sub),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  t('Best value', 'ምርጥ ዋጋ'),
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      color: Colors.white),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            height: 42,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: _light ? const Color(0xFFEEF2F8) : const Color(0xFF0B132B),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: List.generate(_fullAccess.length, (i) {
                final on = i == _fullIdx;
                return Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _fullIdx = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: on ? accent : Colors.transparent,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Text(
                        _am ? _fullAccess[i][1] as String : _fullAccess[i][0] as String,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          color: on ? Colors.white : _sub,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$price',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 38,
                    fontWeight: FontWeight.w900,
                    height: 1,
                    color: _text),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  'ETB / ${t('$days days', '$days ቀን')}',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 13, fontWeight: FontWeight.w700, color: _sub),
                ),
              ),
            ],
          ),
          if (_fullIdx == 2) ...[
            const SizedBox(height: 6),
            Text(
              t('Saves 389 ETB (about 33%) vs 12 monthly payments.',
                  'ከ12 ወርሃዊ ክፍያዎች ጋር ሲነጻጸር 389 ብር (ወደ 33%) ይቆጥባሉ።'),
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF059669)),
            ),
          ],
          const SizedBox(height: 12),
          _perk(t('All subjects, videos, notes & quizzes',
              'ሁሉም ትምህርቶች፣ ቪዲዮዎች፣ ማስታወሻዎች እና ጥያቄዎች'), accent),
          _perk(t('Grade 12 entrance exam full access',
              'የ12ኛ ክፍል መግቢያ ፈተና ሙሉ አገልግሎት'), accent),
          _perk(t('Offline downloads', 'ከመስመር ውጭ ማውረድ'), accent),
        ],
      ),
    ));
  }

  Widget _perk(String text, Color color) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.check_circle_rounded, size: 16, color: color),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                text,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                    color: _text),
              ),
            ),
          ],
        ),
      );

  Widget _tile(IconData icon, Color color) => Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Icon(icon, color: color, size: 25),
      );

  Widget _simplePlan({
    required String id,
    required IconData icon,
    required Color color,
    required String name,
    required String desc,
    required String price,
    required String per,
    required List<String> perks,
  }) {
    final bool selected = _selectedPlan == id;
    return GestureDetector(
      onTap: () => setState(() => _selectedPlan = id),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: _cardDeco(border: selected ? color : null),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _tile(icon, color),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: _text),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        desc,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            height: 1.3,
                            color: _sub),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      price == '0' ? t('Free', 'ነፃ') : '$price ETB',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: color),
                    ),
                    if (per.isNotEmpty)
                      Text(
                        per,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _sub),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final p in perks) _perk(p, color),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 42,
              child: selected
                  ? ElevatedButton.icon(
                      onPressed: id == 'free' ? null : _startPackage,
                      icon: Icon(
                          id == 'free'
                              ? Icons.check_rounded
                              : Icons.shopping_bag_rounded,
                          size: 18),
                      label: Text(
                        id == 'free'
                            ? t('Included', 'ተካትቷል')
                            : t('Buy now', 'አሁን ግዛ'),
                        style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w900, fontSize: 13.5),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: color,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                    )
                  : OutlinedButton(
                      onPressed: () => setState(() => _selectedPlan = id),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: color, width: 1.4),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      child: Text(
                        t('Select', 'ምረጥ'),
                        style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w900,
                            fontSize: 13.5,
                            color: color),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _steps() {
    final steps = [
      [
        Icons.touch_app_rounded,
        t('Pick your grade and plan', 'ክፍልዎንና ፓኬጅዎን ይምረጡ'),
      ],
      [
        Icons.account_balance_wallet_rounded,
        t('Send the price to one of the accounts below',
            'ዋጋውን ከታች ካሉት አካውንቶች ወደ አንዱ ይላኩ'),
      ],
      [
        Icons.receipt_long_rounded,
        t('Upload the receipt screenshot here', 'የደረሰኙን ፎቶ እዚህ ይላኩ'),
      ],
      [
        Icons.verified_rounded,
        t('We confirm it and unlock your plan', 'አረጋግጠን ፓኬጅዎን እንከፍታለን'),
      ],
    ];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDeco(),
      child: Column(
        children: [
          for (int i = 0; i < steps.length; i++) ...[
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF2563EB), Color(0xFF1E40AF)],
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      '${i + 1}',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: Colors.white),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    steps[i][1] as String,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        height: 1.35,
                        color: _text),
                  ),
                ),
                Icon(steps[i][0] as IconData, color: _sub, size: 20),
              ],
            ),
            if (i != steps.length - 1) const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }

  Widget _accountCard(_PayAccount a) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDeco(),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: a.colors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: a.colors.first.withValues(alpha: 0.4),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(a.icon, color: Colors.white, size: 20),
                    Text(
                      a.short,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: Colors.white),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      a.bank,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          color: _text),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      a.holder,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: _sub),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: t('Copy name', 'ስሙን ቅዳ'),
                onPressed: () => _copy(a.holder, t('Name', 'ስም')),
                icon: Icon(Icons.person_outline_rounded, color: _sub),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
            decoration: BoxDecoration(
              color: _light ? const Color(0xFFF1F5F9) : const Color(0xFF0B132B),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a.isPhone
                            ? t('Phone number', 'ስልክ ቁጥር')
                            : t('Account number', 'የአካውንት ቁጥር'),
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _sub),
                      ),
                      SelectableText(
                        a.number,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1,
                            color: _text),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _copy(
                      a.number,
                      a.isPhone
                          ? t('Phone number', 'ስልክ ቁጥር')
                          : t('Account number', 'የአካውንት ቁጥር')),
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: Text(t('Copy', 'ቅዳ')),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: a.colors.first,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _primaryButton({
    required IconData icon,
    required String label,
    required List<Color> colors,
    required VoidCallback onTap,
  }) {
    return Container(
      height: 54,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: colors.first.withValues(alpha: 0.4),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 22),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
