import 'package:dio/dio.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/constants/backend_capabilities.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/utils/notification_parser.dart';
import 'api_response.dart';

class TransactionRemoteDataSource {
  final Dio _dio;

  TransactionRemoteDataSource({Dio? dio}) : _dio = dio ?? DioClient.sharedDio;

  Future<List<Map<String, dynamic>>> getTransactions({
    required String walletId,
    String? type,
    int page = 0,
    int size = 20,
  }) async {
    final res = await getTransactionsPage(walletId: walletId, type: type, page: page, size: size);
    return res['items'] as List<Map<String, dynamic>>;
  }

  Future<Map<String, dynamic>> getTransactionsPage({
    required String walletId,
    String? type,
    int page = 0,
    int size = 20,
  }) async {
    final response = await _dio.get(
      ApiConstants.transactions,
      queryParameters: {
        'walletId': walletId,
        if (type != null) 'type': type,
        'page': page,
        'size': size,
      },
    );
    final json = Map<String, dynamic>.from(response.data as Map);
    final data = json['data'];
    List rawList = [];
    bool isLast = false;
    int totalElements = 0;
    int totalPages = 1;

    if (data is List) {
      rawList = data;
      isLast = rawList.length < size;
      totalElements = rawList.length;
    } else if (data is Map) {
      if (data['content'] is List) {
        rawList = data['content'] as List;
      }
      isLast = (data['last'] ?? data['isLast'] ?? (rawList.length < size)) == true;
      totalElements = (data['totalElements'] as num?)?.toInt() ?? rawList.length;
      totalPages = (data['totalPages'] as num?)?.toInt() ?? 1;
    } else if (json['success'] != true) {
      throw apiException(json);
    }

    final items = rawList.map((item) => _mapTransaction(Map<String, dynamic>.from(item as Map))).toList();
    final finalItems = (data is List && items.length > size) ? items.take(size).toList() : items;
    return {
      'items': finalItems,
      'isLast': isLast,
      'page': page,
      'totalElements': totalElements,
      'totalPages': totalPages,
    };
  }

  /// MOB-015: truyền `walletId` để BE đối chiếu góc nhìn ví. Nếu không truyền,
  /// BE mặc định `sourceWalletId` khiến giao dịch nhận bị hiển thị như chuyển đi.
  Future<Map<String, dynamic>> getTransaction(String id, {String? walletId}) async {
    final hasWallet = walletId != null && walletId.isNotEmpty;
    final response = await _dio.get(
      ApiConstants.transactionDetail(id),
      queryParameters: hasWallet ? {'walletId': walletId} : null,
    );
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return _mapTransaction(Map<String, dynamic>.from(json['data'] as Map));
  }

  /// MOB-007: BE chưa có endpoint export (BE-REQ-06) => không gọi 404.
  Future<List<int>> exportTransactions({required String walletId, required String format}) async {
    if (!BackendCapabilities.receiptAndExport) {
      throw UnsupportedError(
        'Backend chưa cung cấp API xuất sao kê (BE-REQ-06).',
      );
    }
    final response = await _dio.get<List<int>>(
      ApiConstants.exportTransactions(format),
      queryParameters: {'walletId': walletId},
      options: Options(responseType: ResponseType.bytes),
    );
    if (response.data == null) throw Exception('Không nhận được file sao kê từ backend');
    return response.data!;
  }

  /// MOB-007: BE chưa có endpoint biên lai PDF (BE-REQ-06) => không gọi 404.
  Future<List<int>> getReceipt(String transactionId) async {
    if (!BackendCapabilities.receiptAndExport) {
      throw UnsupportedError(
        'Backend chưa cung cấp API biên lai điện tử (BE-REQ-06).',
      );
    }
    final response = await _dio.get<List<int>>(
      ApiConstants.receiptPdf(transactionId),
      options: Options(
        responseType: ResponseType.bytes,
        headers: {'Accept': 'application/pdf, application/octet-stream, */*'},
      ),
    );
    if (response.data == null) throw Exception('Không nhận được biên lai từ backend');
    return response.data!;
  }

