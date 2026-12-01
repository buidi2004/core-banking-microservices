import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sen_hong_bank/core/constants/api_constants.dart';
import 'package:sen_hong_bank/data/datasources/remote/card_remote_datasource.dart';

class _StubAdapter implements HttpClientAdapter {
  RequestOptions? lastRequest;
  late Map<String, dynamic> Function(RequestOptions options) responder;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastRequest = options;
    final payload = jsonEncode(responder(options));
    return ResponseBody.fromString(
      payload,
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('CardRemoteDataSource aligns with card-service & card-auth-switch contracts', () async {
    final adapter = _StubAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'))
      ..httpClientAdapter = adapter;
    final ds = CardRemoteDataSource(dio: dio);

    // 1. GET /cards
    adapter.responder = (req) {
      expect(req.method, 'GET');
      expect(req.path, ApiConstants.cards);
      return {
        'success': true,
        'message': 'Danh sách thẻ thanh toán',
        'data': [
          {
            'id': 'card-1',
            'type': 'credit',
            'maskedNumber': '•••• •••• •••• 5671',
            'status': 'ACTIVE',
            'onlinePayment': true,
            'intlPayment': true,
            'atmWithdraw': true,
            'limit': 100000000,
            'available': 100000000,
          }
        ],
      };
    };
    final cards = await ds.getCards();
    expect(cards, hasLength(1));
    expect(cards.first['id'], 'card-1');

    // 2. PUT /cards/{id}/settings
    adapter.responder = (req) {
      expect(req.method, 'PUT');
      expect(req.path, ApiConstants.cardSettings('card-1'));
      expect(req.data, {'onlinePayment': false});
      return {
        'success': true,
        'message': 'Cập nhật tính năng thẻ thành công',
        'data': {'id': 'card-1', 'onlinePayment': false},
      };
    };
    final updatedSettings = await ds.updateSettings('card-1', onlinePayment: false);
    expect(updatedSettings['onlinePayment'], isFalse);

    // 3. PATCH /cards/{id}/status
    adapter.responder = (req) {
      expect(req.method, 'PATCH');
      expect(req.path, ApiConstants.cardStatus('card-1'));
      expect(req.data, {'status': 'FROZEN'});
      return {
        'success': true,
        'message': 'Cập nhật trạng thái thẻ thành công',
        'data': {'id': 'card-1', 'status': 'LOCKED'},
      };
    };
    final updatedStatus = await ds.updateStatus('card-1', 'FROZEN');
    expect(updatedStatus['status'], 'LOCKED');

    // 4. POST /cards/{id}/authorize
    adapter.responder = (req) {
      expect(req.method, 'POST');
      expect(req.path, ApiConstants.cardAuthorize('card-1'));
      expect(req.headers['X-Idempotency-Key'], 'idem-mob-1');
      expect(req.data['channel'], 'ECOM');
      expect(req.data['amountVnd'], 250000);
      return {
        'success': true,
        'message': 'Authorization processed',
        'data': {
          'approved': true,
          'isoResponseCode': '00',
          'authCode': 'A1B2C3',
          'availableLimitAfterVnd': 99750000,
        },
      };
    };
    final authRes = await ds.authorizeCard(
      'card-1',
      amountVnd: 250000,
      channel: 'ECOM',
      idempotencyKey: 'idem-mob-1',
    );
    expect(authRes['approved'], isTrue);
    expect(authRes['isoResponseCode'], '00');
  });
}
