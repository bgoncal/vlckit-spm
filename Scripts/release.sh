#!/bin/bash
# Publishes the xcframework in $VLCKIT_WORK/out as a release of this package.
#
#     Scripts/release.sh <version>
#
# The version says what the binary is (see "Versions" in README.md):
#     3.7.400   VideoLAN's 3.7.4, unchanged
#     3.7.401   VideoLAN's 3.7.4 plus the patches in patches/, first build
#
# Order matters: the zip is uploaded first, then Package.swift is pointed at it, committed and
# tagged, so a tag never names a file that is not there. It refuses to run with other changes
# in the tree, and never replaces a release that already exists.

. "$(dirname "$0")/common.sh"

version=${1:-}
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "usage: Scripts/release.sh <version>, like 3.7.400"

zip=$WORK/out/$ARTIFACT.zip
[ -f "$zip" ] || die "nothing to release: $zip is missing. Run package-official.sh or build-from-source.sh first."
checksum=$(cat "$WORK/out/checksum.txt")

cd "$REPO"
[ -z "$(git status --porcelain)" ] || die "commit or discard the changes in the tree first"
if git rev-parse -q --verify "refs/tags/$version" >/dev/null; then die "tag $version already exists"; fi
slug=$(gh repo view --json nameWithOwner --jq .nameWithOwner)
if gh release view "$version" >/dev/null 2>&1; then die "release $version already exists on $slug"; fi

say "Uploading $ARTIFACT.zip to $slug, release $version"
# A draft, so nothing can resolve the package until Package.swift and the tag are in place.
gh release create "$version" "$zip" --draft --title "$version" \
    --notes "VLCKit $VLCKIT_VERSION. Binaries and their SHA-256: manifests/$version.txt. What changed: CHANGELOG.md."

url="https://github.com/$slug/releases/download/$version/$ARTIFACT.zip"
python3 - "$url" "$checksum" <<'PY'
import re, sys
from pathlib import Path
url, checksum = sys.argv[1:]
path = Path("Package.swift")
text = path.read_text()
text, a = re.subn(r'(?m)^let binaryURL = ".*"$', f'let binaryURL = "{url}"', text)
text, b = re.subn(r'(?m)^let binaryChecksum = ".*"$', f'let binaryChecksum = "{checksum}"', text)
if (a, b) != (1, 1):
    sys.exit("Package.swift no longer has the binaryURL / binaryChecksum lines")
path.write_text(text)
PY
cp "$WORK/out/manifest.txt" "manifests/$version.txt"

git add Package.swift "manifests/$version.txt"
git commit -q -m "Release $version (VLCKit $VLCKIT_VERSION)"
git tag -a "$version" -m "$version"
git push origin HEAD "refs/tags/$version"
gh release edit "$version" --draft=false --tag "$version"

say "Released $version"
echo "Pin it in an app with: exact $version"
