import 'ui_lang.dart';

export 'ui_lang.dart';

/// 화면 문구 — 고른 화면 언어([UiLang], 29개)의 묶음에서 찾고, 없으면 한국어 그대로.
/// 화면 문구(메뉴·버튼·안내)만 바뀐다. 회화·단어 콘텐츠는 그대로.
String tr(String ko) => UiLang.tr(ko);

/// 보간 문구 — 틀을 통째로 옮긴 뒤 `{0}`, `{1}`… 자리에 값을 채운다.
/// 예) trf('{0}단계 · 문장당 {1}초', [stage, sec])
String trf(String template, List<Object?> args) {
  var s = UiLang.tr(template);
  for (var i = 0; i < args.length; i++) {
    s = s.replaceAll('{$i}', '${args[i]}');
  }
  // 영어 단수: 「1 episodes」→「1 episode」(uk 12-10, 커리큘럼 「N편」 등)
  if (UiLang.code == 'en') s = s.replaceAllMapped(_enOne, (m) => '${m[1]}${m[2]}');
  return s;
}

final _enOne = RegExp(r'(?<![\d.,])(1 )(episode|item|session|word|sentence|day|minute|card|line|stage|lesson|verb|time|question)s\b');

/// 두 항목 사이에 놓는 화살표 — 오른쪽에서 왼쪽으로 쓰는 화면(아랍어·페르시아어)에서는 ←.
String get arrowFwd => UiLang.rtl ? '←' : '→';
