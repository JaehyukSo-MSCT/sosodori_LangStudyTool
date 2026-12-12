import 'package:cp949_codec/cp949_codec.dart';

import 'subtitle_loader.dart';
import 'subtitle_track.dart';

/// 시험용 자막 (임시 — F5-2·F5-3 자막 파일 불러오기가 생기면 지운다).
///
/// 시험 영상(Sintel 예고편 52초)에 맞춘 **직접 쓴** 짧은 SMI. 영화 대사가 아니다 (CLAUDE.md 4장).
/// 문장마다 나오는 시각을 적어 두어, 화면의 0.1초 시간 표시와 맞는지 눈으로 확인할 수 있다.
/// 한국어·영어 두 언어(KRCC·ENCC), 두 줄(<br>), 빈 문장(&nbsp;)으로 사라지기를 함께 시험한다.
const String _kSampleSmi = '''
<SAMI>
<HEAD>
<STYLE TYPE="text/css">
<!--
P { margin-left:8pt; margin-right:8pt; }
.KRCC { Name:Korean; lang:ko-KR; }
.ENCC { Name:English; lang:en-US; }
-->
</STYLE>
</HEAD>
<BODY>
<SYNC Start=1000><P Class=KRCC>시험 자막 하나 - 1.0초에 나옴
<SYNC Start=1000><P Class=ENCC>Test subtitle one - 1.0s
<SYNC Start=4000><P Class=KRCC>&nbsp;
<SYNC Start=4000><P Class=ENCC>&nbsp;
<SYNC Start=5000><P Class=KRCC>둘 - 5.0초<br>두 줄 자막도 가운데로
<SYNC Start=5000><P Class=ENCC>Two - 5.0s<br>two lines, centered
<SYNC Start=9500><P Class=KRCC>&nbsp;
<SYNC Start=9500><P Class=ENCC>&nbsp;
<SYNC Start=10000><P Class=KRCC>셋 - 10.0초 (13.0초에 사라짐)
<SYNC Start=10000><P Class=ENCC>Three - 10.0s (gone at 13.0s)
<SYNC Start=13000><P Class=KRCC>&nbsp;
<SYNC Start=13000><P Class=ENCC>&nbsp;
<SYNC Start=20000><P Class=KRCC>넷 - 20.0초, 옛 한글 방식(EUC-KR)으로 읽음: 똠
<SYNC Start=20000><P Class=ENCC>Four - 20.0s
<SYNC Start=24000><P Class=KRCC>&nbsp;
<SYNC Start=24000><P Class=ENCC>&nbsp;
<SYNC Start=30000><P Class=KRCC>다섯 - 30.0초. 아주 긴 문장은 화면 너비에 맞춰 저절로 다음 줄로 넘어가야 합니다
<SYNC Start=30000><P Class=ENCC>Five - 30.0s
<SYNC Start=35000><P Class=KRCC>&nbsp;
<SYNC Start=35000><P Class=ENCC>&nbsp;
<SYNC Start=45000><P Class=KRCC>여섯 - 45.0초 (50.0초에 사라짐)
<SYNC Start=45000><P Class=ENCC>Six - 45.0s
<SYNC Start=50000><P Class=KRCC>&nbsp;
<SYNC Start=50000><P Class=ENCC>&nbsp;
</BODY>
</SAMI>
''';

/// 시험용 자막의 언어별 문장 목록 (한국어 먼저).
///
/// 일부러 옛 한국 방식(CP949) 바이트로 바꾼 뒤 실제 자막 읽기 길(글자 판별 → SMI 읽기)을
/// 그대로 거치게 한다 — 폰에서도 EUC-KR 자막이 깨지지 않는지 함께 확인하려고 (F5-6).
List<SubtitleTrack> loadSampleSubtitles() {
  final List<SubtitleTrack> tracks = const SubtitleLoader().load(
    cp949.encode(_kSampleSmi),
    fileName: 'sample.smi',
  );
  // 한국어를 맨 앞에 — 처음 고른 언어가 한국어가 되게.
  return [
    ...tracks.where((t) => t.label == 'Korean'),
    ...tracks.where((t) => t.label != 'Korean'),
  ];
}

/// 자막 판에 보일 시험용 자막 파일 이름.
const String kSampleSubtitleName = '시험용 자막 (sample.smi)';
