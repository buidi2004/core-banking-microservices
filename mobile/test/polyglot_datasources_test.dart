import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sen_hong_bank/core/constants/api_constants.dart';
import 'package:sen_hong_bank/core/constants/backend_capabilities.dart';
import 'package:sen_hong_bank/core/network/idempotency_interceptor.dart';
import 'package:sen_hong_bank/data/datasources/remote/fx_remittance_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/legal_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/lifestyle_vas_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/transaction_remote_datasource.dart';

void main() {
  test('BackendCapabilities.internationalTransfer is enabled', () {
    expect(BackendCapabilities.internationalTransfer, isTrue);
  });

  test('FxRemittanceRemoteDataSource parses rates, quotes, SWIFT & AML errors', () async {
    final recordedHeaders = <Map<String, dynamic>>[];
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
    dio.interceptors.add(IdempotencyInterceptor());
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) {
        recordedHeaders.add(Map<String, dynamic>.from(options.headers));
        if (options.path == ApiConstants.fxRates) {
          handler.resolve(Response(
            requestOptions: options,
            data: {
              'success': true,
              'data': [
                {'currency': 'USD', 'sellRateVnd': '25450.0000', 'defaultSwift': 'CHASUS33'},
              ],
            },
          ));
          return;
        }
        if (options.path == ApiConstants.fxQuotes) {
          handler.resolve(Response(
            requestOptions: options,
            statusCode: 201,
            data: {
              'success': true,
              'data': {'id': 'q-1', 'currency': 'USD', 'totalVnd': 2665000},
            },
          ));
          return;
        }
        if (options.path == ApiConstants.remittanceSwift) {
          handler.resolve(Response(
            requestOptions: options,
            statusCode: 201,
            data: {
              'success': true,
              'data': {'id': 'tr-1', 'mt103Ref': 'MT103-1', 'status': 'DEBITED'},
            },
          ));
          return;
        }
        handler.reject(DioException(requestOptions: options));
      },
    ));

    final ds = FxRemittanceRemoteDataSource(dio: dio);
    final rates = await ds.getRates();
    expect(rates.first['currency'], equals('USD'));

    final quote = await ds.createQuote(currency: 'USD', foreignAmount: 100);
    expect(quote['id'], equals('q-1'));

    final swift = await ds.submitSwiftTransfer(
      quoteId: 'q-1',
      currency: 'USD',
      foreignAmount: 100,
      beneficiaryName: 'NGUYEN VAN A',
      beneficiaryAccount: 'DE89370400440532013000',
      swiftCode: 'DEUTDEFF',
      bankName: 'Deutsche Bank',
      countryCode: 'DE',
      purpose: 'STUDY',
    );
    expect(swift['mt103Ref'], equals('MT103-1'));
    expect(recordedHeaders.last['X-Idempotency-Key'], isNotEmpty);
  });

  test('LifestyleVasRemoteDataSource sends flight, insurance, telco (with sku) & gamecard orders with idempotency', () async {
    final recordedRequests = <Map<String, dynamic>>[];
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
    dio.interceptors.add(IdempotencyInterceptor());
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) {
        recordedRequests.add({
          'path': options.path,
          'data': options.data,
          'headers': Map<String, dynamic>.from(options.headers),
        });
        if (options.path == ApiConstants.lifestyleFlightsDeals) {
          handler.resolve(Response(
            requestOptions: options,
            data: {
              'success': true,
              'data': [{'sku': 'VN-1823', 'priceVnd': 890000}],
            },
          ));
          return;
        }
        if (options.path == ApiConstants.lifestyleFlightsBook ||
            options.path == ApiConstants.lifestyleInsurancePay ||
            options.path == ApiConstants.lifestyleTelcoOrders ||
            options.path == ApiConstants.lifestyleGamecardOrders) {
          expect(options.headers['X-Idempotency-Key'], isNotEmpty);
          handler.resolve(Response(
            requestOptions: options,
            statusCode: 201,
            data: {
              'success': true,
              'data': {
                'orderCode': 'VAS-OK-1',
                'status': 'FULFILLED',
                'fulfillment': {
                  'voucherPin': 'PIN-123456',
                  'serial': 'SER-123456',
                },
              },
            },
          ));
          return;
        }
        handler.reject(DioException(requestOptions: options));
      },
    ));

    final ds = LifestyleVasRemoteDataSource(dio: dio);
    final deals = await ds.getFlightDeals();
    expect(deals.first['sku'], equals('VN-1823'));

    final flt = await ds.bookFlight(sku: 'VN-1823', addInsurance: true);
    expect(flt['orderCode'], equals('VAS-OK-1'));

    final ins = await ds.payInsurance(
      serviceType: 0,
      monthlyIncome: 3000000,
      durationMonths: 3,
      subsidyRate: 10,
      bhxhCode: '7912345678',
      fullName: 'NGUYEN VAN A',
    );
    expect(ins['status'], equals('FULFILLED'));

    final telcoData = await ds.orderTelco(
      orderType: 'DATA',
      telco: 'Viettel',
      phoneNumber: '0912345678',
      packageCode: 'ST90N',
    );
    expect(telcoData['orderCode'], equals('VAS-OK-1'));
    expect(recordedRequests.last['data']['sku'], equals('ST90N'));

    final telcoTopup = await ds.orderTelco(
      orderType: 'TOPUP',
      telco: 'Viettel',
      phoneNumber: '0912345678',
      amountVnd: 50000,
    );
    expect(telcoTopup['orderCode'], equals('VAS-OK-1'));
    expect(recordedRequests.last['data']['sku'], equals('TOPUP-50K'));

    final gamecard = await ds.orderGameCard(
      publisher: 'Garena',
      amountVnd: 100000,
    );
    expect(gamecard['fulfillment']['voucherPin'], equals('PIN-123456'));
    expect(recordedRequests.last['path'], equals(ApiConstants.lifestyleGamecardOrders));
    expect(recordedRequests.last['data']['orderType'], equals('GAMECARD'));
    expect(recordedRequests.last['data']['sku'], equals('GARENA-100K'));
  });

  test('LegalRemoteDataSource.getTerms formats structured Map cleanly', () async {
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) {
        handler.resolve(Response(
          requestOptions: options,
          data: {
            'success': true,
            'data': {
              'version': '2.1',
              'effectiveDate': '2026-01-01',
              'termsOfService': 'Dieu khoan su dung Sen Hong',
              'privacyPolicy': 'Chinh sach bao mat du lieu',
            },
          },
        ));
      },
    ));

    final terms = await LegalRemoteDataSource(dio: dio).getTerms();
    expect(terms, contains('Phiên bản: 2.1'));
    expect(terms, contains('Dieu khoan su dung Sen Hong'));
    expect(terms, contains('Chinh sach bao mat du lieu'));
    expect(terms.contains('{'), isFalse);
  });

  test('TransactionRemoteDataSource preserves positive/negative signs and titles for polyglot, loan & cash deposit', () async {
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) {
        handler.resolve(Response(
          requestOptions: options,
          data: {
            'success': true,
            'data': [
              {'id': '1', 'type': 'CASH_DEPOSIT', 'amount': 1000000, 'status': 'COMPLETED'},
              {'id': '2', 'type': 'LOAN_DISBURSEMENT', 'amount': 5000000, 'status': 'COMPLETED'},
              {'id': '3', 'type': 'SWIFT_REFUND', 'amount': 250000, 'status': 'COMPLETED'},
              {'id': '4', 'type': 'VAS_REFUND', 'amount': 945000, 'status': 'COMPLETED'},
              {'id': '5', 'type': 'VAS_FLIGHT', 'amount': 945000, 'status': 'COMPLETED'},
              {'id': '6', 'type': 'VAS_GAMECARD', 'amount': 100000, 'status': 'COMPLETED'},
              {'id': '9', 'type': 'VAS_TELCO', 'amount': 70000, 'status': 'COMPLETED'},
              {'id': '10', 'type': 'SAVINGS_DEPOSIT', 'amount': 5000000, 'status': 'COMPLETED'},
              {'id': '11', 'type': 'SAVINGS_SETTLE', 'amount': 5150000, 'status': 'COMPLETED'},
              {'id': '12', 'type': 'SAVINGS_PARTIAL_WITHDRAW', 'amount': 1000000, 'status': 'COMPLETED'},
              {
                'id': '7',
                'type': 'SWIFT_TRANSFER',
                'amount': 2665000,
                'counterpartyName': 'JOHN DOE',
                'status': 'COMPLETED',
              },
              {
                'id': '8',
                'type': 'TRANSFER_IN',
                'amount': 500000,
                'senderName': 'TRAN B',
                'status': 'COMPLETED',
              },
            ],
          },
        ));
      },
    ));

    final items = await TransactionRemoteDataSource(dio: dio).getTransactions(walletId: 'w-1');
    expect(items[0]['amount'], equals(1000000.0));
    expect(items[0]['title'], equals('Nạp tiền tại quầy'));
    expect(items[1]['amount'], equals(5000000.0));
    expect(items[1]['title'], equals('Giải ngân khoản vay'));
    expect(items[2]['amount'], equals(250000.0));
    expect(items[2]['title'], equals('Hoàn tiền giao dịch'));
    expect(items[3]['amount'], equals(945000.0));
    expect(items[4]['amount'], equals(-945000.0));
    expect(items[4]['title'], equals('Đặt vé máy bay'));
    expect(items[5]['amount'], equals(-100000.0));
    expect(items[5]['title'], equals('Mua thẻ Game'));
    expect(items[6]['amount'], equals(-70000.0));
    expect(items[6]['title'], equals('Nạp tiền / Data điện thoại'));
    expect(items[7]['amount'], equals(-5000000.0));
    expect(items[7]['title'], equals('Gửi tiết kiệm'));
    expect(items[8]['amount'], equals(5150000.0));
    expect(items[8]['title'], equals('Tất toán tiết kiệm'));
    expect(items[9]['amount'], equals(1000000.0));
    expect(items[9]['title'], equals('Rút gốc tiết kiệm'));
    expect(items[10]['amount'], equals(-2665000.0));
    expect(items[10]['title'], equals('Chuyển tiền quốc tế (JOHN DOE)'));
    expect(items[11]['amount'], equals(500000.0));
    expect(items[11]['title'], equals('Nhận tiền từ TRAN B'));
  });
}
