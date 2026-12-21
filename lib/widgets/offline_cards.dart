import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import '../services/offline_manager.dart';

/// Cards of the Offline Downloads pages (quiz sets and PDF short notes).

const Color _expiredColor = Color(0xFFD97706);

String _savedOn(int millis) {
  final d = DateTime.fromMillisecondsSinceEpoch(millis);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year}';
}

class _CardFrame extends StatelessWidget {
  final Color color;
  final bool isDark;
  final Widget child;

  const _CardFrame({
    required this.color,
    required this.isDark,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withValues(alpha: isDark ? 0.4 : 0.2)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: isDark ? 0.14 : 0.12),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

Widget _pill(IconData icon, String label, Color color) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.13),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12.5, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    ),
  );
}

/// A downloaded practice / exam question set.
class OfflineQuizCard extends StatelessWidget {
  final OfflineQuestionPackage pkg;
  final Color color;
  final bool isDark;
  final bool isAm;
  final bool isExpired;

  /// [type] is 'all', 'multiple_choice', 'true_false', 'blank_space' or
  /// 'matching'.
  final void Function(String type) onPractice;
  final VoidCallback onExam;
  final VoidCallback onDelete;

  const OfflineQuizCard({
    super.key,
    required this.pkg,
    required this.color,
    required this.isDark,
    required this.isAm,
    required this.isExpired,
    required this.onPractice,
    required this.onExam,
    required this.onDelete,
  });

  String _t(String en, String am) => isAm ? am : en;

  @override
  Widget build(BuildContext context) {
    final accent = isExpired ? _expiredColor : color;
    final sub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final practice = pkg.practiceQuestionsCount;
    final types = <(String, String, int)>[
      ('multiple_choice', _t('Choice', 'ምርጫ'), pkg.mcqCount),
      ('true_false', _t('True / False', 'እውነት / ሐሰት'), pkg.trueFalseCount),
      ('blank_space', _t('Blank', 'ባዶ ቦታ'), pkg.blankCount),
      ('matching', _t('Matching', 'አዛምድ'), pkg.matchingCount),
    ].where((t) => t.$3 > 0).toList();

    return _CardFrame(
      color: accent,
      isDark: isDark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(14, 14, 4, 14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [accent, Color.lerp(accent, Colors.black, 0.35)!],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: isExpired
                      ? const Icon(Icons.lock_clock_rounded,
                          color: Colors.white, size: 26)
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text(
                              'UNIT',
                              style: TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w900,
                                color: Colors.white70,
                              ),
                            ),
                            Text(
                              '${pkg.unit}',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 20,
                                height: 1.1,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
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
                        pkg.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${pkg.formattedSize} · ${_savedOn(pkg.downloadedAt)}',
                        style: const TextStyle(
                            fontSize: 11, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: _t('Delete', 'አጥፋ'),
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline_rounded,
                      color: Colors.white, size: 21),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isExpired) ...[
                  Text(
                    _t(
                        'Access expired. Your questions are saved: renew to open them.',
                        'ጊዜው አልቋል። ጥያቄዎቹ ተቀምጠዋል፤ ለመክፈት ያድሱ።'),
                    style: TextStyle(fontSize: 12, color: sub),
                  ),
                  const SizedBox(height: 10),
                ] else if (types.length > 1) ...[
                  Text(
                    _t('Practice one question type', 'በአንድ የጥያቄ አይነት ይለማመዱ'),
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: sub),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 7,
                    runSpacing: 4,
                    children: [
                      for (final (key, label, count) in types)
                        ActionChip(
                          label: Text('$label · $count'),
                          labelStyle: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white : accent,
                          ),
                          side: BorderSide(
                              color: accent.withValues(alpha: 0.35)),
                          backgroundColor: accent.withValues(alpha: 0.08),
                          onPressed: () => onPractice(key),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                Row(
                  children: [
                    if (practice > 0)
                      Expanded(
                        child: _action(
                          icon: Icons.school_rounded,
                          label: _t('Practice', 'ልምምድ'),
                          count: practice,
                          background: const Color(0xFF059669),
                          onTap: () => onPractice('all'),
                        ),
                      ),
                    if (practice > 0 && pkg.examCount > 0)
                      const SizedBox(width: 10),
                    if (pkg.examCount > 0)
                      Expanded(
                        child: _action(
                          icon: Icons.timer_rounded,
                          label: _t('Exam', 'ፈተና'),
                          count: pkg.examCount,
                          background: const Color(0xFF2563EB),
                          onTap: onExam,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _action({
    required IconData icon,
    required String label,
    required int count,
    required Color background,
    required VoidCallback onTap,
  }) {
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(isExpired ? Icons.lock_open_rounded : icon, size: 18),
      label: Text(
        isExpired ? _t('Unlock', 'ክፈት') : '$label ($count)',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900),
      ),
      style: ElevatedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        backgroundColor: isExpired ? _expiredColor : background,
        foregroundColor: Colors.white,
        elevation: 0,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}

/// A downloaded PDF short note.
class OfflinePdfCard extends StatelessWidget {
  final OfflinePdfModel item;
  final Color color;
  final bool isDark;
  final bool isAm;
  final bool isExpired;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  const OfflinePdfCard({
    super.key,
    required this.item,
    required this.color,
    required this.isDark,
    required this.isAm,
    required this.isExpired,
    required this.onOpen,
    required this.onDelete,
  });

  String _t(String en, String am) => isAm ? am : en;

  @override
  Widget build(BuildContext context) {
    final accent = isExpired ? _expiredColor : color;
    final text = isDark ? Colors.white : const Color(0xFF0F172A);
    final sub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return _CardFrame(
      color: accent,
      isDark: isDark,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                // Page-shaped thumbnail
                Container(
                  width: 66,
                  height: 86,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [accent, Color.lerp(accent, Colors.black, 0.35)!],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(12),
                      topRight: Radius.circular(24),
                      bottomLeft: Radius.circular(12),
                      bottomRight: Radius.circular(12),
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isExpired
                            ? Icons.lock_clock_rounded
                            : Icons.picture_as_pdf_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'UNIT ${item.unit}',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: text,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${item.formattedSize} · ${_savedOn(item.downloadedAt)}',
                        style: TextStyle(fontSize: 11, color: sub),
                      ),
                      const SizedBox(height: 8),
                      isExpired
                          ? _pill(Icons.lock_open_rounded,
                              _t('Renew to open', 'ለመክፈት ያድሱ'), _expiredColor)
                          : _pill(
                              Icons.offline_pin_rounded,
                              _t('Read offline', 'ያለ ኢንተርኔት ያንብቡ'),
                              const Color(0xFF10B981)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: _t('Delete', 'አጥፋ'),
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline_rounded,
                      color: Color(0xFFEF4444), size: 21),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
