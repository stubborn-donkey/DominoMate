# 플레이 기록을 Firebase로 받기: 처음부터 끝까지

게임(telemetry.gd)이 테스터 폰에서 기록을 보내면 → **Firestore**(Firebase의 데이터베이스)에 쌓이고 →
내 컴퓨터로 내려받아 **SQL로 분석**하는 흐름이에요. 돈 안 드는 무료 요금제(Spark)로 다 돼요.

```
테스터 폰 ──보냄──▶ Firestore "events" (판별 요약과 처음·마지막 배치)
          └─보냄──▶ Google Analytics (짧은 버전, 그래프용·선택)
Firestore ──tools/telemetry_pull.py──▶ 내 컴퓨터 play.db (SQLite) ──▶ SQL로 분석
```

---

## 1단계. Firebase 프로젝트 만들기 (5분)

1. https://console.firebase.google.com 에 구글 계정으로 들어가기
2. **프로젝트 추가** → 이름 예: `domino-mate`
3. "Google 애널리틱스 사용" 은 **켜기** (그래프용 측정 ID를 같이 받음). 애널리틱스 계정은 새로 만들기, 위치는 대한민국
4. 만들어질 때까지 기다리기

## 2단계. Firestore 데이터베이스 만들기

1. 왼쪽 메뉴 **빌드 → Firestore Database → 데이터베이스 만들기**
2. 위치: `asia-northeast3 (서울)` (한 번 정하면 못 바꿈)
3. **프로덕션 모드**로 시작
4. 만들어지면 위쪽 **규칙** 탭 → 안에 있는 글을 다 지우고 `firebase/firestore.rules` 내용을 붙여넣기 → **게시**
   - 이 규칙은 "게임은 기록을 새로 만들기만 가능, 읽기·고치기·지우기는 금지" 라는 뜻이에요. 그래서 API 키가 앱 안에 들어 있어도 남이 기록을 훔쳐 보거나 지울 수 없어요.

## 3단계. 웹 앱 등록하기 (API 키와 측정 ID 받기)

게임이 HTTP로 직접 보내기 때문에 안드로이드 앱이 아니라 **웹 앱**으로 등록해요 (웹 빌드·APK 둘 다 같은 값 사용).

1. 프로젝트 개요(집 모양) 옆 **⚙ → 프로젝트 설정 → 일반**
2. 아래쪽 "내 앱"에서 **`</>` (웹)** 누르기 → 앱 닉네임 `game` → 등록 (호스팅 체크는 안 함)
3. 나오는 코드에서 아래 세 값을 복사:
   ```js
   apiKey: "AIza....",            → telemetry.cfg 의 api_key
   projectId: "domino-mate",  → telemetry.cfg 의 project_id
   measurementId: "G-XXXXXXX"     → telemetry.cfg 의 measurement_id
   ```
   (나중에 다시 보려면: 프로젝트 설정 → 일반 → 내 앱 → SDK 설정 및 구성 → "구성")

## 4단계. 애널리틱스 비밀값 만들기 (그래프 안 볼 거면 건너뛰어도 됨)

1. https://analytics.google.com → 왼쪽 아래 **관리(톱니)**
2. **데이터 수집 및 수정 → 데이터 스트림** → 웹 스트림(3단계에서 생긴 것) 누르기
3. **Measurement Protocol API 비밀번호 → 만들기** → 닉네임 `game` → 만들기 → 값 복사 → `api_secret`

## 5단계. telemetry.cfg 채우기

```ini
[firebase]
project_id="domino-mate"
api_key="AIza...."

[analytics]
measurement_id="G-XXXXXXX"
api_secret="복사한 값"
```

- 값이 비어 있는 쪽은 안 보내요 (Firestore만 쓰려면 analytics 두 줄은 비워 둬도 됨).
- 이 파일은 내보내기 설정(include_filter)에 들어가 있어서 APK·웹 빌드에 같이 들어가요.

## 6단계. 잘 들어오는지 확인

1. 스테이지를 클리어하고 목록이나 다음 판으로 이동하기
2. Firebase 콘솔 → Firestore Database → **데이터** 탭 → `events` 안에 기록이 생겼는지 보기
   - 인터넷이 끊겨 있으면 폰에 모아 뒀다가(최대 500개) 30초마다 다시 보내요.
