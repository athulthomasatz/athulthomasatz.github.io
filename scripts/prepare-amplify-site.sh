#!/usr/bin/env bash
set -euo pipefail

# This is the gh-pages commit approved for the initial AWS deployment.
published_commit=46b7a9bafafb28dcada5480321baff6067a3ebe0
repository_archive=https://codeload.github.com/athulthomasatz/athulthomasatz.github.io/tar.gz
output_directory=dist/amplify-site

mkdir -p dist
staging_directory=$(mktemp -d dist/.amplify-site.XXXXXX)
trap 'rm -rf -- "$staging_directory"' EXIT

curl --fail --silent --show-error --location --retry 3 "$repository_archive/$published_commit" |
  tar --extract --gzip --strip-components 1 --directory "$staging_directory"

rm -- "$staging_directory/.gitignore"
test -s "$staging_directory/index.html"

rm -rf -- "$output_directory"
mv -- "$staging_directory" "$output_directory"
