import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

class IdempotencyInterceptor extends Interceptor {
  final Uuid _uuid = const Uuid();

  static const List<String> _idempotentPaths = [
    '/wallets/deposit',
    '/wallets/transfer/init',
    '/wallets/transfer/',
    '/wallets/withdraw',
    '/bills/pay',
    '/bills/topup',
    '/fx/quotes',
    '/remittance/swift',
    '/lifestyle/flights/book',
    '/lifestyle/insurance/pay',
    '/lifestyle/telco/orders',
    '/lifestyle/gamecards/orders',
    '/vas/flights/book',
    '/vas/insurance/pay',
    '/vas/telco/orders',
  ];

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (options.method.toUpperCase() == 'POST') {
      final isIdempotentEndpoint = _idempotentPaths.any((path) => options.path.contains(path));
      if (isIdempotentEndpoint) {
        final key = (options.headers['X-Idempotency-Key'] ??
                options.headers['Idempotency-Key'] ??
                _uuid.v4())
            .toString();
        options.headers['Idempotency-Key'] ??= key;
        options.headers['X-Idempotency-Key'] ??= key;
      }
    }
    handler.next(options);
  }
}
