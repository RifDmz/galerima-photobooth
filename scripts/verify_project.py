from pathlib import Path
from PIL import Image

root = Path(__file__).resolve().parents[1]
required = [
    'pubspec.yaml',
    'lib/main.dart',
    'lib/screens/home_screen.dart',
    'lib/screens/capture_screen.dart',
    'lib/screens/settings_screen.dart',
    'lib/services/composer_service.dart',
    'lib/services/ipp_client.dart',
    'lib/services/drive_service.dart',
    'android/app/src/main/AndroidManifest.xml',
    'android/app/src/main/kotlin/com/galerima/photobooth/MainActivity.kt',
    'android/app/src/main/kotlin/com/galerima/photobooth/CanonPtpCamera.kt',
    'assets/images/template_overlay.png',
]
missing = [p for p in required if not (root / p).exists()]
if missing:
    raise SystemExit('Missing: ' + ', '.join(missing))

im = Image.open(root / 'assets/images/template_overlay.png')
assert im.size == (1365, 2048), im.size
assert im.mode == 'RGBA', im.mode
alpha = im.getchannel('A')
assert alpha.getextrema()[0] == 0, 'Template overlay tidak punya area transparan.'

manifest = (root / 'android/app/src/main/AndroidManifest.xml').read_text(encoding='utf-8')
assert 'android.hardware.usb.host' in manifest
assert 'CHANGE_WIFI_MULTICAST_STATE' in manifest

print('Project structure: OK')
print('Template overlay: 1365x2048 RGBA + transparent photo windows: OK')
print('Android USB host + mDNS permissions: OK')
