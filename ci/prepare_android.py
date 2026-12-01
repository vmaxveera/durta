"""Fills in the Android project that `flutter create` made, the way each app's README describes:
permissions, the app name (kAppName in lib/brand.dart), minimum Android 6.0 (or what Flutter needs), release signing from
android/key.properties, Razorpay shrinking rules, launcher icons and the launch screen.
Safe to run again on a project it has prepared before.
Run from inside the app folder:  python3 ../ci/prepare_android.py rider|driver"""
import os
import re
import shutil
import sys

APP = sys.argv[1]
HERE = os.path.dirname(os.path.abspath(__file__))

SETTINGS = {
    'rider': {
        'permissions': ['INTERNET', 'ACCESS_FINE_LOCATION', 'ACCESS_COARSE_LOCATION'],
        'queries': [('android.intent.action.DIAL', 'tel'), ('android.intent.action.VIEW', 'https'),
                    ('android.intent.action.SENDTO', 'mailto'), ('android.intent.action.SENDTO', 'sms')],
    },
    'driver': {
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


# Release signing (see README): android/key.properties names the keystore and its passwords.
SIGN_LOAD_KTS = """// Release signing: your own upload key when android/key.properties exists (see the README),
// otherwise the debug key so `flutter build apk --release` still works.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties().apply {
    if (keystorePropertiesFile.exists()) keystorePropertiesFile.inputStream().use { load(it) }
}

"""
SIGN_CONFIG_KTS = """    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }
"""
SIGN_USE_KTS = ('signingConfig = if (keystorePropertiesFile.exists()) signingConfigs.getByName("release") '
                'else signingConfigs.getByName("debug")')
SIGN_LOAD_GROOVY = """// Release signing: your own upload key when android/key.properties exists (see the README),
// otherwise the debug key so `flutter build apk --release` still works.
def keystorePropertiesFile = rootProject.file("key.properties")
def keystoreProperties = new Properties()
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.withInputStream { keystoreProperties.load(it) }
}

"""
SIGN_CONFIG_GROOVY = """    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            release {
                keyAlias keystoreProperties['keyAlias']
                keyPassword keystoreProperties['keyPassword']
                storeFile file(keystoreProperties['storeFile'])
                storePassword keystoreProperties['storePassword']
            }
        }
    }
"""
SIGN_USE_GROOVY = 'signingConfig keystorePropertiesFile.exists() ? signingConfigs.release : signingConfigs.debug'


def fail(msg):
    print('prepare_android: ' + msg)
    sys.exit(1)


# ---- the app's name on the phone: kAppName in lib/brand.dart
m = re.search(r"const String kAppName = '([^']+)';", open('lib/brand.dart', encoding='utf-8').read())
if not m:
    fail('no kAppName in lib/brand.dart')
SETTINGS['label'] = m.group(1)

# ---- AndroidManifest.xml
man_path = 'android/app/src/main/AndroidManifest.xml'
man = open(man_path, encoding='utf-8').read()
perms = ''.join(f'    <uses-permission android:name="android.permission.{p}"/>\n'
                for p in SETTINGS['permissions'] if f'android.permission.{p}"' not in man)
intents = [f'        <intent>\n            <action android:name="{a}"/>\n            <data android:scheme="{s}"/>\n        </intent>\n'
           for a, s in SETTINGS['queries']]
intents = ''.join(i for i in intents if i not in man)
m = re.search(r'<application\b', man)
if not m:
    fail('no <application> in the manifest')
man = man[:m.start()] + perms.lstrip() + '    ' + man[m.start():] if perms else man
if intents and '<queries>' in man:
    man = man.replace('<queries>', '<queries>\n' + intents.rstrip('\n'), 1)
elif intents:
    man = man.replace('</manifest>', '    <queries>\n' + intents + '    </queries>\n</manifest>', 1)
man, n = re.subn(r'(<application\b[^>]*?android:label=")[^"]*(")', r'\g<1>' + SETTINGS['label'] + r'\g<2>', man, count=1)
if n != 1:
    fail('could not set the app name')
open(man_path, 'w', encoding='utf-8').write(man)

# ---- minimum Android version 6.0 (API 23) or what Flutter needs, whichever is higher
for gradle in ('android/app/build.gradle.kts', 'android/app/build.gradle'):
    if os.path.exists(gradle):
        g = open(gradle, encoding='utf-8').read()
        if '(23, flutter.minSdkVersion)' in g:
            break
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
// CI: release lint is not needed to build the APK and crashes on some plugins.
subprojects {
    tasks.configureEach {
        if (name.startsWith("lintVital")) enabled = false
    }
}
"""
LINT_GROOVY = """
// CI: release lint is not needed to build the APK and crashes on some plugins.
subprojects {
    tasks.configureEach { t ->
        if (t.name.startsWith("lintVital")) t.enabled = false
    }
}
"""
for root_gradle, block in (('android/build.gradle.kts', LINT_KTS), ('android/build.gradle', LINT_GROOVY)):
    if os.path.exists(root_gradle):
        if 'lintVital' not in open(root_gradle, encoding='utf-8').read():
            open(root_gradle, 'a', encoding='utf-8').write(block)
        break
else:
    fail('no root build.gradle found')
app_gradle = gradle
g = open(app_gradle, encoding='utf-8').read()
lint_block = ('    lint {\n        checkReleaseBuilds = false\n    }\n' if app_gradle.endswith('.kts')
              else '    lint {\n        checkReleaseBuilds false\n    }\n')
if 'checkReleaseBuilds' not in g:
    g, n = re.subn(r'^android\s*\{\n', lambda m: m.group(0) + lint_block, g, count=1, flags=re.M)
    if n != 1:
        fail('could not switch off release lint in ' + app_gradle)

# ---- release signing: your own key when android/key.properties exists, else the debug key
if 'key.properties' not in g:
    kts = app_gradle.endswith('.kts')
    load = SIGN_LOAD_KTS if kts else SIGN_LOAD_GROOVY
    configs = SIGN_CONFIG_KTS if kts else SIGN_CONFIG_GROOVY
    use_old = 'signingConfig = signingConfigs.getByName("debug")' if kts else 'signingConfig signingConfigs.debug'
    use_new = (SIGN_USE_KTS if kts else SIGN_USE_GROOVY)
    m = re.search(r'^android\s*\{\n', g, flags=re.M)
    if use_old in g and m:
        g = g[:m.start()] + load + g[m.start():m.end()] + configs + g[m.end():]
        g = g.replace(use_old, use_new, 1)
        # Kotlin build scripts need the import at the very top ("java." alone means the java extension there)
        if kts and 'import java.util.Properties' not in g:
            g = 'import java.util.Properties\n\n' + g
        # flutter create's note about signing with the debug key no longer applies
        g = re.sub(r'^[ \t]*// TODO: Add your own signing config for the release build\.\n', '', g, flags=re.M)
        g = re.sub(r'^([ \t]*)// Signing with the debug keys for now,[^\n]*\n([ \t]*// so `flutter run --release` works\.\n)?',
                   r'\1// android/key.properties present: your upload key; otherwise the debug key\n', g, flags=re.M)
    else:
        print('prepare_android: WARNING - release signing left as flutter create made it (debug key only)')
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
print(open(app_gradle, encoding='utf-8').read())
print('prepare_android: done for the ' + APP + ' app')
