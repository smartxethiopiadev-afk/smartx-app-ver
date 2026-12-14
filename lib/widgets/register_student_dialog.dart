import 'package:material_ui/material_ui.dart';
import '../screens/register_student_screen.dart';

class RegisterStudentDialog extends StatelessWidget {
  final bool isDarkMode;
  final String languageCode;
  final int? initialGrade;
  final VoidCallback? onSuccess;

  const RegisterStudentDialog({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    this.initialGrade,
    this.onSuccess,
  });

  static Future<bool?> show(
    BuildContext context, {
    bool isDarkMode = false,
    String languageCode = 'am',
    int? initialGrade,
    VoidCallback? onSuccess,
  }) {
    return Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (ctx) => RegisterStudentScreen(
          isDarkMode: isDarkMode,
          languageCode: languageCode,
          initialGrade: initialGrade,
          onSuccess: onSuccess,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RegisterStudentScreen(
      isDarkMode: isDarkMode,
      languageCode: languageCode,
      initialGrade: initialGrade,
      onSuccess: onSuccess,
    );
  }
}