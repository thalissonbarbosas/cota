#!/usr/bin/env bash
# alpha-<N> vira build N e versão 0.N.0-alpha; beta-<N>, build 1000+N e versão 1.0.0-beta.N; notas em docs/notas/<tag>.md; sem tag, um build de teste.
set -euo pipefail

tag=${1:-}
if [ -z "$tag" ]; then
  echo "build=0"
  echo "nome=0.0.0-dev"
  echo "titulo=Cota (teste)"
  exit 0
fi
if [[ $tag =~ ^alpha-([1-9][0-9]{0,2})$ ]]; then
  n=${BASH_REMATCH[1]}
  echo "build=$n"
  echo "nome=0.$n.0-alpha"
  echo "titulo=Cota alpha $n"
elif [[ $tag =~ ^beta-([1-9][0-9]{0,2})$ ]]; then
  n=${BASH_REMATCH[1]}
  echo "build=$((1000 + n))"
  echo "nome=1.0.0-beta.$n"
  echo "titulo=Cota beta $n"
else
  echo "::error::Tag $tag fora do formato alpha-<N> ou beta-<N> (1 a 999)" >&2
  exit 1
fi
notas="docs/notas/$tag.md"
[ -s "$notas" ] || { echo "::error::Faltam as notas da versão em $notas" >&2; exit 1; }
echo "notas=$notas"
