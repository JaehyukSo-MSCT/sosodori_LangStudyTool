/// 같은 이름 자막 찾기 규칙 (F5-2, D-020).
///
/// 허락받은 폴더(들) 안의 자막 파일 이름 목록에서 영상과 이름이 같은 것을 고른다.
/// 폴더를 뒤지는 일은 안드로이드 쪽(`MainActivity.kt`의 `listSubtitleFiles`)이 하고,
/// 여기서는 이름만 보고 고른다 — 화면·폰과 떨어진 순수 Dart라 자동 시험을 할 수 있다.
library;

/// 자막으로 보는 확장자. 앞에 있을수록 먼저 고른다 — SMI 우선 (D-005).
const List<String> kSubtitleExtensions = [
  'smi',
  'srt',
  'ass',
  'ssa',
  'vtt',
  'sub',
  'txt',
];

/// [names] 중 [videoName]과 같은 이름의 자막을 골라 그 **번호**를 돌려준다. 없으면 null.
///
/// - `영화.avi` ↔ `영화.smi` / `영화.srt` … (대소문자·앞뒤 빈칸 무시)
/// - 정확히 같은 이름이 없으면 `영화.ko.srt`·`영화.kor.smi`처럼 이름 뒤에 짧은 언어 표시가
///   붙은 것도 받는다 (흔한 이름 짓기라서). 정확히 같은 이름이 늘 먼저다.
/// - 그래도 없으면 **"제목 + 연도"(또는 "제목 + S01E01")가 같은** 자막도 받는다 (D-022).
///   영화 파일과 자막을 다른 곳에서 받으면 `The Intern 2015.1080p.WEB-DL.mkv` ↔
///   `The.Intern.2015.HDRip.XviD.srt`처럼 뒤쪽 꼬리표만 다른 일이 흔해서 (대표 폰에서 실제로 겪음).
///   연도·회차 표시가 없는 이름은 엉뚱한 자막을 잡을 수 있어 이 규칙을 쓰지 않는다.
/// - 같은 순위끼리는 [kSubtitleExtensions] 순서(SMI 먼저), 그다음 목록 순서.
int? bestSameNameSubtitle(String videoName, List<String> names) {
  final String base = _base(videoName);
  if (base.isEmpty) return null;
  final String? titleKey = movieTitleKey(videoName);
  int? best;
  int bestRank = 1 << 30;
  for (int i = 0; i < names.length; i++) {
    final int? rank = _rank(base, names[i], titleKey);
    if (rank != null && rank < bestRank) {
      best = i;
      bestRank = rank;
    }
  }
  return best;
}

/// 순위 (작을수록 좋음). 같은 이름 자막이 아니면 null.
int? _rank(String videoBase, String fileName, String? titleKey) {
  final String name = fileName.trim().toLowerCase();
  final int dot = name.lastIndexOf('.');
  if (dot <= 0) return null;
  final int extRank = kSubtitleExtensions.indexOf(name.substring(dot + 1));
  if (extRank < 0) return null;
  final String stem = name.substring(0, dot);
  if (stem == videoBase) return extRank;
  // `영화.ko` → 언어 표시는 영문자 2~5자만 (`영화.part2` 같은 다른 이름을 잘못 잡지 않게).
  if (stem.startsWith('$videoBase.')) {
    final String tag = stem.substring(videoBase.length + 1);
    if (RegExp(r'^[a-z]{2,5}$').hasMatch(tag)) {
      return 100 + extRank;
    }
  }
  if (titleKey != null && movieTitleKey(name) == titleKey) return 200 + extRank;
  return null;
}

/// 파일 이름 → "같은 영화인지" 비교할 열쇠. 연도나 회차 표시가 없으면 null.
///
/// - `The Intern 2015.1080p.WEB-DL.x264.AC3.mkv` → `the intern 2015`
/// - `Friends.S01E01.720p.mkv` → `friends s01e01`
/// - 점·밑줄·괄호·대괄호·하이픈은 빈칸으로 본다. 첫 낱말은 연도로 치지 않는다 (`2012.2009.mkv` = 영화 "2012").
/// - 연도 뒤에 회차가 바로 오면 회차까지 (`Show 2019 S01E02`).
String? movieTitleKey(String fileName) {
  String name = fileName.trim().toLowerCase();
  final int dot = name.lastIndexOf('.');
  if (dot > 0 && dot >= name.length - 5) name = name.substring(0, dot); // 확장자
  final List<String> words = name
      .split(RegExp(r'[\s._\-\[\]()]+'))
      .where((String w) => w.isNotEmpty)
      .toList();
  final RegExp year = RegExp(r'^(19|20)\d{2}$');
  final RegExp episode = RegExp(r'^s\d{1,2}e\d{1,3}$');
  for (int i = 1; i < words.length; i++) {
    if (episode.hasMatch(words[i])) return words.sublist(0, i + 1).join(' ');
    if (year.hasMatch(words[i])) {
      final bool episodeNext =
          i + 1 < words.length && episode.hasMatch(words[i + 1]);
      return words.sublist(0, episodeNext ? i + 2 : i + 1).join(' ');
    }
  }
  return null;
}

/// 파일 이름에서 마지막 확장자를 뺀 부분 (소문자). `Friends.S01E01.avi` → `friends.s01e01`.
String _base(String fileName) {
  final String name = fileName.trim().toLowerCase();
  final int dot = name.lastIndexOf('.');
  return dot > 0 ? name.substring(0, dot) : name;
}

/// 저장된 허락 폴더 목록 읽기. 망가진 값은 빈 목록.
List<String> subtitleFoldersFromJson(Object? json) => [
  if (json is List)
    for (final Object? e in json)
      if (e is String && e.isNotEmpty) e,
];

/// 폴더를 목록에 더한다 (이미 있으면 그대로).
List<String> withSubtitleFolder(List<String> folders, String folder) =>
    folders.contains(folder) ? folders : [...folders, folder];

/// 허락 폴더 주소 → 화면에 보일 이름 (설정 화면 "자막 찾는 폴더").
///
/// `content://com.android.externalstorage.documents/tree/primary%3AMovies%2Fstudy` → `Movies/study`.
/// 내장 저장소(`primary`)가 아니면(SD카드 등) 앞에 `SD카드 · `를 붙인다. 모양이 다르면 주소 끝부분.
String folderLabel(String treeUri) {
  final int at = treeUri.indexOf('/tree/');
  if (at < 0) return treeUri.split('/').last;
  String id = treeUri.substring(at + 6);
  final int slash = id.indexOf('/');
  if (slash >= 0) id = id.substring(0, slash);
  try {
    id = Uri.decodeComponent(id);
  } on ArgumentError {
    // 이상한 글자가 섞였으면 그대로 보여 준다
  }
  final int colon = id.indexOf(':');
  if (colon < 0) return id;
  final String volume = id.substring(0, colon);
  final String path = id.substring(colon + 1);
  final String shown = path.isEmpty ? '(맨 위)' : path;
  return volume == 'primary' ? shown : 'SD카드 · $shown';
}

/// 폴더를 목록에서 뺀다.
List<String> withoutSubtitleFolder(List<String> folders, String folder) => [
  for (final String f in folders)
    if (f != folder) f,
];
