import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/content_support_service.dart';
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

  bool get _hasWebsite {
    final u = Uri.tryParse(AppConfig.pricePlanWebUrl.trim());
    return u != null && (u.scheme == 'http' || u.scheme == 'https');
  }

  // ───────────────────────────── UI ─────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          _hero(),
          Padding(
            padding: EdgeInsets.fromLTRB(
                16, 18, 16, MediaQuery.of(context).padding.bottom + 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionTitle(t('Choose your plan', 'ፓኬጅዎን ይምረጡ')),
                _fullAccessCard(),
                const SizedBox(height: 12),
                _simplePlan(
                  icon: Icons.menu_book_rounded,
                  color: const Color(0xFF2563EB),
                  title: t('One Subject', 'አንድ ትምህርት'),
                  desc: t('One subject in your grade', 'በክፍልዎ ውስጥ አንድ ትምህርት'),
                  price: '25',
                  per: t('/ 30 days', '/ 30 ቀን'),
                ),
                const SizedBox(height: 12),
                _simplePlan(
                  icon: Icons.bolt_rounded,
                  color: const Color(0xFFEA580C),
                  title: t('Exam Prep Pass', 'የፈተና ዝግጅት'),
                  desc: t('Focused exam practice for 30 days',
                      'ለ30 ቀን ትኩረት የሰጠ የፈተና ልምምድ'),
                  price: '49',
                  per: t('/ 30 days', '/ 30 ቀን'),
                ),
                const SizedBox(height: 12),
                _simplePlan(
                  icon: Icons.extension_rounded,
                  color: const Color(0xFF7C3AED),
                  title: t('One Unit', 'አንድ ምዕራፍ'),
                  desc: t('Unlock a single unit', 'አንድ ምዕራፍ ብቻ ይክፈቱ'),
                  price: '10',
                  per: t('one-time', 'አንድ ጊዜ'),
                ),
                const SizedBox(height: 12),
                _simplePlan(
                  icon: Icons.card_giftcard_rounded,
                  color: const Color(0xFF059669),
                  title: t('Free Starter', 'ነፃ'),
                  desc: t('Sample lesson, limited notes and questions',
                      'ናሙና ትምህርት፣ የተወሰኑ ማስታወሻዎች እና ጥያቄዎች'),
                  price: '0',
                  per: '',
                ),
                const SizedBox(height: 10),
                _note(t(
                    'A plan covers the grade you selected. It does not unlock other grades.',
                    'ፓኬጁ የመረጡትን ክፍል ብቻ ይከፍታል። ሌሎች ክፍሎችን አይከፍትም።')),
                const SizedBox(height: 22),
                _sectionTitle(t('How to pay', 'እንዴት እንደሚከፍሉ')),
                _steps(),
                const SizedBox(height: 22),
                _sectionTitle(t('Payment accounts', 'የክፍያ አካውንቶች')),
                for (final a in _accounts) ...[
                  _accountCard(a),
                  const SizedBox(height: 12),
                ],
                _note(t(
                    'Always check the account name is Eyuel Tesfalem before you send money.',
                    'ገንዘብ ከመላክዎ በፊት የአካውንቱ ስም Eyuel Tesfalem መሆኑን ያረጋግጡ።')),
                const SizedBox(height: 22),
                _primaryButton(
                  icon: Icons.upload_file_rounded,
                  label: t('Upload payment receipt', 'የክፍያ ደረሰኝ ይላኩ'),
                  colors: const [Color(0xFF10B981), Color(0xFF047857)],
                  onTap: _openReceipt,
                ),
                const SizedBox(height: 10),
                _outlineButton(
                  icon: Icons.send_rounded,
                  label: t('Contact support on Telegram', 'በ Telegram ያግኙን'),
                  onTap: () => _launch(_telegramUrl),
                ),
                if (_hasWebsite) ...[
                  const SizedBox(height: 10),
                  _outlineButton(
                    icon: Icons.language_rounded,
                    label: t('Open our website', 'ድረ-ገጻችንን ይክፈቱ'),
                    onTap: () => _launch(AppConfig.pricePlanWebUrl.trim()),
                  ),
                ],
              ],
            ),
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
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDeco(border: accent),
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
        ],
      ),
    );
  }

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
    required IconData icon,
    required Color color,
    required String title,
    required String desc,
    required String price,
    required String per,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDeco(),
      child: Row(
        children: [
          _tile(icon, color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 15, fontWeight: FontWeight.w900, color: _text),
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
                    fontSize: 16, fontWeight: FontWeight.w900, color: color),
              ),
              if (per.isNotEmpty)
                Text(
                  per,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11, fontWeight: FontWeight.w600, color: _sub),
                ),
            ],
          ),
        ],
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

  Widget _outlineButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 19, color: const Color(0xFF2563EB)),
        label: Text(
          label,
          style: GoogleFonts.plusJakartaSans(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF2563EB)),
        ),
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: Color(0xFF2563EB), width: 1.4),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
    );
  }
}
