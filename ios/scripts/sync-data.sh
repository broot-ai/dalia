#!/bin/sh
# Копирует учебные данные веб-версии в приложение iOS (один источник правды — src/data и public/data).
set -e
cd "$(dirname "$0")/../.."
for f in alphabet grammar lessons makharij pronunciation-videos quran quranic-vocabulary reading-rules reciters sources sura-names-ru tajweed vocabulary vowels; do
  cp "src/data/$f.json" "ios/Dalia/Resources/Data/$f.json"
done
cp public/data/quran-text.json ios/Dalia/Resources/Data/quran-text.json
echo "data synced"
