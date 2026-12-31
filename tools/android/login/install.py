"""Install the native bridge in an existing Godot Android Gradle build template."""
from pathlib import Path
import argparse
import shutil
import xml.etree.ElementTree as ET

PLUGIN = "com.stubborndonkey.dominomate.login.MateLogin"
KEY = "org.godotengine.plugin.v2.MateLogin"
DEPS = """
// MateLogin
dependencies {
    implementation 'androidx.credentials:credentials:1.6.0'
    implementation 'androidx.credentials:credentials-play-services-auth:1.6.0'
    implementation 'com.google.android.libraries.identity.googleid:googleid:1.2.1'
}
"""

def install(root):
    main = root/'src'/'main'          # Godot 4.7 template layout
    manifest, gradle = main/'AndroidManifest.xml', root/'build.gradle'
    text = manifest.read_text()
    build = gradle.read_text()
    if '</application>' not in text or 'android:name' not in text:
        raise ValueError("Check the template AndroidManifest.xml")
    if KEY not in text:
        entry = f'<meta-data android:name="{KEY}" android:value="{PLUGIN}" />'
        text = text.replace('</application>',entry+'\n    </application>',1)
    ET.fromstring(text)
    if '// MateLogin' not in build:
        build += DEPS
    dest = main/'java'/Path(*PLUGIN.split('.')[:-1])
    dest.mkdir(parents=True,exist_ok=True)
    shutil.copyfile(Path(__file__).with_name('MateLogin.java'),dest/'MateLogin.java')
    manifest.write_text(text)
    gradle.write_text(build)

if __name__ == '__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('root',type=Path,nargs='?',default=Path('android/build'))
    install(parser.parse_args().root)
