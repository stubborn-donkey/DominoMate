#!/bin/bash
# 구글 로그인이 든 APK/AAB 만들기 준비. 로그인 부품은 자바 코드라서, 완성된 고도 틀에 끼울 수 없고
# 고도의 '안드로이드 원본 틀'에 넣어 Gradle(안드로이드 앱 조립 도구)로 새로 조립해야 함.
#  필요한 것: 자바 17 이상, 안드로이드 SDK(ANDROID_HOME, platforms;android-36 build-tools;36.1.0 platform-tools. NDK는 없어도 됨),
#            고도 내보내기 틀 4.7.2 (export_templates/4.7.2.stable/android_source.zip)
#  하는 일: android/build 에 원본 틀 풀기 → GoogleLogin.java 와 구글 라이브러리 두 줄 넣기
#  그다음: godot --headless --export-release "Android" build/DominoMate.apk
set -e
D=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$D/../.." && pwd)
VERSION=4.7.2.stable
T=${GODOT_TEMPLATES:-$HOME/.local/share/godot/export_templates/$VERSION}
rm -rf "$ROOT/android/build"
mkdir -p "$ROOT/android/build"
unzip -q "$T/android_source.zip" -d "$ROOT/android/build"
chmod +x "$ROOT/android/build/gradlew"
echo -n "$VERSION" > "$ROOT/android/.build_version"
touch "$ROOT/android/build/.gdignore"
mkdir -p "$ROOT/android/build/src/main/java/com/stubborndonkey/dominomate"
cp "$D/login/GoogleLogin.java" "$ROOT/android/build/src/main/java/com/stubborndonkey/dominomate/"
cat >> "$ROOT/android/build/build.gradle" <<'G'

// 구글 로그인 (tools/android/setup_gradle.sh 가 넣음)
dependencies {
    implementation "androidx.credentials:credentials:1.6.0"
    implementation "androidx.credentials:credentials-play-services-auth:1.6.0"
    implementation "com.google.android.libraries.identity.googleid:googleid:1.2.1"
}
G
