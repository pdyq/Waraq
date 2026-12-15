import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/content/qf_client.dart';

void main() {
  test('chapter audio requests and parses verse timings', () async {
    RequestOptions? requested;
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requested = options;
          handler.resolve(
            Response<Object?>(
              requestOptions: options,
              data: {
                'audio_file': {
                  'audio_url': 'https://example.test/112.mp3',
                  'duration': 11000,
                  'timestamps': [
                    {
                      'verse_key': '112:1',
                      'timestamp_from': 0,
                      'timestamp_to': 2980,
                      'duration': 2980,
                      'segments': [
                        [1, 0, 430],
                        [2, 430, 700],
                      ],
                    },
                    {
                      'verse_key': '112:2',
                      'timestamp_from': 2980,
                      'timestamp_to': 5510,
                      'duration': 2530,
                      'segments': [
                        [1, 2915, 3965],
                      ],
                    },
                  ],
                },
              },
            ),
          );
        },
      ),
    );

    final client = QfClient(baseUrl: 'https://example.test', dio: dio);
    final audio = await client.chapterAudio(174, 112);

    expect(requested?.uri.path, '/qf/chapter_recitations/174/112');
    expect(requested?.queryParameters['segments'], 'true');
    expect(audio.duration, const Duration(milliseconds: 11000));
    expect(audio.url, 'https://example.test/112.mp3');
    expect(audio.segments, hasLength(2));
    expect(audio.segments.first.ayah, 1);
    expect(audio.segments.first.startMs, 0);
    expect(audio.segments.first.endMs, 2980);
    expect(audio.segments.first.words, hasLength(2));
    expect(audio.segments.first.words.last.position, 2);
    expect(audio.segments.first.words.last.startMs, 430);
    expect(audio.segments.last.ayah, 2);
    expect(audio.segments.last.endMs, 5510);
  });
}
