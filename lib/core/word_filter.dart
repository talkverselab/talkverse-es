/// 단어표·퀴즈에서 빼는 낱말 — 비속어·성인 말(12+ 등급, uk 심사 점검 2026-11-23).
/// 빈도 통계 원본(`lang_es_top.csv`)은 그대로 두고, 앱 DB 에 넣을 때 거른다.
const kBlockedWords = {
  'cabrón', 'cabrona', 'cagar', 'carajo', 'coño', 'culo', 'droga', 'drogas', 'follar', 'hostia', 'hostias',
  'joder', 'jodido', 'jodida', 'maricón', 'marica', 'mierda', 'pendejo', 'puta', 'puto', 'putas', 'putos',
  'sexo', 'zorra', 'gilipollas', 'polla', 'cojones', 'verga', 'chingar', 'capullo', 'idiota', 'imbécil',
  // uk 공통 판정 12-08 ⑩ — 취함·클럽·몸매·성매매
  'borracho', 'borracha', 'borrachos', 'emborracharse', 'resaca', 'club', 'discoteca', 'teta', 'tetas', 'desnudo', 'desnuda',
  'prostituta', 'prostitutas', 'puticlub', 'chingado', 'chingada',
  // 문화 점검 12-25 — 욕·성적인 말, 중남미에서 욕이 되는 말, 뜻풀이만으로 오해할 말
  'perra', 'bastardo', 'boludo', 'joda', 'cagado', 'mear', 'pedo', 'coña', 'trasero', 'gemido', 'sexual', 'mama',
  'pinche', 'papo', 'pico', 'concha', 'violar', 'indio',
  // 낱말 점검 12-26 — 자살
  'suicidio',
};

bool isBlockedWord(String w) => kBlockedWords.contains(w.trim().toLowerCase());

/// 단어 카드·퀴즈에서만 숨기는 낱말(12-26) — 기본형이 따로 있는 활용형(sepa·tonta·sos), 입말 조각(uh·ja), 지역 속어(güey·luca).
/// DB 에는 남겨 회화에서 누르면 뜻이 나온다.
const kCardHiddenWords = {'sepa', 'tonta', 'sos', 'uh', 'ja', 'güey', 'luca'};

bool isCardHidden(String w) => kCardHiddenWords.contains(w.trim().toLowerCase());

/// 표제어를 바꾼 낱말(12-26): 옛 표제어 → 새 표제어. 회화 칩과 그림 목록에는 옛 말이 남아 있어 양쪽으로 잇는다.
const kRenamedWords = {'euros': 'euro', 'dólares': 'dólar', 'repente': 'de repente', 'través': 'a través de', 'pesos': 'peso'};

String currentWord(String w) => kRenamedWords[w.toLowerCase()] ?? w;

String? formerWord(String w) {
  for (final e in kRenamedWords.entries) {
    if (e.value == w.toLowerCase()) return e.key;
  }
  return null;
}
