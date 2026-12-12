#!/usr/bin/env bash
# Generates the Android host project and applies CamLink's native configuration.
# Run once from the repository root:   bash tool/bootstrap_android.sh
set -euo pipefail

flutter create . --platforms=android --org com.camlink --project-name camlink --no-overwrite

# The default counter test references a MyApp that does not exist here.
rm -f test/widget_test.dart

MANIFEST=android/app/src/main/AndroidManifest.xml
KOTLIN_DIR=android/app/src/main/kotlin/com/camlink/camlink
RES_DIR=android/app/src/main/res
mkdir -p "$KOTLIN_DIR"
cp android_overrides/AndroidManifest.xml "$MANIFEST"
cp android_overrides/MainActivity.kt "$KOTLIN_DIR/MainActivity.kt"

# Launch theme, splash background and adaptive icon (Android 12+ system splash).
cp -R android_overrides/res/. "$RES_DIR/"

# WebRTC + foreground service need minSdk 24.
for f in android/app/build.gradle.kts android/app/build.gradle; do
  if [ -f "$f" ]; then
    sed -i -E 's/minSdk(Version)?[[:space:]]*=[[:space:]]*flutter\.minSdkVersion/minSdk = 24/' "$f"
    sed -i -E 's/minSdkVersion[[:space:]]+flutter\.minSdkVersion/minSdkVersion 24/' "$f"
  fi
done

# Align every plugin's compileSdk with the app (see the script for why).
cp android_overrides/compile_sdk.gradle android/compile_sdk.gradle
if [ -f android/build.gradle.kts ]; then
  printf '\napply(from = "compile_sdk.gradle")\n' >> android/build.gradle.kts
else
  printf '\napply from: "compile_sdk.gradle"\n' >> android/build.gradle
fi

echo "Android project ready. Next: flutter pub get && flutter run"
