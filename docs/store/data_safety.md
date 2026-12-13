# 데이터 안전 / 앱 개인정보 보호 답안 (2026-11-02, 12-13 외부 리뷰 반영 — 상품 6개·화면 열람 기록)

근거(앱 사실): **Talkverse 계정 로그인은 선택**(Google·네이버·카카오·Apple, 이메일(데모) 로그인; 서버 auth.talkverse.uk = Cloudflare). 로그인하면 이메일·이름(제공자가 주는 범위)·계정 ID·세션 토큰을 서버에 저장. **인앱 구입 6개**(자동 갱신 구독 lang_es_1m·lang_es_3m·lang_es_1y, 비소모성 lang_es_life, 종합 패키지 all_1y(구독)·all_life) — 결제는 App Store/Google Play 가 처리, 앱·서버는 영수증(거래 번호·상품 ID)만 확인. 학습 기록·설정은 기기 안(SQLite·shared_preferences)에만. **화면 열람 기록**(어느 회화·유료 화면을 열었는지, 같은 화면은 하루 한 번) — **로그인한 경우에만** 서버로 보내고 환불 심사·서비스 개선에 쓴다. 로그아웃·탈퇴 때 기기에 남은 대기열을 지운다(`lib/usage_log.dart`). 앱 안 업데이트(GitHub 릴리스 APK 설치)는 12-13 에 뺐다. 광고·분석·크래시 SDK 없음. 추적 없음.
기준: 한자 앱 `docs/store/data_safety.md`.

## App Store — 앱 개인정보 보호(App Privacy)
| 질문 | 답 |
|---|---|
| 데이터를 수집하나요? | **예** |
| 연락처 정보 → 이메일 주소 | 앱 기능(계정 로그인·구매 복원) · 사용자와 연결됨 · 추적 아님 |
| 연락처 정보 → 이름 | 로그인 제공자가 넘기는 경우만 · 앱 기능 · 사용자와 연결됨 · 추적 아님 |
| 식별자 → 사용자 ID | Talkverse 계정 ID · 앱 기능 · 사용자와 연결됨 · 추적 아님 |
| 구매 → 구매 내역 | 이용권 복원·기기 간 공유 · 앱 기능 · 사용자와 연결됨 · 추적 아님 |
| 사용 데이터 → 제품 상호작용 | 화면 열람 기록(로그인한 사용자만, 하루 한 번) · 앱 기능(환불 심사)·분석(서비스 개선) · 사용자와 연결됨 · 추적 아님 |
| 그 밖(진단·위치·오디오 등) | **수집 안 함** |
| 추적(ATT) | **아니요** |
| 개인정보처리방침 URL | 스페인어유니버스 방침 페이지(talkverse.uk 세션에 계정·결제 절 추가 요청) |

### Privacy Manifest(PrivacyInfo.xcprivacy) — 아직 없음, 한자 앱처럼 추가 필요
- `NSPrivacyTracking` = false, `NSPrivacyCollectedDataTypes`: EmailAddress·Name·UserID·PurchaseHistory·ProductInteraction(linked, not tracking, AppFunctionality). 출시는 통합 앱이라 통합 앱 쪽 파일에 넣는다(uk). 필수 사유 API: UserDefaults `CA92.1`.

## Google Play — 데이터 보안(Data safety)
| 질문 | 답 |
|---|---|
| 수집·공유 | **예(수집)**, 공유 없음 |
| 수집 항목 | 이메일 주소·이름(선택, 계정 관리) · 사용자 ID(계정 관리) · 구매 내역(이용권 복원) · 앱 활동 → 앱 상호작용(화면 열람 기록, 로그인 시만 — 환불 심사·분석) |
| 전송 중 암호화 | 예(HTTPS) |
| 삭제 요청 | 예 — 앱 안 "프로필 → 계정 → 계정 삭제" + https://talkverse.uk/account/delete |
| 광고 / 광고 ID | 아니요 / 아니요 |
| 디지털 구매 | 예 — 인앱 구입 |

## 스토어 내기 전에 걸리는 것 (es 고유)
- ~~Android `REQUEST_INSTALL_PACKAGES`~~ — 12-13 에 권한(묶음이 넣는 것도 `tools:node="remove"`)·FileProvider·설치 통로·「앱 업데이트」 코드를 모두 뺐다.
- ~~iOS 마이크·음성 인식 권한 문구~~ — 12-13 에 `Info.plist` 에서 뺐다(이 앱에는 말하기·음성 인식 기능이 없다).
