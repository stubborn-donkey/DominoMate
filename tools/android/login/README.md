# Android Google 계정 및 Google Play 출시 점검

웹은 기존 팝업을 유지한다. Android는 Credential Manager의 Google ID 토큰을 Firebase Auth로 교환한 다음 기존 저장 병합을 사용한다. 앱에는 OAuth 비밀 키나 서비스 계정 키를 넣지 않는다.

1. Firebase 프로젝트에서 패키지 `com.stubborndonkey.dominomate`를 등록한다. 개발용과 Google Play 앱 서명 인증서의 SHA-1, SHA-256을 등록하고 Google 공급자를 켠다.
2. 프로젝트 설정의 `application/config/google_web_client_id`에 같은 프로젝트의 웹 OAuth 클라이언트 ID를 넣는다. Android용 클라이언트 ID와 다르다. 값이 비어 있으면 로그인 버튼은 숨겨진다.
3. Godot 4.7.2의 Android 빌드 템플릿을 설치한 뒤 프로젝트 루트에서 `python3 tools/android/login/install.py android/build`를 실행한다. 소스와 플러그인 선언, Gradle 의존성을 추가한다. 템플릿을 교체하면 재실행한다.
4. Android Store 프리셋에서 Gradle 빌드와 AAB를 선택하고 Play Console의 최근 업로드보다 높은 versionCode와 새 versionName을 지정한다. 저장소 기본 설정은 Gradle이 꺼져 있고 versionCode가 1이다. 계정 서명 파일과 비밀번호는 로컬에서만 설정한다.
5. 출시 직전 목표 API, arm64, 16KB 메모리 페이지 호환성, 개인정보처리방침, 데이터 보안 양식 및 앱 안팎 계정 삭제 경로를 확인한다.
6. 내부 테스트 트랙에서 게스트 진행 → 로그인 → 다른 기기에서 이어하기, 취소, 네트워크 실패, 로그아웃 후 다른 계정, 탈퇴를 확인한다. 테스트용 Firebase 프로젝트 사용. 게임 테스트 모드에서는 로그인과 통계 전송이 꺼진다.

이 환경에서 Java 의존성 컴파일과 모의 토큰 교환을 검사했다. 실제 Gradle 템플릿, 발급된 고객 ID, Play 서명, 실기기 로그인은 검증 전이다.
