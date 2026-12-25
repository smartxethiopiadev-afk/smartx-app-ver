import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'content_support_service.dart';
import 'credential_auth_service.dart';
import 'device_session_service.dart';
import 'offline_manager.dart';
import 'subscription_service.dart';
import 'supabase_failover_service.dart';

class PaymentSubmitResult {
  final bool success;
  final String message;
  final PaymentSubmissionModel? submission;

  const PaymentSubmitResult({
    required this.success,
    required this.message,
    this.submission,
  });
}

class PaymentSubmissionModel {
  final String id;
  final String userPhone;
  final String studentName;
  final int grade;
  final String packageType;
  final int durationMinutes;
  final String paymentMethod;
  final String transactionRef;
  final String? telegramFileId;
  final int? telegramMessageId;
  final String? receiptImageUrl;
  final double amountPaid;
  final String status;
  final DateTime submittedAt;
  final DateTime? verifiedAt;
  final String? adminNotes;

  const PaymentSubmissionModel({
    required this.id,
    required this.userPhone,
    required this.studentName,
    required this.grade,
    required this.packageType,
    this.durationMinutes = 525600,
    required this.paymentMethod,
    required this.transactionRef,
    this.telegramFileId,
    this.telegramMessageId,
    this.receiptImageUrl,
    this.amountPaid = 0.0,
    this.status = 'pending',
    required this.submittedAt,
    this.verifiedAt,
    this.adminNotes,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_phone': userPhone,
        'student_name': studentName,
        'grade': grade,
        'package_type': packageType,
        'duration_minutes': durationMinutes,
        'payment_method': paymentMethod,
        'transaction_ref': transactionRef,
        if (telegramFileId != null) 'telegram_file_id': telegramFileId,
        if (telegramMessageId != null)
          'telegram_message_id': telegramMessageId,
        'receipt_image_url': receiptImageUrl,
        'amount_paid': amountPaid,
        'status': status,
        'submitted_at': submittedAt.toIso8601String(),
        if (verifiedAt != null) 'verified_at': verifiedAt!.toIso8601String(),
        'admin_notes': adminNotes,
      };

  factory PaymentSubmissionModel.fromJson(Map<String, dynamic> json) =>
      PaymentSubmissionModel(
        id: json['id']?.toString() ?? '',
        userPhone: json['user_phone']?.toString() ?? '',
        studentName: json['student_name']?.toString() ?? '',
        grade: json['grade'] is int
            ? json['grade'] as int
            : int.tryParse(json['grade']?.toString() ?? '9') ?? 9,
        packageType: json['package_type']?.toString() ?? 'All Subjects',
        durationMinutes: json['duration_minutes'] is int
            ? json['duration_minutes'] as int
            : int.tryParse(json['duration_minutes']?.toString() ?? '525600') ??
                525600,
        paymentMethod: json['payment_method']?.toString() ?? 'telegram_receipt',
        transactionRef: json['transaction_ref']?.toString() ?? '',
        telegramFileId: json['telegram_file_id']?.toString(),
        telegramMessageId: json['telegram_message_id'] is int
            ? json['telegram_message_id'] as int
            : int.tryParse(json['telegram_message_id']?.toString() ?? ''),
        receiptImageUrl: json['receipt_image_url']?.toString(),
        amountPaid: json['amount_paid'] is num
            ? (json['amount_paid'] as num).toDouble()
            : double.tryParse(json['amount_paid']?.toString() ?? '0') ?? 0.0,
        status: json['status']?.toString() ?? 'pending',
        submittedAt: json['submitted_at'] != null
            ? DateTime.tryParse(json['submitted_at'].toString()) ??
                DateTime.now()
            : DateTime.now(),
        verifiedAt: json['verified_at'] != null
            ? DateTime.tryParse(json['verified_at'].toString())
            : null,
        adminNotes: json['admin_notes']?.toString(),
      );

  PaymentSubmissionModel copyWith({
    String? id,
    String? userPhone,
    String? studentName,
    int? grade,
    String? packageType,
    int? durationMinutes,
    String? paymentMethod,
    String? transactionRef,
    String? telegramFileId,
    int? telegramMessageId,
    String? receiptImageUrl,
    double? amountPaid,
    String? status,
    DateTime? submittedAt,
    DateTime? verifiedAt,
    String? adminNotes,
  }) {
    return PaymentSubmissionModel(
      id: id ?? this.id,
      userPhone: userPhone ?? this.userPhone,
      studentName: studentName ?? this.studentName,
      grade: grade ?? this.grade,
      packageType: packageType ?? this.packageType,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      transactionRef: transactionRef ?? this.transactionRef,
      telegramFileId: telegramFileId ?? this.telegramFileId,
      telegramMessageId: telegramMessageId ?? this.telegramMessageId,
      receiptImageUrl: receiptImageUrl ?? this.receiptImageUrl,
      amountPaid: amountPaid ?? this.amountPaid,
      status: status ?? this.status,
      submittedAt: submittedAt ?? this.submittedAt,
      verifiedAt: verifiedAt ?? this.verifiedAt,
      adminNotes: adminNotes ?? this.adminNotes,
    );
  }
}



class PaymentReceiptService {
  static const String _localReceiptsKey = 'payment_receipts_history_v2';

