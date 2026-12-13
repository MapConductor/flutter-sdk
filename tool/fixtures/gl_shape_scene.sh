#!/bin/sh
set -eu
cd "$(dirname "$0")"
core=../../../android-sdk/android-sdk-core/src/main/java/com/mapconductor/core
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
compiler="${KOTLIN_HOME:-/Applications/Android Studio.app/Contents/plugins/Kotlin/kotlinc}/bin/kotlinc"
"$compiler" -opt-in=com.mapconductor.core.InternalMapConductorApi "$core/InternalMapConductorApi.kt" "$core/shapetile/GlShapeScene.kt" GlShapeSceneFixture.kt -include-runtime -d "$tmp/scene.jar"
java -jar "$tmp/scene.jar" > "$tmp/scene.json"
cp "$tmp/scene.json" ../../flatter-sdk-core/test/shapetile/gl_shape_scene.json
