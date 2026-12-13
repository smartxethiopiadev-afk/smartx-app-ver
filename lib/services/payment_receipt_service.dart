import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'offline_manager.dart';
import 'subscription_service.dart';
import 'credential_auth_service.dart';
import 'device_session_service.dart';
import 'supabase_failover_service.dart';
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

class PaymentSubmissionModel {
  final String id;
  final String userPhone;
  final String studentName;
  final int grade;
  final String packageType;
  final int durationMinutes;
  final String paymentMethod;
  final String transactionRef;
  final String? receiptImageUrl;
  final double amountPaid;
  final String status;
  final DateTime submittedAt;
  final DateTime? verifiedAt;
  final String? adminNotes;

  PaymentSubmissionModel({
    required this.id,
    required this.userPhone,
    required this.studentName,
    required this.grade,
    required this.packageType,
    this.durationMinutes = 525600,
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
        'duration_minutes': durationMinutes,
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
        durationMinutes: json['duration_minutes'] is int
            ? json['duration_minutes']
            : int.tryParse(json['duration_minutes']?.toString() ?? '525600') ??
                525600,
        paymentMethod: json['payment_method']?.toString() ?? 'receipt_upload',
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
    int? durationMinutes,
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
      durationMinutes: durationMinutes ?? this.durationMinutes,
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

class PaymentReceiptService {
  static const String _localReceiptsKey = 'payment_receipts_history_v2';
    
  
  
  
  

  static String resolvePackageId(String packageType, int grade) {
    final safeGrade = [9, 10, 11, 12].contains(grade) ? grade : 9;
    return SubscriptionService.normalizePackageId(
      packageType,
      fallbackGrade: safeGrade,
    );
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

  static Future<PaymentSubmitResult> submitPaymentReceipt({
    required String userPhone,
    String studentName = '',
    int grade = 9,
    String packageType = 'Receipt Submission',
    String paymentMethod = 'receipt_upload',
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
          message: 'እባክዎ ደረሰኝ ከመላክዎ በፊት መጀመሪያ በመለያዎ ይግቡ (Login)።',
        );
      }

      final cleanPhone = userPhone.trim();
      if (cleanPhone.isEmpty ||
          cleanPhone.toLowerCase() == 'guest' ||
          cleanPhone == 'ያልተመዘገበ') {
        return PaymentSubmitResult(
          success: false,
          message: 'እባክዎ ትክክለኛ ስልክ ቁጥር ያስገቡ።',
        );
      }

      if (imageBytes == null || imageBytes.isEmpty) {
        return PaymentSubmitResult(
          success: false,
          message: 'እባክዎ የደረሰኝ ፎቶ ይምረጡ።',
        );
      }

      final hasConn = await OfflineManager.isNetworkAvailable();
      if (!hasConn) {
        return PaymentSubmitResult(
          success: false,
          message: 'ኢንተርኔት የለም። ደረሰኙን ለመላክ እባክዎ ዳታ ወይም ዋይፋይ ያብሩ።',
        );
      }

      final effectiveTxRef = transactionRef.trim().isNotEmpty
          ? transactionRef.trim()
          : 'REC-${DateTime.now().millisecondsSinceEpoch}';
      final effectiveName = studentName.trim().isNotEmpty
          ? studentName.trim()
          : 'Student ($cleanPhone)';
      final sanitizedDigits = cleanPhone.replaceAll(RegExp(r'\D'), '');
      final String id =
          'pay_${DateTime.now().millisecondsSinceEpoch}_$sanitizedDigits';

      final rawExt = (fileExtension ?? 'jpg').replaceAll('.', '').toLowerCase();
      final ext =
          ['jpg', 'jpeg', 'png', 'webp'].contains(rawExt) ? rawExt : 'jpg';
      final contentMime = ext == 'jpg' ? 'image/jpeg' : 'image/$ext';
      final storagePath =
          'receipts/${sanitizedDigits}_${DateTime.now().millisecondsSinceEpoch}.$ext';

      
      
      String? uploadedUrl;
      try {
        await SupabaseFailoverService.client.storage
            .from('payment_receipts')
            .uploadBinary(
              storagePath,
              imageBytes,
              fileOptions: FileOptions(
                contentType: contentMime,
                upsert: true,
              ),
            );
        uploadedUrl = SupabaseFailoverService.client.storage
            .from('payment_receipts')
            .getPublicUrl(storagePath);
      } catch (storageError) {
        debugPrint('[PaymentReceiptService] Storage notice: $storageError');
        if (imageBytes.lengthInBytes < 1024 * 1024) {
          final base64Str = base64Encode(imageBytes);
          uploadedUrl = 'data:$contentMime;base64,$base64Str';
        } else {
          return PaymentSubmitResult(
            success: false,
            message:
                'የደረሰኝ ፎቶውን ወደ Storage መጫን አልተቻለም። እባክዎ አነስ ያለ ፎቶ ይሞክሩ ወይም በቴሌግራም @Ethioconcept_centerteam ያውሩን።',
          );
        }
      }

      var submission = PaymentSubmissionModel(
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
        submittedAt: DateTime.now(),
      );

      bool insertedToDb = false;
      String? lastDbCode;

      try {
        await SupabaseFailoverService.client
            .from('payment_submissions')
            .insert(submission.toJson())
            .timeout(const Duration(seconds: 12));
        insertedToDb = true;
      } on PostgrestException catch (dbErr) {
        lastDbCode = dbErr.code;
        debugPrint(
          '[PaymentReceiptService] insert error (${dbErr.code}): ${dbErr.message}',
        );
        if (dbErr.code == '22P02' ||
            dbErr.message.toLowerCase().contains('uuid')) {
          try {
            final payloadWithoutId =
                Map<String, dynamic>.from(submission.toJson())..remove('id');
            final inserted = await SupabaseFailoverService.client
                .from('payment_submissions')
                .insert(payloadWithoutId)
                .select()
                .maybeSingle()
                .timeout(const Duration(seconds: 12));
            if (inserted != null) {
              submission = PaymentSubmissionModel.fromJson(inserted);
            }
            insertedToDb = true;
          } catch (retryErr) {
            debugPrint('[PaymentReceiptService] uuid retry notice: $retryErr');
          }
        }
      } catch (dbErr) {
        debugPrint('[PaymentReceiptService] insert notice: $dbErr');
      }

      if (!insertedToDb) {
        try {
          final rpcRes = await SupabaseFailoverService.rpc(
            'submit_payment_receipt',
            params: {
              'p_id': id,
              'p_user_phone': cleanPhone,
              'p_student_name': effectiveName,
              'p_grade': grade,
              'p_package_type': packageType,
              'p_payment_method': paymentMethod,
              'p_transaction_ref': effectiveTxRef,
              'p_receipt_image_url': uploadedUrl,
              'p_amount_paid': amountPaid,
            },
          ).timeout(const Duration(seconds: 12));
          if (rpcRes is Map && rpcRes['success'] == true) {
            final serverId = rpcRes['id']?.toString();
            if (serverId != null && serverId.isNotEmpty) {
              submission = submission.copyWith(id: serverId);
            }
            insertedToDb = true;
          }
        } catch (rpcErr) {
          debugPrint('[PaymentReceiptService] rpc submit notice: $rpcErr');
        }
      }
      
      
      

      if (!insertedToDb) {
        final codeTag = lastDbCode != null ? ' ($lastDbCode)' : '';
        return PaymentSubmitResult(
          success: false,
          message:
              'ደረሰኙን ወደ ዳታቤዝ ማስገባት አልተቻለም$codeTag። እባክዎ ቆይተው ይሞክሩ ወይም በቴሌግራም @Ethioconcept_centerteam ያውሩን።',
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
            'ደረሰኝዎ በተሳካ ሁኔታ ወደ ዳታቤዝ ገብቷል። የድጋፍ ቡድናችን ደረሰኝዎን አጣርቶ ከ3 እስከ 12 ሰዓታት ባለው ጊዜ ውስጥ መለያዎን ያጸድቃል (Approve ያደርጋል)። ከ12 ሰዓት በላይ ከቆየ በቴሌግራም @Ethioconcept_centerteam ያውሩን።',
        submission: submission,
      );
    } catch (e) {
      debugPrint('[PaymentReceiptService] submitPaymentReceipt error: $e');
      return PaymentSubmitResult(
        success: false,
        message: 'የደረሰኝ መላክ ስህተት አጋጥሟል፡ $e',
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
              'p_phone_number': SubscriptionService.sanitizeEthiopianPhone(phone),
              'p_session_token': sessionToken,
              'p_device_id': deviceId,
            },
          ).timeout(const Duration(seconds: 8));

          if (res is Map && res['success'] == true && res['submissions'] is List) {
            final list = res['submissions'] as List;
            cloudList = list
                .whereType<Map>()
                .map((m) =>
                    PaymentSubmissionModel.fromJson(Map<String, dynamic>.from(m)))
                .toList();
          }
        } catch (e) {
          debugPrint('[PaymentReceiptService] fetch submissions notice: $e');
        }
      }

      final raw = prefs.getStringList(_localReceiptsKey) ?? [];
      final List<PaymentSubmissionModel> localList = [];
      final cleanTargetPhone = SubscriptionService.sanitizeEthiopianPhone(phone);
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

      // Package & expiry source of truth is strictly Supabase `students` table
      // (`pending_packages`, `unlocked_packages`, `package_expiries`) — NO local 365-day unlock!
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
          try {
            await SupabaseFailoverService.client
                .from('payment_submissions')
                .update({
              'status': newStatus,
              'verified_at': now.toIso8601String(),
              'admin_notes': adminNotes,
            }).eq('id', submissionId);
          } catch (_) {}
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