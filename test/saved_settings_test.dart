import 'dart:convert';

import 'package:langstudytool/common/saved_settings.dart';
import 'package:langstudytool/features/player/subtitles/subtitle_decoder.dart';
import 'package:langstudytool/features/player/subtitles/subtitle_settings.dart';
import 'package:test/test.dart';

/// 저장 형식(JSON)을 썼다가 다시 읽어도 값이 그대로인지, 망가진 값은 처음값이 되는지 (F9, D-019).
void main() {
  Object? roundTrip(Map<String, Object?> json) => jsonDecode(jsonEncode(json));

  group('AppPrefs', () {
    test('처음값: 간격 1초, 글자 보통', () {
      expect(AppPrefs.fromJson(null), const AppPrefs());
      expect(const AppPrefs().stepSeconds, 1);
      expect(const AppPrefs().subtitleSize, SubtitleSize.normal);
    });

    test('썼다 읽으면 그대로', () {
      const AppPrefs p = AppPrefs(
        stepSeconds: 5,
        subtitleSize: SubtitleSize.extraLarge,
      );
      expect(AppPrefs.fromJson(roundTrip(p.toJson())), p);
    });

    test('진동·자막 인코딩 (설정 화면): 처음값 켜짐·자동, 썼다 읽으면 그대로', () {
      expect(const AppPrefs().haptics, isTrue);
      expect(const AppPrefs().subtitleEncoding, SubtitleEncoding.auto);
      const AppPrefs p = AppPrefs(
        haptics: false,
        subtitleEncoding: SubtitleEncoding.cp949,
      );
      expect(AppPrefs.fromJson(roundTrip(p.toJson())), p);
      // 예전 버전이 저장한 값(두 칸이 없음)도 읽힌다
      expect(
        AppPrefs.fromJson({'stepSeconds': 3}),
        const AppPrefs(stepSeconds: 3),
      );
      expect(
        AppPrefs.fromJson({'haptics': 'x', 'subtitleEncoding': '없음'}),
        const AppPrefs(),
      );
    });

    test('망가진 값은 그 칸만 처음값', () {
      expect(
        AppPrefs.fromJson({'stepSeconds': 99, 'subtitleSize': '없는크기'}),
        const AppPrefs(stepSeconds: 10),
      );
      expect(AppPrefs.fromJson({'stepSeconds': 'x'}), const AppPrefs());
      expect(AppPrefs.fromJson('문자열'), const AppPrefs());
    });
  });

  group('VideoPrefs', () {
    test('처음 여는 영상은 처음값: 자막 켜짐, 첫 언어, 싱크 0, 자막 파일 없음', () {
      final VideoPrefs p = VideoPrefs.fromJson(null);
      expect(p, const VideoPrefs());
      expect(p.subtitlesEnabled, isTrue);
      expect(p.trackIndex, 0);
      expect(p.offset, Duration.zero);
      expect(p.subtitleUri, isNull);
    });

    test('썼다 읽으면 그대로 (싱크 −2.3초, 영어, 꺼짐, 자막 파일)', () {
      const VideoPrefs p = VideoPrefs(
        subtitlesEnabled: false,
        trackIndex: 1,
        offset: Duration(milliseconds: -2300),
        subtitleUri: 'content://com.android.providers/document/123',
        subtitleName: '영화.smi',
      );
      expect(VideoPrefs.fromJson(roundTrip(p.toJson())), p);
    });

    test('영상 안 자막(MKV) 트랙 번호도 저장된다', () {
      const VideoPrefs p = VideoPrefs(embeddedTrackId: '2', trackIndex: 1);
      expect(VideoPrefs.fromJson(roundTrip(p.toJson())), p);
      expect(
        VideoPrefs.fromJson({'embeddedTrackId': 5}).embeddedTrackId,
        isNull,
      );
    });

    test('싱크는 0.1초 단위·±10분으로 다시 맞춘다', () {
      expect(
        VideoPrefs.fromJson({'offsetMs': 1234}).offset,
        const Duration(milliseconds: 1200),
      );
      expect(
        VideoPrefs.fromJson({'offsetMs': 99999999}).offset,
        const Duration(minutes: 10),
      );
    });

    test('망가진 값은 그 칸만 처음값', () {
      final VideoPrefs p = VideoPrefs.fromJson({
        'subtitlesEnabled': 'yes',
        'trackIndex': -3,
        'offsetMs': 500,
        'subtitleUri': 7,
      });
      expect(p.subtitlesEnabled, isTrue);
      expect(p.trackIndex, 0);
      expect(p.offset, const Duration(milliseconds: 500));
      expect(p.subtitleUri, isNull);
    });
  });
}
