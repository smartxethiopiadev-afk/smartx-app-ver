import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'offline_manager.dart';
import 'subscription_service.dart';
import 'credential_auth_service.dart';

/// Result object for payment submission with database confirmation
class PaymentSubmitResult {
  final bool success;
  final String message;
  final PaymentSubmissionModel? submission;

  PaymentSubmitResult({
    required this.success,
    required this.message,
    this.submission,
  });
}

/// Represents a submitted payment receipt for package verification
class PaymentSubmissionModel {
  final String id;
  final String userPhone;
  final String studentName;
  final int grade;
  final String packageType;
  final String paymentMethod; // 'telebirr', 'cbe', 'bank_transfer'
  final String transactionRef;
  final String? receiptImageUrl;
  final double amountPaid;
  final String status; // 'pending', 'approved', 'rejected'
  final DateTime submittedAt;
  final DateTime? verifiedAt;
  final String? adminNotes;

  PaymentSubmissionModel({
    required this.id,
    required this.userPhone,
    required this.studentName,
    required this.grade,
    required this.packageType,
    required this.paymentMethod,
    required this.transactionRef,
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
        'payment_method': paymentMethod,
        'transaction_ref': transactionRef,
        'receipt_image_url': receiptImageUrl,
        'amount_paid': amountPaid,
        'status': status,
        'submitted_at': submittedAt.toIso8601String(),
        if (verifiedAt != null) 'verified_at': verifiedAt!.toIso8601String(),
        'admin_notes': adminNotes,
      };

  factory PaymentSubmissionModel.fromJson(Map<String, dynamic> json) {
    int parsedGrade = 9;
    if (json['grade_int'] is num) {
      parsedGrade = (json['grade_int'] as num).toInt();
    } else if (json['grade'] is num) {
      parsedGrade = (json['grade'] as num).toInt();
    } else {
      final rawGrade = json['grade']?.toString() ?? '9';
      final digits = RegExp(r'\d+').firstMatch(rawGrade)?.group(0);
      parsedGrade = int.tryParse(digits ?? '9') ?? 9;
    }

    return PaymentSubmissionModel(
      id: json['id']?.toString() ?? '',
      userPhone: (json['user_phone'] ?? json['author_phone'] ?? '').toString(),
      studentName: (json['student_name'] ?? json['author_name'] ?? '').toString(),
      grade: parsedGrade,
      packageType: (json['package_type'] ?? json['subject'] ?? 'All Subjects').toString(),
      paymentMethod: json['payment_method']?.toString() ?? 'telebirr',
      transactionRef: json['transaction_ref']?.toString() ?? '',
      receiptImageUrl: json['receipt_image_url']?.toString(),
      amountPaid: json['amount_paid'] is num
          ? (json['amount_paid'] as num).toDouble()
          : double.tryParse(json['amount_paid']?.toString() ?? '0') ?? 0.0,
      status: json['status']?.toString() ?? 'pending',
      submittedAt: (json['submitted_at'] ?? json['created_at']) != null
          ? DateTime.tryParse((json['submitted_at'] ?? json['created_at']).toString()) ?? DateTime.now()
          : DateTime.now(),
      verifiedAt: json['verified_at'] != null
          ? DateTime.tryParse(json['verified_at'].toString())
          : null,
      adminNotes: (json['admin_notes'] ?? json['admin_response'])?.toString(),
    );
  }

  PaymentSubmissionModel copyWith({
    String? id,
    String? userPhone,
    String? studentName,
    int? grade,
    String? packageType,
    String? paymentMethod,
    String? transactionRef,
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
      paymentMethod: paymentMethod ?? this.paymentMethod,
      transactionRef: transactionRef ?? this.transactionRef,
      receiptImageUrl: receiptImageUrl ?? this.receiptImageUrl,
      amountPaid: amountPaid ?? this.amountPaid,
      status: status ?? this.status,
      submittedAt: submittedAt ?? this.submittedAt,
      verifiedAt: verifiedAt ?? this.verifiedAt,
      adminNotes: adminNotes ?? this.adminNotes,
    );
  }
}

/// Service to handle student payment screenshot uploads and database synchronization
/// backed by unified `public.feedback_reports` (`type = 'payment_receipt'`).
class PaymentReceiptService {
  static const String _localReceiptsKey = 'payment_receipts_history_v2';
  static SupabaseClient get _supabase => Supabase.instance.client;

