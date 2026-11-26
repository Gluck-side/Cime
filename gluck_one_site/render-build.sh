#!/usr/bin/env bash
set -euo pipefail

output_dir="${CIME_SITE_OUTPUT:-output/cime-public-site}"
mkdir -p "$output_dir"
cp gluck_one_site/*.html \
  gluck_one_site/robots.txt \
  gluck_one_site/sitemap.xml \
  gluck_one_site/site-config.json \
  gluck_one_site/downloads.json \
  gluck_one_site/styles.css \
  gluck_one_site/site.js \
  gluck_one_site/downloads.js \
  gluck_one_site/_headers \
  "$output_dir/"
cp -R gluck_one_site/assets gluck_one_site/legal "$output_dir/"
cp -R gluck_one_site/releases "$output_dir/"
