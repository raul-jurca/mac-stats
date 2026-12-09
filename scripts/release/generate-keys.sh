#!/bin/zsh
# Creates the Sparkle EdDSA signing key (once per product) and prints the public key.
# The private key stays in the login Keychain; back it up with `generate_keys -x <file>`.
# Put the printed public key in project.yml as SUPublicEDKey, then run `xcodegen generate`.
set -euo pipefail
cd "${0:a:h}/../.."
bin=build/SourcePackages/artifacts/sparkle/Sparkle/bin
if [[ ! -x $bin/generate_keys ]]; then
  echo "Sparkle tools not found; build the app once first (xcodebuild resolves the package)." >&2
  exit 1
fi
"$bin/generate_keys"
