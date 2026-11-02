import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'offline_manager.dart';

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
        packageType: json['package_type']?.toString() ?? 'all_subjects',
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
        adminNotes: json['admin_notes']?.toString(),
      );
}

/// Service to handle student payment screenshot uploads and database synchronization
class PaymentReceiptService {
  static const String _localReceiptsKey = 'payment_receipts_history_v1';
  static SupabaseClient get _supabase => Supabase.instance.client;

  /// Picks an image from the device gallery or camera
  static Future<XFile?> pickReceiptImage({ImageSource source = ImageSource.gallery}) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1600,
        maxHeight: 1600,
      );
      return picked;
    } catch (e) {
      debugPrint('[PaymentReceiptService] pick image notice: $e');
      return null;
    }
  }

  /// Submits the payment screenshot and phone number to Supabase
  static Future<bool> submitPaymentReceipt({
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
      final cleanPhone = userPhone.trim();
      final effectiveTxRef = transactionRef.trim().isNotEmpty
          ? transactionRef.trim()
          : 'TXN-${DateTime.now().millisecondsSinceEpoch}';
      final effectiveName = studentName.trim().isNotEmpty ? studentName.trim() : 'Student ($cleanPhone)';
      final String id = 'pay_${DateTime.now().millisecondsSinceEpoch}_${cleanPhone.replaceAll(RegExp(r'\D'), '')}';
      String? uploadedUrl;

      // 1. Upload image to Supabase Storage if bytes provided
      if (imageBytes != null && imageBytes.isNotEmpty) {
        try {
          final ext = fileExtension?.replaceAll('.', '') ?? 'jpg';
          final storagePath = 'receipts/${cleanPhone}_${DateTime.now().millisecondsSinceEpoch}.$ext';
          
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
          debugPrint('[PaymentReceiptService] storage upload notice (will still insert record): $storageError');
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
        status: 'pending',
        submittedAt: DateTime.now(),
      );

      // 2. Insert record into Supabase `payment_submissions` table
      final hasConn = await OfflineManager.isNetworkAvailable();
      if (hasConn) {
        try {
          await _supabase.from('payment_submissions').insert(submission.toJson());
        } catch (dbError) {
          debugPrint('[PaymentReceiptService] DB insert notice: $dbError');
        }
      }

      // 3. Cache in local SharedPreferences for instant student history display
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('student_phone', cleanPhone);
      final currentList = prefs.getStringList(_localReceiptsKey) ?? [];
      currentList.insert(0, jsonEncode(submission.toJson()));
      await prefs.setStringList(_localReceiptsKey, currentList);

      return true;
    } catch (e) {
      debugPrint('[PaymentReceiptService] submitPaymentReceipt error: $e');
      return false;
    }
  }

  /// Retrieves the list of submitted payment receipts for this student
  static Future<List<PaymentSubmissionModel>> getStudentSubmissions({String? filterPhone}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final phone = (filterPhone != null && filterPhone.trim().isNotEmpty)
          ? filterPhone.trim()
          : (prefs.getString('student_phone') ??
              prefs.getString('registered_phone') ??
              '');

      // 1. Read local cached records first
      final raw = prefs.getStringList(_localReceiptsKey) ?? [];
      final List<PaymentSubmissionModel> list = [];
      for (final s in raw) {
        try {
          list.add(PaymentSubmissionModel.fromJson(jsonDecode(s) as Map<String, dynamic>));
        } catch (_) {}
      }

      // 2. Fetch fresh records from Supabase if online
      if (phone.isNotEmpty && await OfflineManager.isNetworkAvailable()) {
        try {
          final res = await _supabase
              .from('payment_submissions')
              .select()
              .eq('user_phone', phone)
              .order('submitted_at', ascending: false);

          if (res.isNotEmpty) {
            final cloudList = res
                .map((m) => PaymentSubmissionModel.fromJson(m))
                .toList();

            // Merge & update cache
            prefs.setStringList(
              _localReceiptsKey,
              cloudList.map((m) => jsonEncode(m.toJson())).toList(),
            );
            return cloudList;
          }
        } catch (e) {
          debugPrint('[PaymentReceiptService] fetch submissions notice: $e');
        }
      }

      return list;
    } catch (e) {
      debugPrint('[PaymentReceiptService] getStudentSubmissions error: $e');
      return [];
    }
  }
}
