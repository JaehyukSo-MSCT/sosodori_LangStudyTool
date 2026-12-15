/// 영상 안 자막 (MKV 등 영상 파일 안에 든 자막 — D-005, D-012).
///
/// 앱이 자막을 직접 그린다는 원칙(D-012)은 그대로다: 재생 엔진(mpv)에서 **지금 보여야 할 글자만**
/// 받아 앱의 자막 그리기(흰 글자·검은 테두리·4단계 크기)로 그린다. 싱크는 엔진의 `sub-delay`로.
/// 대가(D-012에 적어 둔 것): 엔진이 글자를 지금 것만 주므로, 파일 자막처럼 "문장 목록 전체"는 없다.
///
/// 이 파일은 엔진(media_kit)을 모르는 순수 Dart — 이름 붙이기·처음 고를 트랙 규칙을 자동 시험한다.
library;

/// 영상 안 자막 트랙 하나.
class EmbeddedSubtitle {
  const EmbeddedSubtitle({
    required this.id,
    this.title,
    this.language,
    this.isDefault = false,
  });

  /// 엔진의 트랙 번호 (mpv `sid`).
  final String id;

  /// 영상 파일에 적힌 트랙 이름 (없을 수 있음).
  final String? title;

  /// 언어 코드 (`kor`·`eng`·`ko` …, 없을 수 있음).
  final String? language;

  /// 영상 파일이 "기본"으로 표시한 트랙.
  final bool isDefault;

  /// 화면에 보일 이름: `한국어`, `English (SDH)`, 아무것도 없으면 `자막 2`.
  String label(int index) {
    final String? lang = languageName(language);
    final String t = (title ?? '').trim();
    if (lang != null && t.isNotEmpty && t.toLowerCase() != lang.toLowerCase()) {
      // 이름에 이미 언어가 들어 있으면(예: "Korean") 언어를 또 붙이지 않는다.
      return t.toLowerCase().contains(_englishName(language) ?? '\u0000')
          ? t
          : '$lang ($t)';
    }
    if (t.isNotEmpty) return t;
    if (lang != null) return lang;
    return '자막 ${index + 1}';
  }

  @override
  bool operator ==(Object other) =>
      other is EmbeddedSubtitle &&
      other.id == id &&
      other.title == title &&
      other.language == language &&
      other.isDefault == isDefault;

  @override
  int get hashCode => Object.hash(id, title, language, isDefault);
}

/// 자주 보는 언어 코드 → 이름. 모르는 코드는 코드 그대로 (대문자).
String? languageName(String? code) {
  if (code == null || code.trim().isEmpty) return null;
  final String c = code.trim().toLowerCase();
  return _names[c] ?? c.toUpperCase();
}

String? _englishName(String? code) =>
    code == null ? null : _english[code.trim().toLowerCase()];

const Map<String, String> _names = {
  'ko': '한국어',
  'kor': '한국어',
  'en': 'English',
  'eng': 'English',
  'ja': '日本語',
  'jpn': '日本語',
  'zh': '中文',
  'chi': '中文',
  'zho': '中文',
  'es': 'Español',
  'spa': 'Español',
  'fr': 'Français',
  'fre': 'Français',
  'fra': 'Français',
  'de': 'Deutsch',
  'ger': 'Deutsch',
  'deu': 'Deutsch',
};

const Map<String, String> _english = {
  'ko': 'korean',
  'kor': 'korean',
  'en': 'english',
  'eng': 'english',
  'ja': 'japanese',
  'jpn': 'japanese',
};

/// 처음 열 때 쓸 트랙: 저장해 둔 것([savedId])이 있으면 그것, 없으면 영상이 "기본"으로 표시한 것,
/// 그것도 없으면 첫 번째. 트랙이 없으면 null.
///
/// 언어로 고르지 않는 이유: 한국어 자막으로 영어를 공부할지, 영어 자막으로 들을지는 사람마다
/// 달라서 — 영상이 정한 기본을 따르고, 바꾸면 영상마다 기억한다 (D-019).
int? pickEmbedded(List<EmbeddedSubtitle> tracks, {String? savedId}) {
  if (tracks.isEmpty) return null;
  if (savedId != null) {
    final int i = tracks.indexWhere((t) => t.id == savedId);
    if (i >= 0) return i;
  }
  final int d = tracks.indexWhere((t) => t.isDefault);
  return d >= 0 ? d : 0;
}
