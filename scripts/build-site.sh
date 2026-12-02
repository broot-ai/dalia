#!/usr/bin/env bash
# Сборка статического сайта DALIA без Vite (то же, что `npm run build`, но через esbuild).
# Результат: папка site/ — её можно загрузить на Cloudflare Pages как есть.
set -euo pipefail
cd "$(dirname "$0")/.."
ESBUILD=${ESBUILD:-npx esbuild}
node scripts/validate-content.mjs
rm -rf site && mkdir -p site/assets
$ESBUILD src/main.tsx --bundle --jsx=automatic --format=esm --minify --target=es2020 \
  --define:process.env.NODE_ENV='"production"' --define:import.meta.env='{"PROD":true}' \
  --outdir=site/assets --entry-names='app-[hash]' --log-level=error
cp -r public/. site/
JS=$(cd site/assets && ls app-*.js); CSS=$(cd site/assets && ls app-*.css)
sed -e "s#<script type=\"module\" src=\"./src/main.tsx\"></script>#<script type=\"module\" src=\"./assets/$JS\"></script>#" \
    -e "s#</head>#<link rel=\"stylesheet\" href=\"./assets/$CSS\" />\n  </head>#" index.html > site/index.html
grep -q "assets/$JS" site/index.html
echo "Готово: site/ ($(du -sh site | cut -f1))"
