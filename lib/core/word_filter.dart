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
};

bool isBlockedWord(String w) => kBlockedWords.contains(w.trim().toLowerCase());
