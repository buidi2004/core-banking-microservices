import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sen_hong_bank/core/constants/api_constants.dart';
import 'package:sen_hong_bank/core/constants/backend_capabilities.dart';
import 'package:sen_hong_bank/data/datasources/remote/crypto_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/savings_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/support_remote_datasource.dart';

class _CapturedRequest {
  final String method;
  final String path;
  final Map<String, dynamic>? body;

  _CapturedRequest(this.method, this.path, this.body);
}

class _StubAdapter implements HttpClientAdapter {
  final List<_CapturedRequest> requests = [];
  final Map<String, dynamic> Function(RequestOptions options) responder;

  _StubAdapter(this.responder);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    Map<String, dynamic>? bodyMap;
    if (options.data is Map) {
      bodyMap = Map<String, dynamic>.from(options.data as Map);
    }
    requests.add(_CapturedRequest(options.method, options.path, bodyMap));
    final payload = responder(options);
    return ResponseBody.fromString(
      jsonEncode(payload),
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
  test('BackendCapabilities giữ receiptAndExport=false và bật cryptoSigning + liveChatRealtime', () {
    expect(BackendCapabilities.receiptAndExport, isFalse);
    expect(BackendCapabilities.cryptoSigning, isTrue);
    expect(BackendCapabilities.liveChatRealtime, isTrue);
    expect(BackendCapabilities.savings, isTrue);
  });

  test('CryptoRemoteDataSource khớp contract Rust :8098 endpoints', () async {
    final adapter = _StubAdapter((opt) {
      if (opt.path == ApiConstants.cryptoPkiVerify) {
        return {
          'success': true,
          'data': {'valid': true, 'algorithm': 'Ed25519-SHA256'},
        };
      }
      if (opt.path.endsWith('/sign')) {
        return {
          'success': true,
          'data': {
            'pdfSizeBytes': 1234,
            'log': {
              'certificateSerial': 'SHB-PKI-2026-001',
              'payloadSha256': 'abcd1234',
            },
          },
        };
      }
      return {
        'success': true,
        'data': {'otpCode': '123456', 'remainingSeconds': 28},
      };
    });
    final dio = Dio()..httpClientAdapter = adapter;
    final repo = CryptoRemoteDataSource(dio: dio);

    final otp = await repo.generateOtp(smartOtpPin: '135790');
    expect(otp['otpCode'], '123456');

    final verify = await repo.verifySignature(
      payloadText: 'SHB|1',
      signatureBase64: 'sig',
      publicKeyBase64: 'pk',
    );
    expect(verify['valid'], isTrue);

    final signed = await repo.signReceipt(transactionId: 'tx-99', amountVnd: 250000);
    expect(signed['pdfSizeBytes'], 1234);

    expect(adapter.requests.map((r) => r.path), [
      ApiConstants.cryptoSmartOtpGenerate,
      ApiConstants.cryptoPkiVerify,
      ApiConstants.cryptoSignReceipt('tx-99'),
    ]);
  });

  test('SupportRemoteDataSource & SavingsRemoteDataSource khớp contract Elixir :8097 & Kotlin :8099', () async {
    final adapter = _StubAdapter((opt) {
      if (opt.path == ApiConstants.liveChatPresence) {
        return {
          'success': true,
          'data': [
            {'transport': 'STOMP', 'userId': 'staff-1'},
          ],
        };
      }
      if (opt.path == ApiConstants.liveChatHandover) {
        return {
          'success': true,
          'data': {
            'ticket': {'id': 'tkt-1', 'category': 'LIVE_CHAT'},
            'messages': [],
          },
        };
      }
      return {
        'success': true,
        'data': {'accountNumber': 'TKPL-1', 'totalPayout': 3000000},
      };
    });
    final dio = Dio()..httpClientAdapter = adapter;
    final support = SupportRemoteDataSource(dio: dio);
    final savings = SavingsRemoteDataSource(dio: dio);

    final handover = await support.handoverToLiveAgent(
      history: [
        {'role': 'user', 'content': 'Hi'}
      ],
    );
    expect((handover['ticket'] as Map)['id'], 'tkt-1');

    final presence = await support.getPresence();
    expect(presence.length, 1);

    final wdp = await savings.withdrawPartial(id: 'sav-1', amount: 3000000);
    expect(wdp['totalPayout'], 3000000);
    expect(adapter.requests.last.path, ApiConstants.savingsWithdrawPartial('sav-1'));
    expect(adapter.requests.last.body?['amount'], 3000000.0);
  });
}