  /// Khởi tạo phiếu tra soát giao dịch lên backend payment-service
  Future<Map<String, dynamic>> createDispute({
    required String transactionId,
    required String reason,
    String disputeType = 'GENERAL',
    int? requestedAmount,
  }) async {
    final response = await _dio.post(
      ApiConstants.disputes,
      data: {
        'transactionId': transactionId,
        'reason': reason,
        'disputeType': disputeType,
        if (requestedAmount != null) 'requestedAmount': requestedAmount,
      },
    );
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map);
  }

  /// Lấy danh sách các yêu cầu tra soát / khiếu nại giao dịch của người dùng
  Future<List<Map<String, dynamic>>> getDisputes({String? status, int page = 0, int size = 20}) async {
    final response = await _dio.get(
      ApiConstants.disputes,
      queryParameters: {
        if (status != null && status.isNotEmpty) 'status': status,
        'page': page,
        'size': size,
      },
    );
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] == null) throw apiException(json);
    final data = json['data'];
    if (data is Map && data['content'] is List) {
      return (data['content'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    if (data is List) {
      return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return [];
  }

  /// Lấy chi tiết yêu cầu tra soát và tiến độ xử lý của ngân hàng
  Future<Map<String, dynamic>> getDisputeDetail(String id) async {
    final response = await _dio.get(ApiConstants.disputeDetail(id));
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map);
  }

  String _resolveTransactionTitle(
    String type,
    dynamic counterparty,
    bool isIncoming,
    bool isRefundOrReversal,
  ) {
    if (isRefundOrReversal) return 'Hoàn tiền giao dịch';
    switch (type) {
      case 'DEPOSIT':
        return 'Nạp tiền vào ví';
      case 'CASH_DEPOSIT':
        return 'Nạp tiền tại quầy';
      case 'LOAN_DISBURSEMENT':
        return 'Giải ngân khoản vay';
      case 'TRANSFER_IN':
        return 'Nhận tiền từ ${counterparty ?? 'người gửi'}';
      case 'WITHDRAWAL':
        return 'Rút tiền về ngân hàng';
      case 'SWIFT_TRANSFER':
        return 'Chuyển tiền quốc tế (${counterparty ?? 'SWIFT'})';
      case 'VAS_FLIGHT':
        return 'Đặt vé máy bay';
      case 'VAS_INSURANCE':
        return 'Đóng BHXH / BHYT';
      case 'VAS_TELCO':
        return 'Nạp tiền / Data điện thoại';
      case 'VAS_TOPUP':
      case 'TOPUP':
        return 'Nạp tiền điện thoại';
      case 'VAS_DATA':
        return 'Nạp gói Data 4G/5G';
      case 'VAS_GAMECARD':
        return 'Mua thẻ Game';
      case 'SAVINGS_DEPOSIT':
        return 'Gửi tiết kiệm';
      case 'SAVINGS_SETTLE':
        return 'Tất toán tiết kiệm';
      case 'SAVINGS_PARTIAL_WITHDRAW':
        return 'Rút gốc tiết kiệm';
      case 'CARD_PAYMENT':
      case 'CARD_AUTHORIZED':
        return counterparty != null && counterparty.toString().isNotEmpty
            ? 'Thanh toán thẻ ($counterparty)'
            : 'Thanh toán thẻ';
      case 'LOAN_REPAYMENT':
      case 'LOAN_EARLY_SETTLEMENT':
        return 'Thanh toán khoản vay';
      case 'BILL_PAYMENT':
        return 'Thanh toán hóa đơn';
      default:
        return isIncoming
            ? 'Nhận tiền từ ${counterparty ?? 'người gửi'}'
            : 'Chuyển tiền tới ${counterparty ?? 'người nhận'}';
    }
  }

  Map<String, dynamic> _mapTransaction(Map<String, dynamic> item) {
    final type = (item['type'] as String? ?? 'TRANSFER_OUT').toUpperCase();
    final status = (item['status'] as String? ?? '').toUpperCase();
    final rawAmount = (item['amount'] as num?)?.toDouble() ?? 0;
    final isRefundOrReversal =
        NotificationParser.isReversalOrRefund(type, status: status);
    final isIncoming = type == 'TRANSFER_IN' ||
        type == 'DEPOSIT' ||
        type == 'CASH_DEPOSIT' ||
        type == 'LOAN_DISBURSEMENT' ||
        type == 'SAVINGS_SETTLE' ||
        type == 'SAVINGS_PARTIAL_WITHDRAW' ||
        isRefundOrReversal;
    final counterparty =
        item['counterpartyName'] ?? item['recipientName'] ?? item['senderName'];
    final title = _resolveTransactionTitle(
        type, counterparty, isIncoming, isRefundOrReversal);
    final note = (item['note'] ?? item['content'] ?? item['desc'] ?? item['description'] ?? '').toString();
    final displayDesc = note.isNotEmpty
        ? note
        : (counterparty != null && counterparty.toString().isNotEmpty
            ? (isIncoming ? 'Từ: $counterparty' : 'Tới: $counterparty')
            : (type == 'DEPOSIT' ? 'Nạp tiền vào ví thành công' : 'Giao dịch thành công'));
    final rawBalance = item['runningBalance'] ?? item['balance'] ?? item['balanceAfter'];
    final balance = rawBalance is num
        ? rawBalance.toDouble()
        : double.tryParse(rawBalance?.toString() ?? '');

    return {
      'id': (item['transactionId'] ?? item['id'] ?? '').toString(),
      'requestId': item['requestId']?.toString() ?? '',
      'targetWalletId': item['targetWalletId']?.toString() ?? '',
      'title': title,
      'desc': displayDesc,
      'note': note,
      'amount': isIncoming ? rawAmount.abs() : -rawAmount.abs(),
      'rawAmount': rawAmount,
      'currency': item['currency']?.toString() ?? 'VND',
      'date': item['timestamp'] ?? item['createdAt'] ?? '',
      'type': type.toLowerCase(),
      'status': item['status'] ?? 'SUCCESS',
      'runningBalance': balance,
      'senderName': item['senderName']?.toString() ?? '',
      'recipientName': item['recipientName']?.toString() ?? '',
      'recipientAccount': item['recipientAccount']?.toString() ?? '',
      'counterpartyName': counterparty ?? '',
      'counterpartyAccount': (item['counterpartyAccount'] ?? item['recipientAccount'] ?? item['senderAccount'] ?? '').toString(),
      'bankCode': (item['counterpartyBankName'] ?? item['bankCode'] ?? 'SENHONG').toString(),
      'counterpartyBankName': (item['counterpartyBankName'] ?? item['bankCode'] ?? 'SenHong').toString(),
      'isInternal': item['isInternal'] ?? true,
      'raw': item,
    };
  }
}