  /// Resolves canonical package ID stored in `public.students.unlocked_packages`
  static String resolvePackageId(String packageType, int grade) {
    final safeGrade = [9, 10, 11, 12].contains(grade) ? grade : 9;
    return SubscriptionService.normalizePackageId(
      packageType,
      fallbackGrade: safeGrade,
    );
  }

  /// Picks an image from the device gallery or camera
  static Future<XFile?> pickReceiptImage({ImageSource source = ImageSource.gallery}) async {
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

  /// Submits the payment screenshot and transaction info to Supabase `feedback_reports`.
  static Future<PaymentSubmitResult> submitPaymentReceipt({
    required String userPhone,
    String studentName = '',
    int grade = 9,
    String packageType = 'All Subjects',
    String paymentMethod = 'telebirr',
    String transactionRef = '',
    double amountPaid = 0.0,
    Uint8List? imageBytes,
    String? fileExtension,
  }) async {
    try {
      final bool isAuth = await CredentialAuthService.isAuthenticated();
      if (!isAuth) {
        return PaymentSubmitResult(
          success: false,
          message: 'እባክዎ ደረሰኝ ከመላክዎ በፊት መጀመሪያ ይመዝገቡ። / Please register first before uploading a payment receipt.',
        );
      }

      final cleanPhone = userPhone.trim();
      if (cleanPhone.isEmpty ||
          cleanPhone.toLowerCase() == 'guest' ||
          cleanPhone == 'ያልተመዘገበ') {
        return PaymentSubmitResult(
          success: false,
          message: 'እባክዎ ትክክለኛ ስልክ ቁጥር ያስገቡ (Phone number is required)',
        );
      }

      final hasConn = await OfflineManager.isNetworkAvailable();
      if (!hasConn) {
        return PaymentSubmitResult(
          success: false,
          message: 'ኢንተርኔት የለም። ደረሰኙ ወደ ዳታቤዝ እስካልገባ ድረስ ምዝገባው አይጠናቀቅም። እባክዎ ኢንተርኔት ያብሩ።',
        );
      }

      final effectiveTxRef = transactionRef.trim().isNotEmpty
          ? transactionRef.trim()
          : 'TXN-${DateTime.now().millisecondsSinceEpoch}';
      final effectiveName = studentName.trim().isNotEmpty ? studentName.trim() : 'Student ($cleanPhone)';
      final String id = 'pay_${DateTime.now().millisecondsSinceEpoch}_${cleanPhone.replaceAll(RegExp(r'\D'), '')}';
      String? uploadedUrl;

      // 1. Upload screenshot image if available
      if (imageBytes != null && imageBytes.isNotEmpty) {
        final ext = fileExtension?.replaceAll('.', '') ?? 'jpg';
        final storagePath = 'receipts/${cleanPhone}_${DateTime.now().millisecondsSinceEpoch}.$ext';

        try {
          await _supabase.storage.from('payment_receipts').uploadBinary(
                storagePath,
                imageBytes,
                fileOptions: FileOptions(
                  contentType: 'image/$ext',
                  upsert: true,
                ),
              );
          uploadedUrl = _supabase.storage.from('payment_receipts').getPublicUrl(storagePath);
        } catch (storageError) {
          debugPrint('[PaymentReceiptService] storage upload notice, fallback to base64: $storageError');
          if (imageBytes.lengthInBytes < 1024 * 1024) {
            final base64Str = base64Encode(imageBytes);
            uploadedUrl = 'data:image/$ext;base64,$base64Str';
          }
        }
      }

      final now = DateTime.now();
      final submission = PaymentSubmissionModel(
        id: id,
        userPhone: cleanPhone,
        studentName: effectiveName,
        grade: grade,
        packageType: packageType,
        paymentMethod: paymentMethod,
        transactionRef: effectiveTxRef,
        receiptImageUrl: uploadedUrl,
        amountPaid: amountPaid,
        status: 'pending',
        submittedAt: now,
      );

      // 2. Insert record into unified Supabase `feedback_reports` table
      try {
        await _supabase.from('feedback_reports').insert({
          'id': id,
          'type': 'payment_receipt',
          'category': 'Payment Receipt',
          'rating': 5,
          'grade': 'Grade $grade',
          'grade_int': grade,
          'subject': packageType,
          'unit_number': 1,
          'title': 'Payment Receipt ($packageType)',
          'description':
              'Method: $paymentMethod, TxRef: $effectiveTxRef, Grade: $grade, Package: $packageType, Amount: $amountPaid ETB',
          'author_name': effectiveName,
          'author_phone': cleanPhone,
          'urgency': 'normal',
          'status': 'pending',
          'user_phone': cleanPhone,
          'student_name': effectiveName,
          'package_type': packageType,
          'payment_method': paymentMethod,
          'transaction_ref': effectiveTxRef,
          'receipt_image_url': uploadedUrl,
          'amount_paid': amountPaid,
          'submitted_at': now.toIso8601String(),
          'created_at': now.toIso8601String(),
          'updated_at': now.toIso8601String(),
        }).timeout(const Duration(seconds: 12));
      } catch (dbError) {
        debugPrint('[PaymentReceiptService] DB insert error on feedback_reports: $dbError');
        return PaymentSubmitResult(
          success: false,
          message: 'ደረሰኙን ወደ ዳታቤዝ ማስገባት አልተቻለም። እባክዎ ኢንተርኔትዎን አረጋግጠው እንደገና ይሞክሩ። ($dbError)',
        );
      }

      // 3. Cache in local SharedPreferences for fast student history
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('student_phone', cleanPhone);
      final currentList = prefs.getStringList(_localReceiptsKey) ?? [];
      currentList.removeWhere((item) {
        try {
          final m = jsonDecode(item) as Map<String, dynamic>;
          return m['id'] == id || m['transaction_ref'] == effectiveTxRef;
        } catch (_) {
          return false;
        }
      });
      currentList.insert(0, jsonEncode(submission.toJson()));
      await prefs.setStringList(_localReceiptsKey, currentList);

      return PaymentSubmitResult(
        success: true,
        message: 'ደረሰኝዎ በተሳካ ሁኔታ ተመዝግቧል! ክፍያዎ በመጠባበቅ ላይ (Pending) ነው። አድሚኑ ፈትሾ አካውንትዎን በቅርቡ ያነቃል።',
        submission: submission,
      );
    } catch (e) {
      debugPrint('[PaymentReceiptService] submitPaymentReceipt error: $e');
      return PaymentSubmitResult(
        success: false,
        message: 'የደረሰኝ ምዝገባ ስህተት አጋጥሟል፡ $e',
      );
    }
  }

  /// Retrieves the list of submitted payment receipts for the authenticated student.
  static Future<List<PaymentSubmissionModel>> getStudentSubmissions({String? filterPhone}) async {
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

      // 1. Fetch fresh records from unified feedback_reports if online
      List<PaymentSubmissionModel> cloudList = [];
      if (await OfflineManager.isNetworkAvailable()) {
        try {
          final res = await _supabase
              .from('feedback_reports')
              .select()
              .eq('type', 'payment_receipt')
              .or('user_phone.eq.$phone,author_phone.eq.$phone')
              .order('submitted_at', ascending: false)
              .timeout(const Duration(seconds: 6));

          if (res.isNotEmpty) {
            cloudList = res
                .map((m) => PaymentSubmissionModel.fromJson(Map<String, dynamic>.from(m)))
                .toList();
          }
        } catch (e) {
          debugPrint('[PaymentReceiptService] fetch submissions notice: $e');
        }
      }

      // 2. Read local cached records scoped to this authenticated student's phone
      final raw = prefs.getStringList(_localReceiptsKey) ?? [];
      final List<PaymentSubmissionModel> localList = [];
      final cleanTargetPhone = SubscriptionService.sanitizeEthiopianPhone(phone);
      for (final s in raw) {
        try {
          final item = PaymentSubmissionModel.fromJson(jsonDecode(s) as Map<String, dynamic>);
          final itemPhone = SubscriptionService.sanitizeEthiopianPhone(item.userPhone);
          if (itemPhone == cleanTargetPhone || item.userPhone.trim() == phone) {
            localList.add(item);
          }
        } catch (_) {}
      }

      // Merge and deduplicate by ID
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

      // 3. Auto-unlock approved packages
      for (final sub in combined) {
        if (sub.status == 'approved') {
          final pkgId = resolvePackageId(sub.packageType, sub.grade);
          try {
            await SubscriptionService.unlockPackage(pkgId);
          } catch (_) {}
        }
      }

      return combined;
    } catch (e) {
      debugPrint('[PaymentReceiptService] getStudentSubmissions error: $e');
      return [];
    }
  }

