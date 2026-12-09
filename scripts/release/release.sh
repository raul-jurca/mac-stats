#!/bin/zsh
# Builds a release: Developer ID signing, notarization, a DMG, and the Sparkle appcast.
#
#   TEAM_ID=ABCDE12345 NOTARY_PROFILE=macstats scripts/release/release.sh 0.2.0 [build-number]
#
# Prerequisites (docs/release.md):
#   - a "Developer ID Application" certificate for TEAM_ID in the login Keychain;
#   - `xcrun notarytool store-credentials <NOTARY_PROFILE>` done once;
#   - the Sparkle key from scripts/release/generate-keys.sh, with its public half and the real
#     feed URL in project.yml (SUPublicEDKey, SUFeedURL).
#
# DRY_RUN=1 skips signing with Developer ID, notarization and the appcast (ad-hoc signed, for
# checking the packaging steps on a machine without the certificates).
set -euo pipefail
cd "${0:a:h}/../.."

version=${1:?usage: release.sh <version> [build-number]}
build=${2:-$(git rev-list --count HEAD)}
dry=${DRY_RUN:-0}
out=release/$version
bin=build/SourcePackages/artifacts/sparkle/Sparkle/bin
app_name="Mac Stats"

fail() { echo "release: $*" >&2; exit 1; }

[[ -z $(git status --porcelain) ]] || [[ $dry == 1 ]] || fail "the working tree has uncommitted changes"
if [[ $dry != 1 ]]; then
  : ${TEAM_ID:?set TEAM_ID to the Developer ID team} ${NOTARY_PROFILE:?set NOTARY_PROFILE (notarytool keychain profile)}
  grep -q "REPLACE_WITH_SPARKLE_PUBLIC_ED_KEY" project.yml && fail "SUPublicEDKey in project.yml is still the placeholder"
  grep -q "SUFeedURL: https://example.com" project.yml && fail "SUFeedURL in project.yml is still the example host"
fi

rm -rf "$out" && mkdir -p "$out"
xcodegen generate >/dev/null

echo "== Archive $version ($build)"
# Ad-hoc builds cannot use the hardened runtime: library validation then refuses the embedded
# Sparkle framework. The runtime is only required for notarization.
signing=(CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual ENABLE_HARDENED_RUNTIME=NO)
[[ $dry == 1 ]] || signing=(DEVELOPMENT_TEAM=$TEAM_ID CODE_SIGN_STYLE=Automatic -allowProvisioningUpdates)
xcodebuild -project MacStats.xcodeproj -scheme MonitorApp -configuration Release \
  -destination generic/platform=macOS -derivedDataPath build -archivePath "$out/MacStats.xcarchive" \
  MARKETING_VERSION=$version CURRENT_PROJECT_VERSION=$build "${signing[@]}" \
  archive > "$out/archive.log" || fail "archive failed, see $out/archive.log"

echo "== Export"
if [[ $dry == 1 ]]; then
  mkdir -p "$out/export" && cp -R "$out/MacStats.xcarchive/Products/Applications/$app_name.app" "$out/export/"
else
  xcodebuild -exportArchive -archivePath "$out/MacStats.xcarchive" -exportPath "$out/export" \
    -exportOptionsPlist scripts/release/ExportOptions.plist > "$out/export.log" \
    || fail "export failed, see $out/export.log"
fi
app="$out/export/$app_name.app"
codesign --verify --deep --strict "$app" || fail "the exported app does not verify"

echo "== DMG"
dmg="$out/MacStats-$version.dmg"
stage="$out/dmg" && mkdir -p "$stage" && cp -R "$app" "$stage/" && ln -s /Applications "$stage/Applications"
hdiutil create -quiet -volname "$app_name $version" -srcfolder "$stage" -fs APFS -format ULFO "$dmg"
rm -rf "$stage"
[[ $dry == 1 ]] || codesign --sign "Developer ID Application" --timestamp "$dmg"

if [[ $dry == 1 ]]; then
  echo "== Dry run: skipped notarization and the appcast. Output: $dmg"
  exit 0
fi

echo "== Notarize"
xcrun notarytool submit "$dmg" --keychain-profile "$NOTARY_PROFILE" --wait | tee "$out/notary.log"
grep -q "status: Accepted" "$out/notary.log" || fail "notarization was not accepted, see $out/notary.log"
xcrun stapler staple "$dmg"
spctl --assess --type open --context context:primary-signature -v "$dmg" || fail "Gatekeeper rejects the DMG"

echo "== Appcast"
# generate_appcast signs each archive with the EdDSA key from the Keychain and (re)writes
# appcast.xml for every DMG in the folder; keep earlier releases there for delta updates.
feeds=release/feed && mkdir -p "$feeds" && cp "$dmg" "$feeds/"
"$bin/generate_appcast" "$feeds"
echo "Done. Upload $feeds/appcast.xml and $feeds/MacStats-$version.dmg to the download host."