3. 개발자 모드로 한 판은 `dev = true` 로 들어가요 (분석할 때 빼면 됨).

---

## 7단계. 데이터베이스로 받기

### 방법 A (추천, 무료): 내 컴퓨터 SQLite로 내려받기

1. 서비스 계정 키 받기: 프로젝트 설정 → **서비스 계정** → **새 비공개 키 생성** → JSON 파일 저장
   - ⚠ 이 파일은 프로젝트 전체 열쇠예요. **GitHub에 올리거나 남에게 보내지 말기.** (저장소 `.gitignore`에 `*-key.json` 추가해 둠 → 파일 이름을 `firebase-key.json` 처럼 끝나게 저장)
2. 처음 한 번: 파이썬 설치 후 `pip install google-auth requests`
3. 받기: `python tools/telemetry_pull.py --key firebase-key.json --db play.db`
   - 여러 번 돌려도 같은 기록은 한 번만 들어가요. 새 기록만 더해짐.
4. 보기: **DB Browser for SQLite** (무료 프로그램)로 `play.db` 열기 → "SQL 실행" 탭에 아래 예시 붙여넣기

### 방법 B (무료): 애널리틱스 → BigQuery

애널리틱스로 간 짧은 버전(도미노 자리 목록 빼고 값 25개까지)을 구글 BigQuery로 매일 옮겨 줘요.
1. 애널리틱스 **관리 → 제품 링크 → BigQuery 링크 → 연결** → Firebase 프로젝트 고르기 → 위치 서울 → "매일" 체크 → 제출
2. 다음 날부터 `analytics_숫자.events_날짜` 표가 생김
- 카드 없이 쓰는 BigQuery 무료(샌드박스)는 저장 10GB까지, 표가 일정 기간 뒤 지워질 수 있어요.

### 방법 C (유료 요금제 필요): Firestore → BigQuery 실시간 확장 프로그램

"Stream Firestore to BigQuery" 확장 프로그램. **Blaze(종량제) 요금제 + 카드 등록**이 필요해서 지금은 비추천.
테스터가 수백 명 넘어가면 그때 검토.

### 무료 한도 (Firestore)
하루 쓰기 2만 건, 읽기 5만 건, 저장 1GB. 테스터 12명이 하루 판 50개씩 해도 판별 쓰기 600건 정도라 충분해요.
방법 A는 받을 때마다 기록 전부를 읽으니, 기록이 5만 건을 넘으면 하루 한 번만 받기.

---

## 판별 기록 (schema 2)

[컬럼 정의와 실패 배치 분석, 저장량 추정](BOARD_TELEMETRY.md)

기존 events 모음과 생성 전용 규칙을 유지한다. 새 문서는 name이 board이고 문서 ID는 무작위 board_id다. 같은 판을 다시 전송해도 새 문서를 추가하지 않는다. 이전 버전에서 전송을 기다리던 기록은 기존 형식으로 전송한다.

