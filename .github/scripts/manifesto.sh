#!/usr/bin/env bash
# O latest.json que o app lê no cota: versão, link do APK, sha256 e notas.
set -euo pipefail

build=$1 nome=$2 apk=$3 sha=$4 tag=$5 notas=${6:-}
[[ $build =~ ^[0-9]+$ ]] || { echo "::error::build inválido: $build" >&2; exit 1; }
[[ $sha =~ ^[0-9a-f]{64}$ ]] || { echo "::error::sha256 inválido" >&2; exit 1; }
texto=""
[ -n "$notas" ] && texto=$(sed '1{/^# /d;}' "$notas" | sed '/./,$!d')
jq -n \
  --argjson versionCode "$((2000 + build))" \
  --arg versionName "$nome" \
  --arg url "https://github.com/thalissonbarbosas/cota/releases/download/$tag/$apk" \
  --arg sha256 "$sha" \
  --arg notas "$texto" \
  --arg publicadoEm "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  '{versionCode: $versionCode, versionName: $versionName, url: $url, sha256: $sha256, notas: $notas, publicadoEm: $publicadoEm}'
