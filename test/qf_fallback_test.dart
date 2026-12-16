import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/content/models.dart';
import 'package:waraq/content/qf_client.dart';

void main() {
  test('falls back to workers.dev when the primary host is unreachable', () async {
    final hosts = <String>[];
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          hosts.add(options.uri.host);
          if (options.uri.host == 'primary.test') {
            handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.connectionError,
              ),
            );
            return;
          }
          handler.resolve(
            Response<Object?>(
              requestOptions: options,
              data: const {'resource_group': 'translations', 'records': []},
            ),
          );
        },
      ),
    );
    final client = QfClient(
      baseUrl: 'https://primary.test',
      fallbackBaseUrl: 'https://fallback.test',
      dio: dio,
    );
    final result = await client.snapshot('translations', 20);
    expect(result['resource_group'], 'translations');
    expect(hosts, ['primary.test', 'fallback.test']);
  });

  test('does not fall back on an upstream 422 with JSON error', () async {
    final hosts = <String>[];
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          hosts.add(options.uri.host);
          handler.reject(
            DioException(
              requestOptions: options,
              type: DioExceptionType.badResponse,
              response: Response<Object?>(
                requestOptions: options,
                statusCode: 422,
                data: const {
                  'type': 'unprocessable_entity',
                  'message': 'Duplicate resource group: tafsirs',
                },
              ),
            ),
          );
        },
      ),
    );
    final client = QfClient(
      baseUrl: kWaraqApiBase,
      fallbackBaseUrl: 'https://fallback.test',
      dio: dio,
    );
    await expectLater(
      client.snapshot('tafsirs', 91),
      throwsA(isA<ContentUnavailable>()),
    );
    expect(hosts, hasLength(1));
  });
}