- 스테이지는 입장부터 목록 이동이나 다음 판까지 한 건이다. 다시 하기와 다시보기는 문서를 추가하지 않는다. 앱이 닫히면 다음 실행에서 마지막 로컬 체크포인트를 보낸다. 강제 종료 직전의 미저장 배치와 시간은 누락될 수 있다.
- 도전은 생성된 맵마다 한 건이다. 메뉴에서 이어하기를 선택하면 시작 시각과 누적 기록을 복원한다. 정산하거나 기존 도전을 버리고 새 도전을 시작할 때 보낸다. 보스 생존으로 같은 번호에 새 맵을 생성하면 별도 판이다.
- t는 판을 시작한 한국 시각 문자열이다. 예시는 `2026-12-22 23:12:56+09:00`이다. 이전 버전의 Unix 초 기록은 그대로 남는다. 종료 시각이나 실행 시각은 수집하지 않는다. play_sec는 배치와 연출에 쓴 누적 초, first_push_sec는 첫 밀기까지 누적 초이며 밀지 않았으면 -1이다. attempt_sec는 시도마다 밀기 또는 중단까지 쓴 초다. 1024번 초과 시 배열만 잘라 attempts_truncated를 표시한다.
- uid는 임의 기기 ID다. ver, os, dev, mode, level과 함께 저장한다. 스테이지의 테마와 이름은 버전별 level 코드로 조회한다. 도전은 c13처럼 단계만 표시하므로 해당 버전의 9판 주기 테마표를 참고한다. retries는 이번 판 재도전, draws는 유료 캡슐 뽑기, hints는 힌트 구매 횟수다. 무료 보상은 draws에서 제외한다.
- result는 마지막 시도 상태(clear, fail, giveup, leave), enemies와 remaining은 전체 및 남은 말 수다. 첫 배치 first_layout과 마지막 배치 final_layout은 고정 블록을 뺀 x,y,방향,종류,속성 문자열 배열이다. attempt_results와 attempt_remaining에 시도별 결과와 남은 말 수를 담는다. last_failed_layout에는 가장 최근에 밀고 실패한 배치를 보존한다. 스테이지 stars는 이번 방문 중 한 시도에서 달성한 최대 별 수이고 first_clear는 이번 방문의 최초 클리어 여부다.
- 도전은 run_id, stage, practice, hp(시작·종료), relics, challenge_star를 기록한다. 마지막 판은 score도 남긴다. map에는 생성기 버전, seed, need, 크기와 Godot 4 var_to_bytes → DEFLATE → Base64로 압축한 data가 있다. BoardRecord.unpack_map으로 초기 보드(지형·말·고정 블록·정답 포함), 초기 손패와 유물을 복원한다. 업데이트 전 저장에서 이어한 판은 seed와 need가 -1이며 이어받은 맵 기준이다.
- tools/telemetry_pull.py는 이전 SQLite 파일에 없는 칸을 추가한다. 배열과 맵은 raw에서 꺼낸다. 정적 웹 페이지에 서비스 계정 키를 넣거나 events 읽기 권한을 공개하지 않는다.

## SQLite 조회 예시

```sql
SELECT level, COUNT(*) AS visits, AVG(retries) AS retries, AVG(play_sec) AS seconds,
       SUM(result='fail') AS final_failures
FROM events WHERE schema=2 AND dev=0 AND mode='stage'
GROUP BY level;

SELECT board_id, level, remaining, json_extract(raw,'$.final_layout') AS layout
FROM events WHERE schema=2 AND result='fail' AND dev=0 AND COALESCE(practice,0)=0;
```

판별 집계이므로 위 실패 횟수는 모든 재시도의 실패 횟수가 아니다. 무작위 도전 맵은 stage만으로 동일한 맵이라고 판단하지 않는다.

---

## 도전 랭킹과 구글 로그인 켜기 (무료 요금제 그대로, 5분)

랭킹은 Firestore의 `ranks` 표에 한 사람이 한 줄씩 `닉네임(뽑은 번호나 직접 쓴 글자) · 단계 · 점수`만 저장해요 (게임 쪽 코드는 rank.gd).

1. Firebase 콘솔 → **빌드 → Authentication → 시작하기 → 로그인 방법 → 익명 → 사용 설정 → 저장**
   - 화면에 로그인 창이 뜨는 게 아니에요. 게임이 뒤에서 무작위 번호표를 받아, 자기 줄만 고칠 수 있게 하는 용도예요.
2. 같은 **로그인 방법** 화면 → **새 제공업체 추가 → Google → 사용 설정 → 지원 이메일 고르기 → 저장**
   - 지원 이메일은 로그인 창에서 사람들에게 보일 수 있으니 게임용 메일을 고르세요.
3. **Authentication → 설정 → 승인된 도메인 → 도메인 추가 → `stubborn-donkey.github.io`**
   - 로그인 창을 열어도 되는 웹 주소를 적어 두는 곳이에요. 빠지면 "로그인 실패"가 떠요.
4. **빌드 → Firestore Database → 규칙** 에서, `match /events/{id} { … }` 가 끝나는 바로 아래에
   `firebase/firestore.rules` 의 `function nick(n)` 부터 `match /saves/{uid} { … }` 까지 세 덩어리만 붙여넣기 → **게시**
   - 전체를 덮어쓰지 말 것. 콘솔에만 있는 다른 규칙(대시보드 읽기 등)이 지워질 수 있어요.

`saves` 표는 구글로 로그인한 사람의 진행 기록이에요 (게임 쪽 코드는 account.gd, 합치는 규칙은 cloud_save.gd). 본인만 읽고 쓸 수 있어요.

안드로이드 앱에서도 구글 로그인을 쓰려면 앱을 한 번 등록해요. 구글이 "이 서명이 찍힌 이 앱"만 믿기 때문이에요. 안 하면 계정을 골라도 "로그인 실패"가 떠요.

