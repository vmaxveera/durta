"""Fills in the Android project that `flutter create` made, the way each app's README describes.
Run from inside the app folder:  python3 ../ci/prepare_android.py rider|driver"""
import os
import re
import shutil
import sys

APP = sys.argv[1]
HERE = os.path.dirname(os.path.abspath(__file__))

SETTINGS = {
    'rider': {
        'label': 'VYBE Cabs',
        'permissions': ['INTERNET', 'ACCESS_FINE_LOCATION', 'ACCESS_COARSE_LOCATION'],
        'queries': [('android.intent.action.DIAL', 'tel'), ('android.intent.action.VIEW', 'https'),
                    ('android.intent.action.SENDTO', 'mailto'), ('android.intent.action.SENDTO', 'sms')],
    },
    'driver': {
        'label': 'VYBE Cabs Driver',
        'permissions': ['INTERNET', 'ACCESS_FINE_LOCATION', 'ACCESS_COARSE_LOCATION', 'FOREGROUND_SERVICE',
                        'FOREGROUND_SERVICE_LOCATION', 'POST_NOTIFICATIONS', 'WAKE_LOCK'],
        'queries': [('android.intent.action.DIAL', 'tel'), ('android.intent.action.VIEW', 'https')],
    },
}[APP]

# Razorpay needs these in release builds (code shrinking)
PROGUARD = """-keepattributes *Annotation*
-dontwarn com.razorpay.**
-keep class com.razorpay.** {*;}
-optimizations !method/inlining/
-keepclasseswithmembers class * {
  public void onPayment*(...);
}
"""


def fail(msg):
    print('prepare_android: ' + msg)
    sys.exit(1)


# ---- AndroidManifest.xml
man_path = 'android/app/src/main/AndroidManifest.xml'
man = open(man_path, encoding='utf-8').read()
perms = ''.join(f'    <uses-permission android:name="android.permission.{p}"/>\n'
                for p in SETTINGS['permissions'] if f'android.permission.{p}"' not in man)
intents = ''.join(f'        <intent>\n            <action android:name="{a}"/>\n            <data android:scheme="{s}"/>\n        </intent>\n'
                  for a, s in SETTINGS['queries'])
m = re.search(r'<application\b', man)
if not m:
    fail('no <application> in the manifest')
man = man[:m.start()] + perms.lstrip() + '    ' + man[m.start():] if perms else man
if '<queries>' in man:
    man = man.replace('<queries>', '<queries>\n' + intents.rstrip('\n'), 1)
else:
    man = man.replace('</manifest>', '    <queries>\n' + intents + '    </queries>\n</manifest>', 1)
man, n = re.subn(r'(<application\b[^>]*?android:label=")[^"]*(")', r'\g<1>' + SETTINGS['label'] + r'\g<2>', man, count=1)
if n != 1:
    fail('could not set the app name')
open(man_path, 'w', encoding='utf-8').write(man)

# ---- minimum Android version 6.0 (API 23) or what Flutter needs, whichever is higher
for gradle in ('android/app/build.gradle.kts', 'android/app/build.gradle'):
    if os.path.exists(gradle):
        g = open(gradle, encoding='utf-8').read()
        if gradle.endswith('.kts'):
            g, n = re.subn(r'minSdk\s*=\s*flutter\.minSdkVersion', 'minSdk = maxOf(23, flutter.minSdkVersion)', g)
        else:
            g, n = re.subn(r'minSdkVersion\s+flutter\.minSdkVersion', 'minSdkVersion Math.max(23, flutter.minSdkVersion)', g)
        if n != 1:
            fail('could not set minSdk in ' + gradle)
        open(gradle, 'w', encoding='utf-8').write(g)
        break
else:
    fail('no app build.gradle found')

# ---- skip Android lint's release check: it is not needed to build the APK, and its analyzer
#      crashes on some plugins (firebase_core, image_picker_android) with newer Kotlin toolchains
LINT_KTS = """
// VYBE Cabs CI: release lint is not needed to build the APK and crashes on some plugins.
subprojects {
    tasks.configureEach {
        if (name.startsWith("lintVital")) enabled = false
    }
}
"""
LINT_GROOVY = """
// VYBE Cabs CI: release lint is not needed to build the APK and crashes on some plugins.
subprojects {
    tasks.configureEach { t ->
        if (t.name.startsWith("lintVital")) t.enabled = false
    }
}
"""
for root_gradle, block in (('android/build.gradle.kts', LINT_KTS), ('android/build.gradle', LINT_GROOVY)):
    if os.path.exists(root_gradle):
        open(root_gradle, 'a', encoding='utf-8').write(block)
        break
else:
    fail('no root build.gradle found')
app_gradle = gradle
g = open(app_gradle, encoding='utf-8').read()
lint_block = ('    lint {\n        checkReleaseBuilds = false\n    }\n' if app_gradle.endswith('.kts')
              else '    lint {\n        checkReleaseBuilds false\n    }\n')
g, n = re.subn(r'^android\s*\{\n', lambda m: m.group(0) + lint_block, g, count=1, flags=re.M)
if n != 1:
    fail('could not switch off release lint in ' + app_gradle)
open(app_gradle, 'w', encoding='utf-8').write(g)

# ---- leave memory for the build on small CI machines
props = 'android/gradle.properties'
if os.path.exists(props):
    t = open(props, encoding='utf-8').read()
    open(props, 'w', encoding='utf-8').write(re.sub(r'-Xmx\d+[gGmM]', '-Xmx4G', t))

# ---- shrinking rules, launcher icons
open('android/app/proguard-rules.pro', 'w').write(PROGUARD)
src = os.path.join(HERE, 'icons', APP, 'res')
dst = 'android/app/src/main/res'
for root, dirs, files in os.walk(src):
    rel = os.path.relpath(root, src)
    os.makedirs(os.path.join(dst, rel), exist_ok=True)
    for f in files:
        shutil.copyfile(os.path.join(root, f), os.path.join(dst, rel, f))

print(open(man_path, encoding='utf-8').read())
print('prepare_android: done for the ' + APP + ' app')
