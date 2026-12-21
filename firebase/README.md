# 플레이 기록을 Firebase로 받기: 처음부터 끝까지

게임(telemetry.gd)이 테스터 폰에서 기록을 보내면 → **Firestore**(Firebase의 데이터베이스)에 쌓이고 →
내 컴퓨터로 내려받아 **SQL로 분석**하는 흐름이에요. 돈 안 드는 무료 요금제(Spark)로 다 돼요.

```
테스터 폰 ──보냄──▶ Firestore "events" (기록 전부, 도미노 자리까지)
          └─보냄──▶ Google Analytics (짧은 버전, 그래프용·선택)
Firestore ──tools/telemetry_pull.py──▶ 내 컴퓨터 play.db (SQLite) ──▶ SQL로 분석
```

---

## 1단계. Firebase 프로젝트 만들기 (5분)

1. https://console.firebase.google.com 에 구글 계정으로 들어가기
2. **프로젝트 추가** → 이름 예: `elements-domino`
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
   projectId: "elements-domino",  → telemetry.cfg 의 project_id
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
project_id="elements-domino"
api_key="AIza...."

[analytics]
measurement_id="G-XXXXXXX"
api_secret="복사한 값"
```

- 값이 비어 있는 쪽은 안 보내요 (Firestore만 쓰려면 analytics 두 줄은 비워 둬도 됨).
- 이 파일은 내보내기 설정(include_filter)에 들어가 있어서 APK·웹 빌드에 같이 들어가요.

## 6단계. 잘 들어오는지 확인

1. 게임을 켜서 판 하나를 깨기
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
하루 쓰기 2만 건, 읽기 5만 건, 저장 1GB. 테스터 12명이 하루 판 50개씩 해도 쓰기 3천 건 정도라 충분해요.
방법 A는 받을 때마다 기록 전부를 읽으니, 기록이 5만 건을 넘으면 하루 한 번만 받기.

---

## 기록 종류 (name 칸)

| name | 언제 | 중요한 값 |
|---|---|---|
| session_start | 앱 켤 때 | ver(버전), os |
| level_start | 판 시작 | level(판 이름표 예: pond_3, 도전은 c12), visit(몇 번째 들어옴), cleared(전에 깼는지) |
| level_end | PUSH 결과 / 밀지 않고 끝내기 | result(clear·fail·giveup), try_sec(이번 시도 생각 시간), visit_sec, total_sec(이 판 누적), push_n, placements(도미노 자리) |
| level_first_clear | 스테이지 판 처음 깸, 판마다 한 번 | **total_sec(처음 깰 때까지 걸린 총 시간)**, visits, pushes, retries, fails, stars |
| level_leave | 판에서 나감 | reason(menu·next), visit_sec, pushes, cleared |
| retry / hint | 다시 하기 / 힌트 | tries, cost |
| run_over | 도전 끝 | score, score_stage·kill·bonus·minus, stage, run_sec, hints, clean, relics |

시간(…_sec)은 "판 위에서 놓기·연출 중"에만 흘러요. 앱을 내려 두거나, 메뉴를 열거나, 다시보기·결과 화면은 안 셈.

## 예시 SQL (방법 A, SQLite)

```sql
-- 1) 판별 난이도: 처음 깰 때까지 평균 몇 분, PUSH 몇 번
SELECT level, COUNT(*) AS 깬사람, ROUND(AVG(total_sec)/60.0, 1) AS 평균분,
       ROUND(AVG(pushes), 1) AS 평균PUSH, ROUND(AVG(retries), 1) AS 평균다시하기
FROM events WHERE name = 'level_first_clear' AND dev = 0
GROUP BY level ORDER BY 평균분 DESC;

-- 2) 막힌 판: 들어왔다가 못 깨고 나간 횟수
SELECT level, COUNT(*) AS 포기, ROUND(AVG(visit_sec)/60.0, 1) AS 머문분
FROM events WHERE name = 'level_leave' AND mode = 'stage' AND dev = 0
  AND json_extract(raw, '$.cleared') = 0
GROUP BY level ORDER BY 포기 DESC;

-- 3) 판별 성공률과 한 번 시도에 생각하는 시간
SELECT level, COUNT(*) AS 시도, ROUND(100.0 * SUM(result = 'clear') / COUNT(*)) AS 성공률,
       ROUND(AVG(try_sec)) AS 평균생각초
FROM events WHERE name = 'level_end' AND mode = 'stage' AND dev = 0
GROUP BY level;

-- 4) 도전 모드: 어디까지 가고 점수는 얼마
SELECT stage, score, ROUND(run_sec/60.0, 1) AS 분, json_extract(raw, '$.hints') AS 힌트
FROM events WHERE name = 'run_over' AND dev = 0 AND practice = 0 ORDER BY score DESC;

-- 5) 한 판을 사람들이 어떻게 깼는지 (도미노 자리)
SELECT uid, json_extract(raw, '$.placements') FROM events
WHERE name = 'level_end' AND level = 'pond_3' AND result = 'clear';
```

## 예시 SQL (방법 B, BigQuery)

애널리틱스 표는 값이 `event_params` 안에 묶여 있어서 꺼내는 함수를 하나 써요.

```sql
-- 판별 처음 깰 때까지 평균 시간
SELECT
  (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'level') AS level,
  COUNT(*) AS players,
  ROUND(AVG((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'total_sec')) / 60, 1) AS avg_min
FROM `프로젝트ID.analytics_숫자.events_*`
WHERE event_name = 'level_first_clear'
GROUP BY level ORDER BY avg_min DESC;
```
