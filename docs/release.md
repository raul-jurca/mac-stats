# Releasing (phase 8)

Direct distribution: Developer ID signing, notarization, a DMG, and Sparkle updates.

## Once per product

1. **Team and identifiers.** In project.yml, set `DEVELOPMENT_TEAM` and replace the
   `com.example.macstats` bundle ids and App Group with the real ones.
2. **Developer ID certificate.** Create a "Developer ID Application" certificate for the team
   (Xcode › Settings › Accounts › Manage Certificates) so it sits in the login Keychain.
3. **Notarization credentials.** Store an app-specific password or API key once:
   `xcrun notarytool store-credentials macstats --team-id <TEAM_ID> --apple-id <id>`.
4. **Sparkle key.** Build once (so the package is resolved), then run
   `scripts/release/generate-keys.sh`. It prints the public key. Put it in project.yml as
   `SUPublicEDKey`. The private key stays in the Keychain: export a backup with
   `build/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_keys -x sparkle-private-key`
   and keep it somewhere safe, offline. Losing it means existing installs can no longer update.
5. **Download host.** Set `SUFeedURL` in project.yml to the https address the appcast will be
   served from (for example `https://<host>/macstats/appcast.xml`).

Until steps 4 and 5 are done, builds run without the updater and hide "Check for Updates…".
`UpdateConfiguration` decides this.

## Each release

```sh
TEAM_ID=<TEAM_ID> NOTARY_PROFILE=macstats scripts/release/release.sh 0.2.0
```

The script:

1. refuses to run with uncommitted changes or with the placeholder key or feed;
2. archives the Release build with the version you give and the commit count as build
   number (Sparkle compares the build number);
3. exports it signed with Developer ID and verifies the signature;
4. builds `release/0.2.0/MacStats-0.2.0.dmg` (the app and an Applications link) and signs it;
5. notarizes and staples the DMG, then checks it with `spctl` (Gatekeeper);
6. copies the DMG to `release/feed/` and runs Sparkle's `generate_appcast`, which signs every
   DMG there with the EdDSA key and rewrites `appcast.xml`.

Upload `release/feed/appcast.xml` and the new DMG to the download host, and update the
link on the download page (`site/index.html`). Keep earlier DMGs in `release/feed/`, so
`generate_appcast` can produce delta updates.

`DRY_RUN=1 scripts/release/release.sh 0.1.0` runs the packaging steps with ad-hoc signing and
skips notarization and the appcast. Use it to check the script on a machine without the
certificates.

## Checking a release ("done when" for phase 8)

On a Mac that never had the app:

1. Download the DMG from the page, open it, and drag the app to Applications.
2. Open it. Gatekeeper must not warn beyond the usual "downloaded from the internet" prompt.
3. Publish a newer version, then use "Check for Updates…" in the menu bar panel. The update
   must download, install, and relaunch.

None of this has been run yet. It needs the team's certificates and a download host.