1. Firebase 콘솔 → ⚙ **프로젝트 설정 → 일반 → 내 앱 → 앱 추가 → Android**
2. 패키지 이름 `com.stubborndonkey.dominomate`, 디버그 서명 인증서 SHA-1에 아래 시험용 값 → **앱 등록**. 그 뒤 단계(google-services.json 등)는 필요 없으니 건너뛰기
3. 등록한 앱의 **디지털 지문 추가**로 나머지 SHA-1도 넣기

| 어디에 쓰는 서명 | SHA-1 |
|---|---|
| 시험용 APK (test-debug.keystore) | `9B:80:E8:8E:07:1F:DA:EE:09:E9:5C:35:E0:4D:73:ED:66:07:D5:04` |
| 플레이 콘솔에 올리는 서명 (upload.jks) | `58:50:6C:61:78:D2:24:79:DB:59:E1:11:54:25:BD:62:E8:08:35:8B` |
| 구글 플레이가 다시 찍는 서명 | 플레이 콘솔의 앱 서명 화면에서 복사 (첫 AAB를 올린 뒤) |

앱 만드는 준비와 출시 전 점검은 `tools/android/login/README.md` 를 봐요.

이상한 기록 지우기: Firestore → 데이터 → `ranks` 에서 그 줄의 문서를 삭제하면 돼요.

한계: 게임이 보낸 점수를 그대로 믿어요. 남의 줄은 못 고치지만, 실력 있는 사람이 자기 점수를 거짓으로 올리는 것은 못 막아요.

## 모두의 맵 켜기 (무료 요금제 그대로, 1분)

메이트 아레나에서 다른 사람이 올린 맵을 보는 기능이에요 (게임 쪽 코드는 arena_online.gd). 맵 하나가 `maps` 표의 한 줄이고, 그 안에 공유 코드가 그대로 들어가요.

1. **빌드 → Firestore Database → 규칙** 에서, 위에서 붙여넣은 `match /saves/{uid} { … }` 의 바로 위나 아래에
   `firebase/firestore.rules` 의 `match /maps/{id} { … }` 와 `match /reports/{id} { … }` 두 덩어리만 붙여넣기 → **게시**

닉네임 신고: `reports` 에 `user-{번호}_{신고한 사람}` 문서가 생기면 `ranks/{번호}` 나 `weekly/{주차}/ranks/{번호}` 에서 닉네임을 확인해요. 나쁜 닉네임이면 그 줄을 지우고, 계속 올리면 **Authentication → 사용자** 에서 그 사용자를 사용 중지하면 더는 못 올려요. 신고는 저절로 알려 주지 않으니 가끔 `reports` 를 열어 봐야 해요.

이상한 맵 지우기: Firestore → 데이터 → `maps` 에서 그 맵의 문서를 삭제하면 돼요. `flags` 는 신고한 사람 수이고, 3이 되면 게임 목록에서 저절로 숨겨져요. 잘못 숨겨진 맵은 `flags` 를 0으로 고치면 다시 보여요.

검사: `tests/arena_online_test.gd` (모의 서버만 사용)

규칙과 랭킹 검사: `tests/rank_test.gd` (내 컴퓨터의 모의 서버만 쓰고 진짜 기록은 건드리지 않음)

## 위클리 메이트 순위 켜기 (무료 요금제 그대로, 1분)

매주 월요일 오전 9시(한국)에 맵이 바뀌는 주간 순위예요 (게임 쪽 코드는 weekly.gd, weekly_rank.gd). `weekly/{주차}/ranks` 에 순위 줄, `weekly/{주차}/plays` 에 그때의 배치가 들어가요. 주차는 0부터 세요.

1. **빌드 → Firestore Database → 규칙** 에서 `match /maps/{id} {` 의 바로 위에
   `firebase/firestore.rules` 의 `match /weekly/{w} { … }` 한 덩어리만 붙여넣기 → **게시**. 다른 줄은 지우지 않기

서버 시계로 그 주에만 기록을 받고, 남의 배치는 그 주가 끝나야 볼 수 있어요. 총점은 부순 말 수와 도미노 수로 나올 수 있는 범위인지만 확인해요.

