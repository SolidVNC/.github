#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-only OR LicenseRef-SolidVNC-Commercial
#
# Replace the release "latest" with new files. The old files stay available
# until the upload of all new files is complete.
#
# Usage: publish.sh DIRECTORY
#   DIRECTORY  The directory with the files.
#
# Environment: GH_TOKEN, and the variables of GitHub Actions
# GITHUB_REPOSITORY, GITHUB_SHA and GITHUB_SERVER_URL.
set -euo pipefail

directory=$1
tag=latest
draft_tag=latest-upload  # No tag gets this name. It is only for the draft.
api=repos/$GITHUB_REPOSITORY
page=$GITHUB_SERVER_URL/$GITHUB_REPOSITORY

# Show the commit of the tag, or nothing if there is no tag.
published_commit() {
  gh api "$api/git/matching-refs/tags/$tag" --jq ".[] | select(.ref == \"refs/tags/$tag\") | .object.sha"
}

# Delete all releases with a tag name. Drafts are included.
# $1  The tag name.
delete_releases() {
  local id
  for id in $(gh api "$api/releases?per_page=100" --jq ".[] | select(.tag_name == \"$1\") | .id"); do
    gh api -X DELETE "$api/releases/$id"
  done
}

# Show the text of the release.
# $1  The commit of the previous build, or nothing.
describe() {
  echo "GitHub made these files automatically from commit $GITHUB_SHA, after all tests passed."
  echo "They change after each merge, and they are not a finished release."
  echo
  echo "Windows and macOS can show a warning, because the files have no signature yet."
  if [ -n "$1" ] && [ "$1" != "$GITHUB_SHA" ]; then
    echo
    echo "[Changes since the previous build]($page/compare/$1...$GITHUB_SHA)"
  fi
}

previous=$(published_commit)
if [ -n "$previous" ]; then
  # A second start of an old run must not replace a newer build.
  state=$(gh api "$api/compare/$previous...$GITHUB_SHA" --jq .status)
  if [ "$state" != ahead ] && [ "$state" != identical ]; then
    echo "::notice::The release has a newer build ($previous). This run does not replace it."
    exit 0
  fi
fi

delete_releases "$draft_tag"  # A run that stopped can leave a draft.
id=$(gh api "$api/releases" -f tag_name="$draft_tag" -f target_commitish="$GITHUB_SHA" -f name='Latest build' \
  -f body="$(describe "$previous")" -F draft=true -F prerelease=true --jq .id)
for file in "$directory"/*; do
  echo "Upload ${file##*/}"
  gh api "https://uploads.github.com/$api/releases/$id/assets?name=${file##*/}" \
    -H 'Content-Type: application/octet-stream' --input "$file" --silent
done

# The links do not work between these steps, which need approximately one second.
delete_releases "$tag"
if [ -n "$previous" ]; then gh api -X DELETE "$api/git/refs/tags/$tag"; fi
gh api -X PATCH "$api/releases/$id" -f tag_name="$tag" -f target_commitish="$GITHUB_SHA" \
  -F draft=false -F prerelease=true --jq .html_url
