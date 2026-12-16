import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/content/qf_client.dart';

void main() {
  test('parses chapter translations', () async {
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          handler.resolve(
            Response<Object?>(
              requestOptions: options,
              data: {
                'verses': [
                  {
                    'verse_key': '1:1',
                    'translations': [
                      {'resource_id': 20, 'text': 'In the name of Allah'},
                    ],
                  },
                  {
                    'verse_key': '1:2',
                    'translations': [
                      {'resource_id': 20, 'text': 'All praise is for Allah'},
                    ],
                  },
                ],
                'pagination': {'next_page': null},
              },
            ),
          );
        },
      ),
    );
    final client = QfClient(baseUrl: 'https://example.test', dio: dio);
    final verses = await client.chapterTranslations(1, edition: 20);
    expect(verses['1:1']!.single.text, 'In the name of Allah');
    expect(verses['1:2']!.single.edition, 20);
  });

  test('attaches empty grouped tafsir rows to the open passage', () async {
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          handler.resolve(
            Response<Object?>(
              requestOptions: options,
              data: {
                'tafsirs': [
                  {'verse_key': '2:284', 'resource_id': 169, 'text': 'T284'},
                  {'verse_key': '2:285', 'resource_id': 169, 'text': 'T285'},
                  {'verse_key': '2:286', 'resource_id': 169, 'text': ''},
                ],
                'pagination': {'next_page': null},
              },
            ),
          );
        },
      ),
    );
    final client = QfClient(baseUrl: 'https://example.test', dio: dio);
    final groups = await client.chapterTafsirs(2, edition: 169);
    expect(groups, hasLength(2));
    expect(groups.first.groupFrom, '2:284');
    expect(groups.first.groupTo, '2:284');
    expect(groups.last.text, 'T285');
    expect(groups.last.groupFrom, '2:285');
    expect(groups.last.groupTo, '2:286');
  });
}
