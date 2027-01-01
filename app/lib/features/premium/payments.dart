import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/widgets/format.dart';
import 'premium_access.dart';

enum PremiumPlan {
  yearly,
  season,
  monthly;

  int get months => switch (this) {
    yearly => 12,
    season => 3,
    monthly => 1,
  };
}

/// One WaafiPay payment, as the server records it.
class Payment {
  const Payment({
    required this.id,
    required this.referenceId,
    required this.plan,
    required this.amount,
    required this.currency,
    required this.phone,
    required this.status,
    required this.createdAt,
    this.transactionId,
    this.message,
    this.periodStart,
    this.periodEnd,
    this.paidAt,
  });

  final int id;
  final String referenceId;
  final String plan;
  final String amount;
  final String currency;
  final String phone;
  final String status;
  final String? transactionId;
  final String? message;
  final DateTime? periodStart;
  final DateTime? periodEnd;
  final DateTime? paidAt;
  final DateTime createdAt;

  bool get isPaid => status == 'approved' || status == 'manual';
  bool get isPending => status == 'pending';

  static DateTime? _d(Object? v) =>
      v == null ? null : DateTime.parse(v as String);

  factory Payment.fromJson(Map<String, dynamic> j) => Payment(
    id: j['id'] as int,
    referenceId: j['reference_id'] as String,
    plan: j['plan'] as String,
    amount: j['amount'] as String,
    currency: j['currency'] as String,
    phone: j['phone'] as String? ?? '',
    status: j['status'] as String,
    transactionId: j['transaction_id'] as String?,
    message: j['message'] as String?,
    periodStart: _d(j['period_start']),
    periodEnd: _d(j['period_end']),
    paidAt: _d(j['paid_at']),
    createdAt: _d(j['created_at'])!,
  );
}

sealed class PayResult {
  const PayResult();
}

class PayApproved extends PayResult {
  const PayApproved(this.payment);
  final Payment payment;
}

/// No answer came back. It may still have been paid: the admin sees it and can confirm it.
class PayNoAnswer extends PayResult {
  const PayNoAnswer();
}

class PayFailed extends PayResult {
  const PayFailed(this.message);
  final String? message;
}

/// Digits typed on an Arabic keyboard (٠-٩ or ۰-۹) become 0-9.
String westernDigits(String input) => input.replaceAllMapped(
  RegExp('[\u0660-\u0669\u06F0-\u06F9]'),
  (m) => '${m[0]!.codeUnitAt(0) & 0xF}',
);

/// Keeps only digits; accepts "61 234 5678", "0612345678", "+252 61 234 5678"
/// or "00252 61 234 5678" (the same forms the server accepts).
/// Returns the 9-digit local number, or null when it is not a wallet number.
String? normalizeWalletNumber(String input) {
  var d = input.replaceAll(RegExp(r'\D'), '');
  if (d.startsWith('00252')) d = d.substring(5);
  if (d.startsWith('252') && d.length >= 12) d = d.substring(3);
  if (d.startsWith('0') && d.length == 10) d = d.substring(1);
  return RegExp(r'^[679]\d{8}$').hasMatch(d) ? d : null;
}

class PaymentsRepository {
  PaymentsRepository(this.ref);
  final Ref ref;

  Dio get _dio => ref.read(dioProvider);

  /// Starts a payment. The server asks WaafiPay and waits for the student
  /// to approve on the phone, so this can take up to about 2 minutes.
  /// [shownPrice] is what the button said: the server refuses when it is not the price any more.
  Future<PayResult> pay(
    PremiumPlan plan,
    String phone,
    String shownPrice,
  ) async {
    final before =
        (ref.read(premiumActiveProvider)
            ? ref.read(premiumControllerProvider)?.until
            : null) ??
        ref.read(clockProvider)();
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/payments',
        data: {'plan': plan.name, 'phone': phone, 'shown_price': shownPrice},
        options: Options(
          receiveTimeout: const Duration(minutes: 3),
          validateStatus: (s) => s != null && (s < 300 || s == 402),
        ),
      );
      final body = res.data!;
      final payment = Payment.fromJson(body['payment'] as Map<String, dynamic>);
      if (res.statusCode == 402) return PayFailed(body['message'] as String?);
      if (res.statusCode == 202) {
        return await _findResult(before); // older servers
      }
      final premium = body['premium'] as Map<String, dynamic>?;
      final controller = ref.read(premiumControllerProvider.notifier);
      if (premium == null || !await controller.accept(premium)) {
        await controller.refresh();
      }
      return PayApproved(payment);
    } on DioException catch (e) {
      if (_answerLost(e)) return await _findResult(before);
      throw toApiException(e);
    }
  }

  /// True when the payment was sent but no real answer came back. It may still finish
  /// on the server, so the app looks up the result instead of calling it failed.
  static bool _answerLost(DioException e) => switch (e.type) {
    DioExceptionType.receiveTimeout => true,
    // The connection broke while waiting. Without internet it is a SocketException.
    DioExceptionType.connectionError => e.error is HttpException,
    // Dio reports a socket that breaks after the request was sent as "unknown".
    DioExceptionType.unknown =>
      e.error is SocketException || e.error is HttpException,
    // The web server in front gave up, or the server stopped half way.
    // Our own refusals always carry a code.
    DioExceptionType.badResponse =>
      e.response!.statusCode! >= 500 &&
          toApiException(e).code == 'http_${e.response!.statusCode}',
    _ => false,
  };

  /// Finds out by itself how the payment ended, while the student still sees "Approve on
  /// your phone". The server ends every payment within about 90 seconds.
  /// [before] is the Premium end date (or the time) when the payment started: a student
  /// renewing early has an older paid payment, so only a later end date means "paid now".
  Future<PayResult> _findResult(DateTime before) async {
    for (var i = 0; i < 24; i++) {
      await Future<void>.delayed(const Duration(seconds: 5));
      final Payment? newest;
      try {
        newest = (await history()).firstOrNull;
      } on ApiException {
        continue; // Still offline.
      }
      if (newest != null && newest.isPending) continue;
      if (newest != null &&
          newest.isPaid &&
          (newest.periodEnd?.isAfter(before) ?? false)) {
        await ref.read(premiumControllerProvider.notifier).refresh();
        return PayApproved(newest);
      }
      break;
    }
    return const PayNoAnswer();
  }

  Future<List<Payment>> history() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/payments');
      return [
        for (final p in res.data!['payments'] as List)
          Payment.fromJson(p as Map<String, dynamic>),
      ];
    } on DioException catch (e) {
      throw toApiException(e);
    }
  }
}

final paymentsRepositoryProvider = Provider(PaymentsRepository.new);

final paymentHistoryProvider = FutureProvider.autoDispose<List<Payment>>(
  (ref) => ref.read(paymentsRepositoryProvider).history(),
);
