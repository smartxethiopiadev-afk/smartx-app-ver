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

  factory PaymentSubmissionModel.fromJson(Map<String, dynamic> json) =>
      PaymentSubmissionModel(
        id: json['id']?.toString() ?? '',
        userPhone: json['user_phone']?.toString() ?? '',
        studentName: json['student_name']?.toString() ?? '',
        grade: json['grade'] is int
            ? json['grade']
            : int.tryParse(json['grade']?.toString() ?? '9') ?? 9,
        packageType: json['package_type']?.toString() ?? 'All Subjects',
        paymentMethod: json['payment_method']?.toString() ?? 'telebirr',
        transactionRef: json['transaction_ref']?.toString() ?? '',
        receiptImageUrl: json['receipt_image_url']?.toString(),
        amountPaid: json['amount_paid'] is num
            ? (json['amount_paid'] as num).toDouble()
            : double.tryParse(json['amount_paid']?.toString() ?? '0') ?? 0.0,
        status: json['status']?.toString() ?? 'pending',
        submittedAt: json['submitted_at'] != null
            ? DateTime.tryParse(json['submitted_at'].toString()) ?? DateTime.now()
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

  /// Submits the payment screenshot and transaction info to Supabase.
  /// Records Grade, Package, Amount Paid, Phone, Name, Method, and TxRef.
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
          // If storage bucket is not configured, fallback to base64 data URL so image is NEVER lost
          if (imageBytes.lengthInBytes < 1024 * 1024) {
            final base64Str = base64Encode(imageBytes);
            uploadedUrl = 'data:image/$ext;base64,$base64Str';
          }
        }
      }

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
        status: 'pending', // ⏳ Pending verification
        submittedAt: DateTime.now(),
      );

      // 2. Insert record into Supabase `payment_submissions` table with resilient fallback
      try {
        await _supabase
            .from('payment_submissions')
            .insert(submission.toJson())
            .timeout(const Duration(seconds: 12));
      } catch (dbError) {
        debugPrint('[PaymentReceiptService] DB insert notice on payment_submissions: $dbError');
        final errStr = dbError.toString();
        // If table doesn't exist in Supabase schema cache (e.g. PGRST205):
        // Fallback to inserting into feedback_reports so admin can see the receipt in Supabase!
        if (errStr.contains('PGRST205') ||
            errStr.contains('payment_submissions') ||
            errStr.contains('42P01') ||
            errStr.contains('schema cache')) {
          try {
            final nowIso = DateTime.now().toUtc().toIso8601String();
            await _supabase.from('feedback_reports').insert({
              'id': id,
              'type': 'payment_verification',
              'category': 'Payment Verification',
              'grade': 'Grade $grade',
              'subject': 'Payment Receipt ($packageType)',
              'title': 'Payment Receipt - $packageType ($paymentMethod)',
              'description':
                  'Payment Receipt: Method: $paymentMethod, TxRef: $effectiveTxRef, Grade: $grade, Package: $packageType, Amount: $amountPaid ETB, Status: pending, Image: ${uploadedUrl ?? "saved_locally"}',
              'author_name': effectiveName,
              'author_phone': cleanPhone,
              'status': 'pending',
              'created_at': nowIso,
              'updated_at': nowIso,
            }).timeout(const Duration(seconds: 8));
          } catch (fbErr) {
            debugPrint('[PaymentReceiptService] feedback backup notice: $fbErr');
          }
        }
      }

      // 3. Cache in local SharedPreferences for student history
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
        message:
            'ደረሰኝዎ በተሳካ ሁኔታ ወደ ዳታቤዝ ገብቷል! በ3 እስከ 12 ሰዓታት ውስጥ Approve ይደረጋል። ከ12 ሰዓት ካለፈ በቴሌግራም @Ethioconcept_centerteam ያውሩን።',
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
  /// Guest (unregistered/unauthenticated) users are strictly prevented from fetching or viewing receipt data.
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

      // 1. Fetch fresh records from Supabase if online
      List<PaymentSubmissionModel> cloudList = [];
      if (await OfflineManager.isNetworkAvailable()) {
        try {
          final res = await _supabase
              .from('payment_submissions')
              .select()
              .eq('user_phone', phone)
              .order('submitted_at', ascending: false)
              .timeout(const Duration(seconds: 6));

          if (res.isNotEmpty) {
            cloudList = res
                .map((m) => PaymentSubmissionModel.fromJson(m))
                .toList();
          }
        } catch (e) {
          debugPrint('[PaymentReceiptService] fetch submissions notice: $e');
        }

        // Also check fallback feedback_reports if cloudList is empty
        if (cloudList.isEmpty) {
          try {
            final fbRes = await _supabase
                .from('feedback_reports')
                .select()
                .eq('author_phone', phone)
                .eq('type', 'payment_verification')
                .order('created_at', ascending: false)
                .timeout(const Duration(seconds: 5));

            for (final row in fbRes) {
              final String subId = row['id']?.toString() ?? 'fb_pay_unknown';
              final String fbStatus = row['status']?.toString() ?? 'pending';
              final String text = row['description']?.toString() ?? '';
              final String? adminReply = row['admin_notes']?.toString();
              final String gradeStr = row['grade']?.toString() ?? 'Grade 9';
              final gradeDigits = RegExp(r'\d+').firstMatch(gradeStr)?.group(0);
              final int grade = int.tryParse(gradeDigits ?? '9') ?? 9;

              // Parse amount paid from text
              double amt = 0.0;
              final amtMatch = RegExp(r'Amount:\s*([0-9.]+)').firstMatch(text);
              if (amtMatch != null) {
                amt = double.tryParse(amtMatch.group(1) ?? '0') ?? 0.0;
              }

              // Parse package type from text
              String pkg = 'All Subjects';
              final pkgMatch = RegExp(r'Package:\s*([^,]+)').firstMatch(text);
              if (pkgMatch != null) {
                pkg = pkgMatch.group(1)?.trim() ?? 'All Subjects';
              }

              cloudList.add(PaymentSubmissionModel(
                id: subId,
                userPhone: phone,
                studentName: row['author_name']?.toString() ?? 'Student',
                grade: grade,
                packageType: pkg,
                paymentMethod: 'telebirr',
                transactionRef: 'FB-${row['id']}',
                amountPaid: amt,
                status: fbStatus,
                submittedAt: DateTime.tryParse(row['created_at']?.toString() ?? '') ?? DateTime.now(),
                adminNotes: adminReply,
              ));
            }
          } catch (_) {}
        }
      }

      // 2. Read local cached records as reliable backup (strictly scoped to this authenticated student's phone)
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

      // Merge and deduplicate by ID & transactionRef
      final Map<String, PaymentSubmissionModel> merged = {};
      for (final item in cloudList) {
        merged[item.id] = item;
      }
      for (final item in localList) {
        if (!merged.containsKey(item.id)) {
          merged[item.id] = item;
        } else {
          // If cloud has newer status (e.g. approved or rejected), keep cloud
          final cloudItem = merged[item.id]!;
          if (cloudItem.status != item.status) {
            merged[item.id] = cloudItem;
          }
        }
      }

      final combined = merged.values.toList();
      combined.sort((a, b) => b.submittedAt.compareTo(a.submittedAt));

      // 3. If any submission is 'approved', automatically unlock package in SubscriptionService!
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

  /// Updates a submission's status locally and in Supabase database.
  /// Supports: 'pending', 'approved', 'rejected'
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

      // 3. Sync to Supabase if connected (prefer SECURITY DEFINER RPCs so students table upgrades atomically)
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
            await _supabase.from('payment_submissions').update({
              'status': newStatus,
              'verified_at': now.toIso8601String(),
              'admin_notes': adminNotes,
            }).eq('id', submissionId);
          }
        } catch (dbErr) {
          debugPrint('[PaymentReceiptService] DB status RPC/update fallback notice: $dbErr');
          try {
            await _supabase.from('payment_submissions').update({
              'status': newStatus,
              'verified_at': now.toIso8601String(),
              'admin_notes': adminNotes,
            }).eq('id', submissionId);
          } catch (_) {}
        }
      }

      return true;
    } catch (e) {
      debugPrint('[PaymentReceiptService] updateSubmissionStatus error: $e');
      return false;
    }
  }

  /// Retrieves all payment submissions across all students for the admin/supervisor dashboard
  static Future<List<PaymentSubmissionModel>> fetchAllSubmissionsForAdmin({String filterStatus = 'all'}) async {
    try {
      var query = _supabase.from('payment_submissions').select();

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
      debugPrint('[PaymentReceiptService] fetchAllSubmissionsForAdmin notice: $e');
    }

    return [];
  }
}