  /// Updates a submission's status locally and in Supabase `feedback_reports`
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

      // 1. Update in local cache
      final raw = prefs.getStringList(_localReceiptsKey) ?? [];
      final List<PaymentSubmissionModel> list = [];
      PaymentSubmissionModel? targetItem;

      for (final s in raw) {
        try {
          var item = PaymentSubmissionModel.fromJson(jsonDecode(s) as Map<String, dynamic>);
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

      // 2. If approved, unlock package in SubscriptionService
      if (newStatus == 'approved' && targetItem != null) {
        final pkgId = resolvePackageId(
          packageType ?? targetItem.packageType,
          grade ?? targetItem.grade,
        );
        await SubscriptionService.unlockPackage(pkgId);
      }

      // 3. Sync to Supabase via SECURITY DEFINER RPCs or unified feedback_reports update
      if (await OfflineManager.isNetworkAvailable()) {
        try {
          if (newStatus == 'approved') {
            await _supabase.rpc('approve_payment_submission', params: {
              'p_submission_id': submissionId,
              if (adminNotes != null && adminNotes.isNotEmpty) 'p_admin_notes': adminNotes,
            }).timeout(const Duration(seconds: 8));
          } else if (newStatus == 'rejected') {
            await _supabase.rpc('reject_payment_submission', params: {
              'p_submission_id': submissionId,
              if (adminNotes != null && adminNotes.isNotEmpty) 'p_reason': adminNotes,
            }).timeout(const Duration(seconds: 8));
          } else {
            await _supabase
                .from('feedback_reports')
                .update({
                  'status': newStatus,
                  'verified_at': now.toIso8601String(),
                  'admin_notes': adminNotes ?? '',
                  'updated_at': now.toIso8601String(),
                })
                .eq('id', submissionId)
                .eq('type', 'payment_receipt');
          }
        } catch (dbErr) {
          debugPrint('[PaymentReceiptService] DB status RPC/update fallback notice: $dbErr');
          try {
            await _supabase
                .from('feedback_reports')
                .update({
                  'status': newStatus,
                  'verified_at': now.toIso8601String(),
                  'admin_notes': adminNotes ?? '',
                  'updated_at': now.toIso8601String(),
                })
                .eq('id', submissionId)
                .eq('type', 'payment_receipt');
          } catch (_) {}
        }
      }

      return true;
    } catch (e) {
      debugPrint('[PaymentReceiptService] updateSubmissionStatus error: $e');
      return false;
    }
  }

  /// Retrieves all payment submissions across all students for admin review
  static Future<List<PaymentSubmissionModel>> fetchAllSubmissionsForAdmin({String filterStatus = 'all'}) async {
    try {
      var query = _supabase
          .from('feedback_reports')
          .select()
          .eq('type', 'payment_receipt');

      if (filterStatus != 'all') {
        query = query.eq('status', filterStatus);
      }

      final response = await query
          .order('created_at', ascending: false)
          .timeout(const Duration(seconds: 6));

      if (response.isNotEmpty) {
        return response
            .map((r) => PaymentSubmissionModel.fromJson(Map<String, dynamic>.from(r)))
            .toList();
      }
    } catch (e) {
      debugPrint('[PaymentReceiptService] fetchAllSubmissionsForAdmin notice: $e');
    }

    return [];
  }
}
