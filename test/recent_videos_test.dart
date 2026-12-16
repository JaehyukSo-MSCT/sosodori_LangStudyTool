import 'dart:convert';

import 'package:langstudytool/common/recent_videos.dart';
import 'package:test/test.dart';

/// 최근 본 영상 목록과 이어 보기 위치 규칙 (F2-3·F2-4·F9-1).
void main() {
  final DateTime day1 = DateTime(2026, 12, 8, 21);
  final DateTime day2 = DateTime(2026, 12, 9, 21);

  RecentVideo video(
    String uri, {
    Duration position = Duration.zero,
    Duration duration = Duration.zero,
  }) => RecentVideo(
    uri: uri,
    name: '$uri.mp4',
    openedAt: day1,
    position: position,
    duration: duration,
  );

  group('열기', () {
    test('새 영상은 맨 앞, 위치 0', () {
      final List<RecentVideo> list = RecentVideos.opened(
        [video('a')],
        uri: 'b',
        name: 'b.mkv',
        now: day2,
      );
      expect(list.map((v) => v.uri), ['b', 'a']);
      expect(list.first.position, Duration.zero);
      expect(list.first.openedAt, day2);
    });

    test('전에 본 영상은 맨 앞으로 올리고 마지막 위치는 그대로', () {
      final List<RecentVideo> list = RecentVideos.opened(
        [
          video('a'),
          video(
            'b',
            position: const Duration(minutes: 12),
            duration: const Duration(minutes: 22),
          ),
        ],
        uri: 'b',
        name: 'b.mp4',
        now: day2,
      );
      expect(list.map((v) => v.uri), ['b', 'a']);
      expect(list.first.position, const Duration(minutes: 12));
      expect(list.first.duration, const Duration(minutes: 22));
      expect(list.first.openedAt, day2);
    });

    test('최대 50개, 넘치면 가장 오래된 것이 빠짐', () {
      List<RecentVideo> list = const [];
      for (int i = 0; i < 55; i++) {
        list = RecentVideos.opened(list, uri: 'v$i', name: 'v$i', now: day1);
      }
      expect(list.length, RecentVideos.maxCount);
      expect(list.first.uri, 'v54');
      expect(list.last.uri, 'v5');
    });
  });

  group('위치 저장', () {
    test('해당 영상만 바뀜', () {
      final List<RecentVideo> list = RecentVideos.withPosition(
        [video('a'), video('b')],
        uri: 'b',
        position: const Duration(seconds: 75, milliseconds: 300),
        duration: const Duration(minutes: 10),
      );
      expect(list[0], video('a'));
      expect(list[1].position, const Duration(seconds: 75, milliseconds: 300));
      expect(list[1].duration, const Duration(minutes: 10));
    });

    test('길이를 아직 모르면(0) 전에 알던 길이를 지우지 않음', () {
      final List<RecentVideo> list = RecentVideos.withPosition(
        [video('a', duration: const Duration(minutes: 10))],
        uri: 'a',
        position: const Duration(seconds: 5),
        duration: Duration.zero,
      );
      expect(list.single.duration, const Duration(minutes: 10));
    });
  });

  group('이어 볼 위치', () {
    test('보던 자리부터', () {
      expect(
        video(
          'a',
          position: const Duration(minutes: 72, milliseconds: 500),
          duration: const Duration(hours: 2),
        ).resumePosition,
        const Duration(minutes: 72, milliseconds: 500),
      );
    });

    test('끝 5초 안까지 봤으면 처음부터', () {
      expect(
        video(
          'a',
          position: const Duration(minutes: 9, seconds: 56),
          duration: const Duration(minutes: 10),
        ).resumePosition,
        Duration.zero,
      );
      expect(
        video(
          'a',
          position: const Duration(minutes: 9, seconds: 54),
          duration: const Duration(minutes: 10),
        ).resumePosition,
        const Duration(minutes: 9, seconds: 54),
      );
    });

    test('본 비율', () {
      expect(
        video(
          'a',
          position: const Duration(minutes: 5),
          duration: const Duration(minutes: 10),
        ).progress,
        0.5,
      );
      expect(video('a', position: const Duration(minutes: 5)).progress, 0);
    });
  });

  test('목록에서 지우기', () {
    expect(
      RecentVideos.removed([video('a'), video('b')], 'a').map((v) => v.uri),
      ['b'],
    );
  });

  group('저장 형식', () {
    test('썼다 읽으면 그대로', () {
      final List<RecentVideo> list = [
        video(
          'content://x/1',
          position: const Duration(seconds: 3, milliseconds: 400),
          duration: const Duration(minutes: 1),
        ),
        video('content://x/2'),
      ];
      final Object? json = jsonDecode(jsonEncode(RecentVideos.toJson(list)));
      expect(RecentVideos.fromJson(json), list);
    });

    test('망가진 줄은 빼고, 같은 영상 두 번이면 앞의 것만', () {
      final List<RecentVideo> list = RecentVideos.fromJson([
        {'uri': 'a', 'name': 'a.mp4', 'openedAt': 1, 'positionMs': 1000},
        'garbage',
        {'name': '주소 없음'},
        {'uri': 'a', 'name': '다시 a', 'openedAt': 2},
        {'uri': 'b', 'positionMs': -5, 'durationMs': '모름'},
      ]);
      expect(list.map((v) => v.uri), ['a', 'b']);
      expect(list[0].position, const Duration(seconds: 1));
      expect(list[1].name, 'b');
      expect(list[1].position, Duration.zero);
      expect(list[1].duration, Duration.zero);
    });

    test('목록이 아니면 빈 목록', () {
      expect(RecentVideos.fromJson(null), isEmpty);
      expect(RecentVideos.fromJson({'uri': 'a'}), isEmpty);
    });
  });

  group('같은 파일을 다른 주소로 다시 고름 (picked)', () {
    final DateTime t0 = DateTime(2026, 12, 16, 15);
    final DateTime t1 = DateTime(2026, 12, 16, 16);
    const String mediaUri = 'content://media.documents/document/video%3A126';
    const String fileUri =
        'content://externalstorage/document/Movies%2FIntern.mkv';
    final List<RecentVideo> before = [
      RecentVideo(
        uri: 'content://x/other.mkv',
        name: 'Other.mkv',
        openedAt: t0,
      ),
      RecentVideo(
        uri: mediaUri,
        name: 'Intern.mkv',
        openedAt: t0,
        position: const Duration(minutes: 1, milliseconds: 29500),
        duration: const Duration(hours: 2),
        size: 3588674588,
      ),
    ];

    test('이름·크기가 같으면 예전 줄을 새 주소로 옮기고 위치는 그대로', () {
      final PickedResult r = RecentVideos.picked(
        before,
        uri: fileUri,
        name: 'Intern.mkv',
        size: 3588674588,
        now: t1,
      );
      expect(r.movedFrom, [mediaUri]);
      expect(r.list.length, 2);
      expect(r.list.first.uri, fileUri);
      expect(r.list.first.openedAt, t1);
      expect(
        r.list.first.resumePosition,
        const Duration(minutes: 1, milliseconds: 29500),
      );
      expect(r.list.where((v) => v.uri == mediaUri), isEmpty);
    });

    test('크기가 다르면 다른 영상 (같은 이름 다른 파일)', () {
      final PickedResult r = RecentVideos.picked(
        before,
        uri: fileUri,
        name: 'Intern.mkv',
        size: 123,
        now: t1,
      );
      expect(r.movedFrom, isEmpty);
      expect(r.list.length, 3);
      expect(r.list.first.position, Duration.zero);
    });

    test('크기를 모르는 예전 줄은 이름만 같아도 같은 영상', () {
      final List<RecentVideo> old = [
        RecentVideo(uri: mediaUri, name: 'Intern.mkv', openedAt: t0),
      ];
      final PickedResult r = RecentVideos.picked(
        old,
        uri: fileUri,
        name: 'Intern.mkv',
        size: 5,
        now: t1,
      );
      expect(r.movedFrom, [mediaUri]);
      expect(r.list.single.size, 5);
    });

    test('같은 주소로 다시 고르면 옮김 없이 맨 앞으로, 크기 기록', () {
      final PickedResult r = RecentVideos.picked(
        before,
        uri: mediaUri,
        name: 'Intern.mkv',
        size: 3588674588,
        now: t1,
      );
      expect(r.movedFrom, isEmpty);
      expect(r.list.first.uri, mediaUri);
      expect(r.list.length, 2);
    });

    test('크기는 저장했다 다시 읽힌다', () {
      final RecentVideo v = before[1];
      expect(RecentVideo.fromJson(v.toJson()), v);
    });

    test('이미 두 번 들어간 같은 영상은 하나로 합침 (가장 최근 위치)', () {
      final List<RecentVideo> twice = [
        RecentVideo(
          uri: fileUri,
          name: 'Intern.mkv',
          openedAt: t1,
          position: const Duration(seconds: 22),
        ),
        RecentVideo(
          uri: mediaUri,
          name: 'Intern.mkv',
          openedAt: t0,
          position: const Duration(seconds: 89),
        ),
      ];
      final PickedResult r = RecentVideos.picked(
        twice,
        uri: 'content://third',
        name: 'Intern.mkv',
        size: 9,
        now: t1,
      );
      expect(r.movedFrom, [fileUri, mediaUri]);
      expect(r.list.single.uri, 'content://third');
      expect(r.list.single.position, const Duration(seconds: 22));
    });
  });
}