  static String resolvePackageId(String packageType, int grade) {
    final safeGrade = [9, 10, 11, 12].contains(grade) ? grade : 9;
    // Several packages are sent as a comma separated list.
    return packageType
        .split(',')
        .map((id) => SubscriptionService.normalizePackageId(
              id,
              fallbackGrade: safeGrade,
            ))
        .toSet()
        .join(',');
  }

  static Future<XFile?> pickReceiptImage({
    ImageSource source = ImageSource.gallery,
  }) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        imageQuality: 75,
        maxWidth: 1200,
        maxHeight: 1200,
      );
      return picked;
    } catch (e) {
      debugPrint('[PaymentReceiptService] pick image notice: $e');
      return null;
    }
  }

  /// Sends receipt photo + package metadata to Cloudflare Worker -> Admin Telegram Bot,
  /// which stores only `telegram_file_id` & `telegram_message_id` in Supabase `payment_submissions`.
  static Future<PaymentSubmitResult> submitPaymentReceipt({
    required String userPhone,
    String studentName = '',
    int grade = 9,
    String packageType = 'Receipt Submission',
    int durationMinutes = 525600,
    String paymentMethod = 'telegram_receipt',
    String transactionRef = '',
    double amountPaid = 0.0,
    Uint8List? imageBytes,
    String? fileExtension,
  }) async {
    try {
      final bool isAuth = await CredentialAuthService.isAuthenticated();
      if (!isAuth) {
        return const PaymentSubmitResult(
          success: false,
          message: 'እባክዎ ደረሰኝ ከመላክዎ በፊት መጀመሪያ በመለያዎ ይግቡ (Login)።',
        );
      }

      final cleanPhone = SubscriptionService.sanitizeEthiopianPhone(userPhone);
      if (cleanPhone.isEmpty ||
          cleanPhone.length < 9 ||
          userPhone.toLowerCase().contains('guest')) {
        return const PaymentSubmitResult(
          success: false,
          message: 'እባክዎ ትክክለኛ ስልክ ቁጥር ያስገቡ።',
        );
      }

      if (imageBytes == null || imageBytes.isEmpty) {
        return const PaymentSubmitResult(
          success: false,
          message: 'እባክዎ የደረሰኝ ፎቶ ይምረጡ።',
        );
      }

      final hasConn = await OfflineManager.isNetworkAvailable();
      if (!hasConn) {
        return const PaymentSubmitResult(
          success: false,
          message: 'ኢንተርኔት የለም። ደረሰኙን ለመላክ እባክዎ ዳታ ወይም ዋይፋይ ያብሩ።',
        );
      }

      final baseWorkerUrl = AppConfig.paymentWorkerBaseUrl.trim();
      if (baseWorkerUrl.isEmpty || baseWorkerUrl.contains('YOUR-SUBDOMAIN')) {
        return const PaymentSubmitResult(
          success: false,
          message:
              'የደረሰኝ መላኪያ ሰርቨር (Worker URL) ገና አልተገናኘም። እባክዎ በቴሌግራም @Ethioconcept_centerteam ያውሩን።',
        );
      }

      final sessionToken = await SessionService.getSessionToken();
      final deviceId = await DeviceService.getPersistentDeviceId();
      if (sessionToken.isEmpty || deviceId.isEmpty) {
        return const PaymentSubmitResult(
          success: false,
          message: 'የመለያ ጊዜዎ (Session) አልተገኘም። እባክዎ እንደገና በመለያዎ ይግቡ።',
        );
      }

      final effectiveTxRef = transactionRef.trim().isNotEmpty
          ? transactionRef.trim()
          : 'REC-${DateTime.now().millisecondsSinceEpoch}';
      final effectiveName = studentName.trim().isNotEmpty
          ? studentName.trim()
          : 'Student ($cleanPhone)';
      final resolvedPkg = resolvePackageId(packageType, grade);

      final rawExt = (fileExtension ?? 'jpg').replaceAll('.', '').toLowerCase();
      final ext =
          ['jpg', 'jpeg', 'png', 'webp'].contains(rawExt) ? rawExt : 'jpg';

      final cleanBase = baseWorkerUrl.endsWith('/')
          ? baseWorkerUrl.substring(0, baseWorkerUrl.length - 1)
          : baseWorkerUrl;
      final endpoint = Uri.parse('$cleanBase/submit-receipt');

      final req = http.MultipartRequest('POST', endpoint);
      req.fields['user_phone'] = cleanPhone;
      req.fields['student_name'] = effectiveName;
      req.fields['grade'] = '$grade';
      req.fields['package_type'] = resolvedPkg;
      req.fields['duration_minutes'] = '$durationMinutes';
      req.fields['payment_method'] = paymentMethod;
      req.fields['transaction_ref'] = effectiveTxRef;
      req.fields['amount_paid'] = '$amountPaid';
      req.fields['session_token'] = sessionToken;
      req.fields['device_id'] = deviceId;

      req.files.add(
        http.MultipartFile.fromBytes(
          'receipt',
          imageBytes,
          filename: 'receipt_${DateTime.now().millisecondsSinceEpoch}.$ext',
        ),
      );
      final streamedResp =
          await req.send().timeout(const Duration(seconds: 35));
      final resp = await http.Response.fromStream(streamedResp);

      Map<String, dynamic> decoded = {};
      try {
        final rawDecoded = jsonDecode(resp.body);
        if (rawDecoded is Map) {
          decoded = Map<String, dynamic>.from(rawDecoded);
        }
      } catch (_) {}

      if (resp.statusCode < 200 ||
          resp.statusCode >= 300 ||
          decoded['success'] != true) {
        final serverMsg = decoded['message']?.toString().trim() ?? '';
        return PaymentSubmitResult(
          success: false,
          message: serverMsg.isNotEmpty
              ? serverMsg
              : 'ደረሰኙን ወደ Telegram መላክ አልተቻለም (${resp.statusCode})። እባክዎ እንደገና ይሞክሩ።',
        );
      }

      PaymentSubmissionModel submission;
      if (decoded['submission'] is Map) {
        submission = PaymentSubmissionModel.fromJson(
          Map<String, dynamic>.from(decoded['submission'] as Map),
        );
      } else {
        submission = PaymentSubmissionModel(
          id: 'pay_${DateTime.now().millisecondsSinceEpoch}',
          userPhone: cleanPhone,
          studentName: effectiveName,
          grade: grade,
          packageType: resolvedPkg,
          durationMinutes: durationMinutes,
          paymentMethod: paymentMethod,
          transactionRef: effectiveTxRef,
          amountPaid: amountPaid,
          status: 'pending',
          submittedAt: DateTime.now(),
        );
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('student_phone', cleanPhone);
      final currentList = prefs.getStringList(_localReceiptsKey) ?? [];
      currentList.removeWhere((item) {
        try {
          final m = jsonDecode(item) as Map<String, dynamic>;
          return m['id'] == submission.id ||
              m['transaction_ref'] == effectiveTxRef;
        } catch (_) {
          return false;
        }
      });
      currentList.insert(0, jsonEncode(submission.toJson()));
      await prefs.setStringList(_localReceiptsKey, currentList);

      return PaymentSubmitResult(
        success: true,
        message:
            'ደረሰኝዎ በተሳካ ሁኔታ ወደ Telegram ድጋፍ ቡድናችን ተልኳል! አድሚኑ እንዳጸደቀው በ Account → ክፍያ እና ፓኬጅ ገጽ ላይ "🚀 Start Your Package" የሚል ቁልፍ ይመጣልዎታል።',
        submission: submission,
      );
    } catch (e) {
      debugPrint('[PaymentReceiptService] submitPaymentReceipt error: $e');
      return const PaymentSubmitResult(
        success: false,
        message: 'የደረሰኝ መላክ ችግር አጋጥሟል። እባክዎ ኢንተርኔትዎን አረጋግጠው እንደገና ይሞክሩ።',
      );
    }
  }

  static Future<List<PaymentSubmissionModel>> getStudentSubmissions({
    String? filterPhone,
  }) async {
    try {
      final bool isAuth = await CredentialAuthService.isAuthenticated();
      if (!isAuth) {
        return [];
      }

      final prefs = await SharedPreferences.getInstance();
      final phone = (filterPhone != null && filterPhone.trim().isNotEmpty)
          ? filterPhone.trim()
          : (prefs.getString('student_phone') ??
              prefs.getString('registered_phone') ??
              prefs.getString('user_phoneNumber') ??
              '');

      if (phone.isEmpty ||
          phone.toLowerCase() == 'guest' ||
          phone == 'ያልተመዘገበ') {
        return [];
      }

      List<PaymentSubmissionModel> cloudList = [];
      if (await OfflineManager.isNetworkAvailable()) {
        try {
          final sessionToken = await SessionService.getSessionToken();
          final deviceId = await DeviceService.getPersistentDeviceId();
          final res = await SupabaseFailoverService.rpc(
            'get_student_submissions_strict',
            params: {
              'p_phone_number':
                  SubscriptionService.sanitizeEthiopianPhone(phone),
              'p_session_token': sessionToken,
              'p_device_id': deviceId,
            },
          ).timeout(const Duration(seconds: 8));

          if (res is Map &&
              res['success'] == true &&
              res['submissions'] is List) {
            final list = res['submissions'] as List;
            cloudList = list
                .whereType<Map>()
                .map((m) => PaymentSubmissionModel.fromJson(
                    Map<String, dynamic>.from(m)))
                .toList();
          }
        } catch (e) {
          debugPrint('[PaymentReceiptService] fetch submissions notice: $e');
        }
      }
      
      final raw = prefs.getStringList(_localReceiptsKey) ?? [];
      final List<PaymentSubmissionModel> localList = [];
      final cleanTargetPhone =
          SubscriptionService.sanitizeEthiopianPhone(phone);
      for (final s in raw) {
        try {
          final item = PaymentSubmissionModel.fromJson(
            jsonDecode(s) as Map<String, dynamic>,
          );
          final itemPhone =
              SubscriptionService.sanitizeEthiopianPhone(item.userPhone);
          if (itemPhone == cleanTargetPhone || item.userPhone.trim() == phone) {
            localList.add(item);
          }
        } catch (_) {}
      }

      final Map<String, PaymentSubmissionModel> merged = {};
      for (final item in cloudList) {
        merged[item.id] = item;
      }
      for (final item in localList) {
        if (!merged.containsKey(item.id)) {
          merged[item.id] = item;
        } else {
          final cloudItem = merged[item.id]!;
          if (cloudItem.status != item.status) {
            merged[item.id] = cloudItem;
          }
        }
      }

      final combined = merged.values.toList();
      combined.sort((a, b) => b.submittedAt.compareTo(a.submittedAt));

      if (combined.any((sub) => sub.status == 'approved')) {
        try {
          await SubscriptionService.syncWithSupabase(phone);
        } catch (_) {}
      }

      return combined;
    } catch (e) {
      debugPrint('[PaymentReceiptService] getStudentSubmissions error: $e');
      return [];
    }
  }

  static Future<bool> updateSubmissionStatus({
    required String submissionId,
    required String newStatus,
    String? adminNotes,
    int? grade,
    String? packageType,
  }) async {
    try {
      final now = DateTime.now();
      final prefs = await SharedPreferences.getInstance();

      final raw = prefs.getStringList(_localReceiptsKey) ?? [];
      final List<PaymentSubmissionModel> list = [];
      PaymentSubmissionModel? targetItem;

      for (final s in raw) {
        try {
          var item = PaymentSubmissionModel.fromJson(
            jsonDecode(s) as Map<String, dynamic>,
          );
          if (item.id == submissionId || item.transactionRef == submissionId) {
            item = item.copyWith(
              status: newStatus,
              verifiedAt: now,
              adminNotes: adminNotes ?? item.adminNotes,
            );
            targetItem = item;
          }
          list.add(item);
        } catch (_) {}
      }

      if (list.isNotEmpty) {
        await prefs.setStringList(
          _localReceiptsKey,
          list.map((e) => jsonEncode(e.toJson())).toList(),
        );
      }

      if (await OfflineManager.isNetworkAvailable()) {
        try {
          if (newStatus == 'approved') {
            await SupabaseFailoverService.rpc(
              'approve_payment_submission',
              params: {
                'p_submission_id': submissionId,
                if (adminNotes != null && adminNotes.isNotEmpty)
                  'p_admin_notes': adminNotes,
              },
            ).timeout(const Duration(seconds: 8));
          } else if (newStatus == 'rejected') {
            await SupabaseFailoverService.rpc(
              'reject_payment_submission',
              params: {
                'p_submission_id': submissionId,
                if (adminNotes != null && adminNotes.isNotEmpty)
                  'p_reason': adminNotes,
              },
            ).timeout(const Duration(seconds: 8));
          } else {
            await SupabaseFailoverService.client
                .from('payment_submissions')
                .update({
              'status': newStatus,
              'verified_at': now.toIso8601String(),
              'admin_notes': adminNotes,
            }).eq('id', submissionId);
          }
        } catch (dbErr) {
          debugPrint(
            '[PaymentReceiptService] DB status RPC/update fallback notice: $dbErr',
          );
        }

        if (newStatus == 'approved' && targetItem != null) {
          try {
            await SubscriptionService.syncWithSupabase(targetItem.userPhone);
          } catch (_) {}
        }
      }

      return true;
    } catch (e) {
      debugPrint('[PaymentReceiptService] updateSubmissionStatus error: $e');
      return false;
    }
  }

  static Future<List<PaymentSubmissionModel>> fetchAllSubmissionsForAdmin({
    String filterStatus = 'all',
  }) async {
    try {
      var query =
          SupabaseFailoverService.client.from('payment_submissions').select();

      if (filterStatus != 'all') {
        query = query.eq('status', filterStatus);
      }

      final response = await query
          .order('submitted_at', ascending: false)
          .timeout(const Duration(seconds: 6));

      if (response.isNotEmpty) {
        return response
            .map((r) => PaymentSubmissionModel.fromJson(r))
            .toList();
      }
    } catch (e) {
      debugPrint(
        '[PaymentReceiptService] fetchAllSubmissionsForAdmin notice: $e',
      );
    }

    return [];
  }
}