명예의 전당은 따로 켤 것이 없어요. 끝난 주의 `weekly/{주차}/ranks` 에서 1위와 내 순위만 읽어 와요 (weekly_rank.gd 의 `load_hall`). 받은 주는 기기에 남겨 두고 일주일 동안 다시 받지 않아서, 주마다 읽기가 5번쯤 들어요 (공동 1위가 많으면 조금 더). 1위의 줄을 서버에서 지우면 2위가 우승자로 바뀌고, 다른 사람의 화면에는 일주일 안에 반영돼요.

맵은 Firebase가 아니라 깃허브 페이지의 파일(저장소 stubborn-donkey.github.io 의 `domino-mate/weekly.json`)에 순서대로 들어 있고, 게임이 날짜를 세어 저절로 다음 맵을 열어요 (받는 쪽 코드는 weekly_feed.gd). 앱을 업데이트하지 않아도 이 파일만 올리면 새 맵이 나와요. 파일을 못 받으면 앱에 든 `weekly_maps.gd` 를 써요.

새 맵 더하기:

1. `tests/weekly_big.gd` 로 캐고 `tests/weekly_export.gd` 로 `weekly_maps.gd` 맨 뒤에 옮겨 적기
2. `godot --headless -s tests/weekly_feed_export.gd -- 새파일.json 지금올라간파일.json` 으로 파일 만들기. 이미 열린 주의 맵이 달라지면 멈춤
3. **맵을 공개하기 전에 정답 넣기.** `godot --headless -s tests/weekly_answers_export.gd -- 새파일.json 정답.json 풀이1.var 풀이2.var ...` 로 모으고, 대시보드 저장소의 `node tools/send_weekly_answers.mjs 정답.json --send` 로 보내기. 대시보드와 게임의 `위클리1정답` 이 읽어요. 주인만 볼 수 있고, 정답 파일은 공개 저장소에 넣지 않기
4. 새 파일을 홈 저장소의 `domino-mate/weekly.json` 으로 올리기. 이미 열린 주에는 맵을 더하거나 바꾸지 않기 (사람마다 다른 맵으로 겨루게 됨)

새 말이나 장치처럼 연쇄 규칙이 달라지는 맵은 `arena_code.gd` 의 `RULES` 를 올린 앱에서만 열리고, 옛 앱에는 업데이트 안내가 나와요.

미리 해 보기: 메이트 아레나 → 보관함 → 코드 입력에 `위클리 3` (3주차). 기록은 안 남고, 앱 출시용 파일에서는 안 돼요.

검사: `tests/weekly_rank_test.gd` (모의 서버만 사용), `tests/weekly_feed_test.gd` (맵 파일 받기)

## 이메일로 온 삭제 요청 처리하기

게임을 이미 지운 사람은 https://stubborn-donkey.github.io/privacy/domino-mate/delete/ 를 보고 게임용 메일로 요청해요. 이 페이지에 **받은 날부터 10일 안에** 지우고 답장한다고 적어 두었어요.

1. 번호 찾기
   - 구글로 로그인한 사람: Firebase 콘솔 → **Authentication → 사용자** 에서 보낸 사람의 메일 주소로 검색 → **사용자 UID** 복사. 메일을 보낸 주소와 로그인한 주소가 같은지 꼭 확인
   - 로그인하지 않은 사람: **Firestore → 데이터 → `ranks`** (위클리만 했으면 `weekly/{주차}/ranks`, 맵만 올렸으면 `maps`) 에서 `name` 으로 찾고, 적어 준 점수나 맵이 맞는지 확인. 문서 이름(`maps` 는 `uid` 칸)이 그 사람의 번호. 같은 닉네임이 여럿일 수 있으니 점수까지 맞을 때만 지우기
2. 그 번호의 문서 지우기: `ranks/{번호}`, `saves/{번호}`, 주차마다 `weekly/{주차}/ranks/{번호}` 와 `weekly/{주차}/plays/{번호}`, `maps` 에서 `uid` 가 그 번호인 맵 모두
3. **Authentication → 사용자** 에서 그 사용자 삭제. 맨 마지막에 하기 (먼저 지우면 번호를 다시 못 찾음)
4. 지웠다고 답장하기

기록 종류를 새로 서버에 저장하게 되면 `account.gd` 의 `erase()`, `tests/rank_test.gd` 의 `plant()`·`left()`, 개인정보처리방침, 이 목록을 함께 고치기.
