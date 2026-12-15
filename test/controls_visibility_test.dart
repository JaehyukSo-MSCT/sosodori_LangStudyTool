import 'package:langstudytool/features/player/controls_visibility.dart';
import 'package:test/test.dart';

/// 조작 버튼 보이기/숨기기 (F3-6). 3초 대신 짧은 시간으로 시험한다.
void main() {
  const Duration hide = Duration(milliseconds: 40);
  const Duration wait = Duration(milliseconds: 90);

  late int changes;
  late ControlsVisibility c;
  setUp(() {
    changes = 0;
    c = ControlsVisibility(onChanged: () => changes++, hideAfter: hide);
  });
  tearDown(() => c.dispose());

  test('처음엔 보이고, 한 번 누르면 숨김, 또 누르면 보임', () {
    expect(c.visible, isTrue);
    c.tap();
    expect(c.visible, isFalse);
    c.tap();
    expect(c.visible, isTrue);
    expect(changes, 2);
  });

  test('재생 중이면 잠시 뒤 저절로 숨김', () async {
    c.setPlaying(true);
    await Future<void>.delayed(wait);
    expect(c.visible, isFalse);
  });

  test('일시정지 중엔 안 숨김', () async {
    c.setPlaying(false);
    await Future<void>.delayed(wait);
    expect(c.visible, isTrue);
  });

  test('숨겨진 채 일시정지되면 다시 보임', () async {
    c.setPlaying(true);
    c.tap();
    expect(c.visible, isFalse);
    c.setPlaying(false);
    expect(c.visible, isTrue);
  });

  test('판이 열린 동안엔 안 숨김, 닫으면 다시 시계 시작', () async {
    c.setPlaying(true);
    c.hold();
    await Future<void>.delayed(wait);
    expect(c.visible, isTrue);
    c.release();
    await Future<void>.delayed(wait);
    expect(c.visible, isFalse);
  });

  test('막대를 끄는 동안은 안 숨김', () async {
    c.setPlaying(true);
    c.hold();
    await Future<void>.delayed(wait);
    expect(c.visible, isTrue);
    c.release();
    await Future<void>.delayed(wait);
    expect(c.visible, isFalse);
  });

  test('숨겨진 버튼 자리 누르기 = 보이기만', () {
    c.tap();
    c.show();
    expect(c.visible, isTrue);
    c.show();
    expect(changes, 2); // 이미 보이면 그대로
  });

  test('만지면 3초를 처음부터 다시 셈', () async {
    c.setPlaying(true);
    await Future<void>.delayed(const Duration(milliseconds: 25));
    c.touched();
    await Future<void>.delayed(const Duration(milliseconds: 25));
    expect(c.visible, isTrue); // 처음부터였으면 벌써 숨었을 시간
    await Future<void>.delayed(wait);
    expect(c.visible, isFalse);
  });
}
