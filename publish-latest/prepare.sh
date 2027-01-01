#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-only OR LicenseRef-SolidVNC-Commercial
#
# Remove the version from the file names, and write the checksums.
#
# Usage: prepare.sh DIRECTORY [VERSION]
#   DIRECTORY  The directory with the packages.
#   VERSION    The version in the names, for example 0.1.0.
set -euo pipefail
shopt -s nullglob

# Show a file name without the version. An RPM file also has a release number.
# $1  The name.
# $2  The version.
stable_name() {
  local version=${2//./\\.}
  sed -E "s/[-_]$version-[0-9]+\./\./; s/[-_]$version//" <<<"$1"
}

cd "$1"
version=${2:-}
files=(*)
if [ ${#files[@]} -eq 0 ]; then
  echo "::error::There are no packages."
  exit 1
fi
if [ -n "$version" ]; then
  for file in "${files[@]}"; do
    name=$(stable_name "$file" "$version")
    [ "$name" != "$file" ] || continue
    if [ -e "$name" ]; then
      echo "::error::Two packages have the name $name."
      exit 1
    fi
    mv "$file" "$name"
  done
fi
sha256sum -- * >../SHA256SUMS
mv ../SHA256SUMS .
cat SHA256SUMS
