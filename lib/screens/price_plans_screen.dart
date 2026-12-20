import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/curriculum_units.dart';
import '../services/subscription_service.dart';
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
  late int _grade;
  bool _showMore = false;
  String? _subject; // curriculum subject id, e.g. 'Mathematics'
  int? _unitNo; // 1-based unit number for the One Unit plan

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

  // Duration options (label en, label am, days) shared by timed plans.
  static const List<List<Object>> _durations = [
    ['Weekly', 'ሳምንታዊ', 7],
    ['Monthly', 'ወርሃዊ', 30],
    ['Yearly', 'ዓመታዊ', 365],
  ];

  // Launch prices (ETB) from the Ethio Concept Center plan: weekly/monthly/yearly.
  static const Map<String, List<int>> _timedPrices = {
    'full': [35, 99, 799],
    'notes': [15, 45, 349],
    'questions': [20, 59, 449],
  };

  // Plan id -> index into _durations currently chosen (default monthly).
  final Map<String, int> _durIdx = {'full': 1, 'notes': 1, 'questions': 1};

  @override
  void initState() {
    super.initState();
    final g = widget.grade ?? 9;
    _grade = [9, 10, 11, 12].contains(g) ? g : 9;
    final sub = widget.subject;
    if (sub != null) {
      final slug = SubscriptionService.normalizeSubjectSlug(sub);
      for (final s in _subjectsForGrade) {
        if (SubscriptionService.normalizeSubjectSlug(s[0]) == slug) {
          _subject = s[0];
          break;
        }
      }
      if (_subject != null && widget.unitNumber != null) {
        _unitNo = widget.unitNumber;
        _selectedPlan = 'unit';
        _showMore = true;
      }
    }
  }

  /// Subjects offered per grade: [id, English, Amharic].
  List<List<String>> get _subjectsForGrade => [
        ['Mathematics', 'Mathematics', 'ሂሳብ'],
        ['Physics', 'Physics', 'ፊዚክስ'],
        ['Chemistry', 'Chemistry', 'ኬሚስትሪ'],
        ['Biology', 'Biology', 'ስነ-ህይወት'],
        ['English', 'English', 'እንግሊዝኛ'],
        if (_grade == 9 || _grade == 10) ['Civics', 'Civics', 'የዜግነት ትምህርት'],
        if (_grade == 11 || _grade == 12)
          ['Agriculture', 'Agriculture', 'ግብርና'],
        ['Geography', 'Geography', 'ጂኦግራፊ'],
        ['History', 'History', 'ታሪክ'],
        ['Economics', 'Economics', 'ኢኮኖሚክስ'],
        ['ICT', 'ICT', 'ICT'],
      ];

  String _subjectName(String id) {
    for (final s in _subjectsForGrade) {
      if (s[0] == id) return _am ? s[2] : s[1];
    }
    return id;
  }

  List<Map<String, dynamic>> get _unitsOfSubject {
    final sub = _subject;
    if (sub == null) return const [];
    try {
      return CurriculumUnits.getUnits(subjectId: sub, grade: _grade);
    } catch (_) {
      return const [];
    }
  }

  /// True while a subject / unit plan still needs the student's pick.
  bool get _needsPick {
    if (_selectedPlan == 'subject') return _subject == null;
    if (_selectedPlan == 'unit') return _subject == null || _unitNo == null;
    return false;
  }

  bool get _isTimed => _timedPrices.containsKey(_selectedPlan);
  int get _selDur => _durIdx[_selectedPlan] ?? 1;

  /// Backend package id used to pre-select the receipt form (null = let the
  /// student choose, e.g. one subject / one unit are confirmed by support).
  String? get _receiptPackage {
    switch (_selectedPlan) {
      case 'full':
        return 'pkg_grade_$_grade';
      case 'notes':
        return 'pkg_grade_${_grade}_note';
      case 'questions':
        return 'pkg_grade_${_grade}_quiz';
      case 'exam':
        return _grade == 12 ? 'pkg_exam_12' : null;
      case 'subject':
        return _subject == null
            ? null
            : SubscriptionService.getSubjectPackageId(_grade, _subject!);
      case 'unit':
        return (_subject == null || _unitNo == null)
            ? null
            : SubscriptionService.getUnitPackageId(_grade, _subject!, _unitNo!);
      default:
        return null;
    }
  }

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
        return _subject == null
            ? t('One Subject', 'አንድ ትምህርት')
            : '${t('One Subject', 'አንድ ትምህርት')} · ${_subjectName(_subject!)}';
      case 'exam':
        return t('Exam Prep Pass', 'የፈተና ዝግጅት');
      case 'unit':
        return (_subject == null || _unitNo == null)
            ? t('One Unit', 'አንድ ምዕራፍ')
            : '${_subjectName(_subject!)} · ${t('Unit', 'ምዕራፍ')} $_unitNo';
      case 'notes':
        return t('Notes Only', 'ማስታወሻ ብቻ');
      case 'questions':
        return t('Questions Only', 'ጥያቄ ብቻ');
      case 'free':
        return t('Free Starter', 'ነፃ');
      default:
        return t('Full Access', 'ሙሉ አገልግሎት');
    }
  }

  String get _selectedPrice {
    switch (_selectedPlan) {
      case 'subject':
        return '25 ETB / ${t('30 days', '30 ቀን')}';
      case 'exam':
        return '49 ETB / ${t('30 days', '30 ቀን')}';
      case 'unit':
        return '10 ETB';
      default:
        if (_isTimed) {
          final d = _durations[_selDur];
          return '${_timedPrices[_selectedPlan]![_selDur]} ETB / ${t('${d[2]} days', '${d[2]} ቀን')}';
        }
        return '';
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
      defaultGrade: _grade,
      defaultPackage: _receiptPackage,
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
                      _gradePicker(),
                      const SizedBox(height: 18),
                      _sectionTitle(t('Choose your plan', 'ፓኬጅዎን ይምረጡ')),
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
                          t('Try the app before you pay',
                              'ከመክፈልዎ በፊት መተግበሪያውን ይሞክሩ'),
                        ],
                      ),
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
                        extra: _subjectPicker(const Color(0xFF2563EB)),
                      ),
                      const SizedBox(height: 12),
                      _timedPlan(
                        id: 'full',
                        icon: Icons.workspace_premium_rounded,
                        color: const Color(0xFF2563EB),
                        name: t('Full Access', 'ሙሉ አገልግሎት'),
                        desc: t('All subjects in your grade',
                            'በክፍልዎ ያሉ ሁሉም ትምህርቶች'),
                        badge: t('Best value', 'ምርጥ ዋጋ'),
                        perks: [
                          t('All subjects, videos, notes & quizzes',
                              'ሁሉም ትምህርቶች፣ ቪዲዮዎች፣ ማስታወሻዎች እና ጥያቄዎች'),
                          t('Offline downloads', 'ከመስመር ውጭ ማውረድ'),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _moreToggle(),
                      if (_showMore) ...[
                        const SizedBox(height: 12),
                        _timedPlan(
                          id: 'notes',
                          icon: Icons.sticky_note_2_rounded,
                          color: const Color(0xFF0891B2),
                          name: t('Notes Only', 'ማስታወሻ ብቻ'),
                          desc: t('Short notes for every subject in your grade',
                              'ለክፍልዎ ሁሉም ትምህርቶች አጫጭር ማስታወሻዎች'),
                          perks: [
                            t('PDF short notes, downloadable',
                                'አጫጭር የ PDF ማስታወሻዎች፣ ማውረድ ይቻላል'),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _timedPlan(
                          id: 'questions',
                          icon: Icons.quiz_rounded,
                          color: const Color(0xFFDB2777),
                          name: t('Questions Only', 'ጥያቄ ብቻ'),
                          desc: t('Practice questions with answers & explanations',
                              'መልስና ማብራሪያ ያላቸው የልምምድ ጥያቄዎች'),
                          perks: [
                            t('Quizzes and exam practice',
                                'ጥያቄዎች እና የፈተና ልምምድ'),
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
                          extra: _unitPicker(const Color(0xFF7C3AED)),
                        ),
                      ],
                      const SizedBox(height: 14),
                      _termsCard(),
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
              onPressed: free ? () => Navigator.of(context).maybePop() : _onBuy,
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

  void _onBuy() {
    if (_needsPick) {
      _snack(
          _selectedPlan == 'unit'
              ? t('Choose the subject and unit first',
                  'መጀመሪያ ትምህርቱን እና ምዕራፉን ይምረጡ')
              : t('Choose a subject first', 'መጀመሪያ ትምህርቱን ይምረጡ'),
          error: true);
      return;
    }
    _startPackage();
  }

  Widget _chip(String label, bool on, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: on
              ? color
              : (_light ? const Color(0xFFEEF2F8) : const Color(0xFF0B132B)),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: on ? Colors.white : _sub,
          ),
        ),
      ),
    );
  }

  Widget _subjectPicker(Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t('Choose the subject', 'ትምህርቱን ይምረጡ'),
          style: GoogleFonts.plusJakartaSans(
              fontSize: 12.5, fontWeight: FontWeight.w900, color: _text),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (final s in _subjectsForGrade)
              _chip(_am ? s[2] : s[1], _subject == s[0], color, () {
                setState(() {
                  if (_subject != s[0]) _unitNo = null;
                  _subject = s[0];
                });
              }),
          ],
        ),
      ],
    );
  }

  Widget _unitPicker(Color color) {
    final units = _unitsOfSubject;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _subjectPicker(color),
        const SizedBox(height: 12),
        Text(
          t('Choose the unit', 'ምዕራፉን ይምረጡ'),
          style: GoogleFonts.plusJakartaSans(
              fontSize: 12.5, fontWeight: FontWeight.w900, color: _text),
        ),
        const SizedBox(height: 8),
        if (_subject == null)
          Text(
            t('Pick a subject to see its units.',
                'ምዕራፎቹን ለማየት መጀመሪያ ትምህርት ይምረጡ።'),
            style: GoogleFonts.plusJakartaSans(
                fontSize: 12, fontWeight: FontWeight.w600, color: _sub),
          )
        else if (units.isEmpty)
          Text(
            t('No units found for this subject.',
                'ለዚህ ትምህርት ምዕራፎች አልተገኙም።'),
            style: GoogleFonts.plusJakartaSans(
                fontSize: 12, fontWeight: FontWeight.w600, color: _sub),
          )
        else
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (int i = 0; i < units.length; i++)
                _chip(
                  '${t('Unit', 'ምዕራፍ')} ${i + 1}',
                  _unitNo == i + 1,
                  color,
                  () => setState(() => _unitNo = i + 1),
                ),
            ],
          ),
        if (_unitNo != null && _unitNo! >= 1 && _unitNo! <= units.length) ...[
          const SizedBox(height: 8),
          Text(
            '${units[_unitNo! - 1]['enUnit'] ?? ''}',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 12, fontWeight: FontWeight.w700, color: color),
          ),
        ],
      ],
    );
  }

  Widget _gradePicker() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t('Your grade', 'ክፍልዎ'),
            style: GoogleFonts.plusJakartaSans(
                fontSize: 13.5, fontWeight: FontWeight.w900, color: _text),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final g in [9, 10, 11, 12]) ...[
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() {
                      _grade = g;
                      _subject = null;
                      _unitNo = null;
                    }),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _grade == g
                            ? const Color(0xFF2563EB)
                            : (_light
                                ? const Color(0xFFEEF2F8)
                                : const Color(0xFF0B132B)),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        t('G$g', '$gኛ'),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          color: _grade == g ? Colors.white : _sub,
                        ),
                      ),
                    ),
                  ),
                ),
                if (g != 12) const SizedBox(width: 8),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Text(
            t('A plan unlocks only the grade you choose, never other grades.',
                'ፓኬጅ የሚከፍተው የመረጡትን ክፍል ብቻ ነው፤ ሌሎች ክፍሎችን አይከፍትም።'),
            style: GoogleFonts.plusJakartaSans(
                fontSize: 11.5, fontWeight: FontWeight.w600, color: _sub),
          ),
        ],
      ),
    );
  }

  Widget _moreToggle() {
    return GestureDetector(
      onTap: () => setState(() => _showMore = !_showMore),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: _cardDeco(),
        child: Row(
          children: [
            Icon(Icons.tune_rounded, color: _sub, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                t('More options: Notes, Questions, Exam Prep, One Unit',
                    'ተጨማሪ አማራጮች፡ ማስታወሻ፣ ጥያቄ፣ የፈተና ዝግጅት፣ አንድ ምዕራፍ'),
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5, fontWeight: FontWeight.w800, color: _text),
              ),
            ),
            Icon(
                _showMore
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
                color: _sub),
          ],
        ),
      ),
    );
  }

  Widget _termsCard() {
    final items = [
      [
        Icons.event_available_rounded,
        t('Start and expiry dates are shown after we confirm your payment.',
            'የመጀመሪያና የማብቂያ ቀን ክፍያዎን ካረጋገጥን በኋላ ይታያል።')
      ],
      [
        Icons.autorenew_rounded,
        t('Renewal is manual. We never charge you automatically.',
            'እድሳት በእጅ ነው። በራስ-ሰር ገንዘብ አንቆርጥም።')
      ],
      [
        Icons.upgrade_rounded,
        t('Want a bigger plan? Pay for it and send the receipt again.',
            'ትልቅ ፓኬጅ ይፈልጋሉ? ይክፈሉና ደረሰኙን እንደገና ይላኩ።')
      ],
    ];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF59E0B).withValues(alpha: _light ? 0.10 : 0.14),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(items[i][0] as IconData,
                    size: 18, color: const Color(0xFFD97706)),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    items[i][1] as String,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.3,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                        color: _text),
                  ),
                ),
              ],
            ),
            if (i != items.length - 1) const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  /// Weekly / Monthly / Yearly plan card with a duration switch.
  Widget _timedPlan({
    required String id,
    required IconData icon,
    required Color color,
    required String name,
    required String desc,
    required List<String> perks,
    String? badge,
  }) {
    final prices = _timedPrices[id]!;
    final idx = _durIdx[id] ?? 1;
    final days = _durations[idx][2] as int;
    final price = prices[idx];
    final bool selected = _selectedPlan == id;
    final int yearlySave = prices[1] * 12 - prices[2];
    final int yearlyPct = (yearlySave * 100 / (prices[1] * 12)).round();
    return GestureDetector(
      onTap: () => setState(() => _selectedPlan = id),
      child: Container(
        padding: const EdgeInsets.all(16),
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
                      Text(name,
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: _text)),
                      Text(desc,
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _sub)),
                    ],
                  ),
                ),
                if (badge != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(badge,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            color: Colors.white)),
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
                children: List.generate(_durations.length, (i) {
                  final on = i == idx;
                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() {
                        _durIdx[id] = i;
                        _selectedPlan = id;
                      }),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: on ? color : Colors.transparent,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Text(
                          _am
                              ? _durations[i][1] as String
                              : _durations[i][0] as String,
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
                Text('$price',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 38,
                        fontWeight: FontWeight.w900,
                        height: 1,
                        color: _text)),
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('ETB / ${t('$days days', '$days ቀን')}',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: _sub)),
                ),
              ],
            ),
            if (idx == 2) ...[
              const SizedBox(height: 6),
              Text(
                t('Saves $yearlySave ETB (about $yearlyPct%) vs 12 monthly payments.',
                    'ከ12 ወርሃዊ ክፍያዎች ጋር ሲነጻጸር $yearlySave ብር (ወደ $yearlyPct%) ይቆጥባሉ።'),
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF059669)),
              ),
            ],
            const SizedBox(height: 12),
            for (final p in perks) _perk(p, color),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 42,
              child: selected
                  ? ElevatedButton.icon(
                      onPressed: _onBuy,
                      icon: const Icon(Icons.shopping_bag_rounded, size: 18),
                      label: Text(t('Buy now', 'አሁን ግዛ'),
                          style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w900, fontSize: 13.5)),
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
                      child: Text(t('Select', 'ምረጥ'),
                          style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w900,
                              fontSize: 13.5,
                              color: color)),
                    ),
            ),
          ],
        ),
      ),
    );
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
    Widget? extra,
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
            if (extra != null && selected) ...[
              const SizedBox(height: 12),
              extra,
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 42,
              child: selected
                  ? ElevatedButton.icon(
                      onPressed: id == 'free' ? null : _onBuy,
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
