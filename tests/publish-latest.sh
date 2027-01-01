#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-only OR LicenseRef-SolidVNC-Commercial
#
# Test the scripts of publish-latest with a copy of "gh" that has no network.
#
# Usage: publish-latest.sh
set -euo pipefail
source=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export PATH=$source/tests:$PATH STATE=$work/state.json
export GITHUB_REPOSITORY=SolidVNC/test GITHUB_SERVER_URL=https://github.com

# Compare a result with the correct one.
# $1  The name of the test.
# $2  The result.
# $3  The correct result.
expect() {
  if [ "$2" != "$3" ]; then
    printf 'FAILED: %s\n  result:  %s\n  correct: %s\n' "$1" "$2" "$3"
    exit 1
  fi
  echo "passed: $1"
}

# Publish the files for a commit. Show the output only after a failure.
# $1  The commit.
publish() { GITHUB_SHA=$1 "$source/publish-latest/publish.sh" "$work/files" >"$work/log" 2>&1 || { cat "$work/log"; return 1; }; }

# Show the releases and the tags: the tag, the commit, the draft state and the number of files.
state() { jq -c '[[.releases[] | [.tag_name, .target_commitish, .draft, (.assets | length)]], .tags]' "$STATE"; }

# Change the state.
# $1  The jq program.
change() { jq "$1" "$STATE" >"$work/new" && mv "$work/new" "$STATE"; }

mkdir "$work/files"
for name in SolidVNC-0.1.0-Setup.exe solidvnc_0.1.0_amd64.deb solidvnc-0.1.0-1.x86_64.rpm \
    solidvnc-0.1.0-linux-x86_64.tar.gz SolidVNC-0.1.0.dmg other-10.1.0.zip; do
  echo "$name" >"$work/files/$name"
done
"$source/publish-latest/prepare.sh" "$work/files" 0.1.0 >/dev/null
expect 'The names have no version' "$(cd "$work/files" && LC_ALL=C && echo *)" \
  'SHA256SUMS SolidVNC-Setup.exe SolidVNC.dmg other-10.1.0.zip solidvnc-linux-x86_64.tar.gz solidvnc.x86_64.rpm solidvnc_amd64.deb'
(cd "$work/files" && sha256sum --quiet -c SHA256SUMS)

mkdir "$work/empty" "$work/same"
if "$source/publish-latest/prepare.sh" "$work/empty" >/dev/null; then expect 'No packages' success failure; fi
touch "$work/same/a-1.0.zip" "$work/same/a_1.0.zip"
if "$source/publish-latest/prepare.sh" "$work/same" 1.0 >/dev/null; then expect 'Equal names' success failure; fi

echo '{"releases": [{"id": 1, "tag_name": "v0.1.0", "target_commitish": "a", "draft": false, "assets": []}],
  "tags": {"v0.1.0": "a"}, "commits": ["a", "b", "c"], "next": 1}' >"$STATE"
version='["v0.1.0","a",false,0]'
publish a
expect 'The first build' "$(state)" "[[$version,[\"latest\",\"a\",false,7]],{\"v0.1.0\":\"a\",\"latest\":\"a\"}]"
publish b
expect 'A new build' "$(state)" "[[$version,[\"latest\",\"b\",false,7]],{\"v0.1.0\":\"a\",\"latest\":\"b\"}]"
publish a
expect 'An old run' "$(state)" "[[$version,[\"latest\",\"b\",false,7]],{\"v0.1.0\":\"a\",\"latest\":\"b\"}]"

change '.fail_upload = true'
if publish c; then expect 'A failed upload' success failure; fi
expect 'A failed upload keeps the old build' "$(state)" \
  "[[$version,[\"latest\",\"b\",false,7],[\"latest-upload\",\"c\",true,0]],{\"v0.1.0\":\"a\",\"latest\":\"b\"}]"
change 'del(.fail_upload)'
publish c
expect 'The next run removes the draft' "$(state)" \
  "[[$version,[\"latest\",\"c\",false,7]],{\"v0.1.0\":\"a\",\"latest\":\"c\"}]"
publish c
expect 'The same commit again' "$(state)" \
  "[[$version,[\"latest\",\"c\",false,7]],{\"v0.1.0\":\"a\",\"latest\":\"c\"}]"
