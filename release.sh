#!/usr/bin/env bash
# Lança uma versão nova do Nexa Files.
#   bash release.sh           1.10.0 -> 1.11.0
#   bash release.sh --major   1.10.0 -> 2.0.0
#   bash release.sh --fix     1.10.0 -> 1.10.1
#   bash release.sh --dry     só mostra o que faria (combina com os outros)
# As notas saem dos commits feat/fix; para escrever à mão, crie notas/vX.Y.Z.md antes.
# Se parar no meio, rode de novo: enquanto a versão não tiver tag, ele continua a mesma.
set -euo pipefail
cd "$(dirname "$0")"

para() { echo "PAROU: $1" >&2; exit 1; }

tipo=minor dry=
for a in "$@"; do
  case $a in
    --major) tipo=major ;;
    --fix) tipo=fix ;;
    --dry) dry=1 ;;
    *) para "opção desconhecida: $a (use --major, --fix ou --dry)" ;;
  esac
done

# Espera o build de um branch ou tag no commit atual; falha se ele falhar.
espera_build() {
  local id=""
  for _ in $(seq 30); do
    id=$(gh run list --workflow build.yml --branch "$1" --commit "$(git rev-parse HEAD)" --limit 1 --json databaseId -q '.[0].databaseId // empty')
    [ -n "$id" ] && break
    sleep 5
  done
  [ -n "$id" ] || para "nenhum build de $1 no GitHub"
  echo "Esperando o build de $1 ($id)..."
  gh run watch "$id" --exit-status --interval 30 >/dev/null || para "o build de $1 falhou: gh run view $id"
}

# Títulos dos commits do tipo $1 (feat ou fix) desde a última versão, como lista.
itens() { git log --reverse --format=%s "$ultima..HEAD" | sed -nE "s/^$1(\([^)]*\))?!?: */- /p"; }

escreve_notas() {
  local novo corrigido
  novo=$(itens feat) corrigido=$(itens fix)
  [ -z "$novo" ] || printf '## Novidades\n%s\n\n' "$novo"
  [ -z "$corrigido" ] || printf '## Correções\n%s\n' "$corrigido"
  [ -n "$novo$corrigido" ] || echo 'Melhorias internas.'
}

[ "$(git branch --show-current)" = main ] || para "não está no main"
git diff --quiet HEAD || para "há mudanças sem commit"
git fetch -q --tags origin
git merge-base --is-ancestor origin/main HEAD || para "o GitHub tem commits que não estão aqui: git pull"

IFS='.+' read -r x y z build < <(sed -n 's/^version: *//p' pubspec.yaml | tr -d '\r')
[[ "$x.$y.$z+$build" =~ ^[0-9]+\.[0-9]+\.[0-9]+\+[0-9]+$ ]] || para "versão inválida no pubspec.yaml"
atual="$x.$y.$z" nova="$x.$y.$z"
ultima=$(git describe --tags --abbrev=0 --match 'v*')

if [ -z "$(git ls-remote origin "refs/tags/v$atual")" ]; then
  echo "v$atual ainda não foi lançada: continuando ela."
elif [ "$(git rev-parse "v$atual^{commit}")" = "$(git rev-parse HEAD)" ]; then
  echo "Nada novo desde a v$atual: só confiro se ela terminou de sair."
else
  case $tipo in
    major) nova="$((x + 1)).0.0" ;;
    minor) nova="$x.$((y + 1)).0" ;;
    fix) nova="$x.$y.$((z + 1))" ;;
  esac
  build=$((build + 1))
fi
tag="v$nova" notas="notas/v$nova.md"

echo "Versão: $atual -> $nova (build $build)"
echo "Commits que vão para o GitHub:"
git log --format='  %h %s' origin/main..HEAD
echo "Notas:"
if [ -s "$notas" ]; then sed 's/^/  /' "$notas"; else escreve_notas | sed 's/^/  /'; fi
if git rev-parse -q --verify gh-pages >/dev/null; then
  echo "Commits do site:"
  git log --format='  %h %s' origin/gh-pages..gh-pages
fi

if [ -n "$dry" ]; then
  echo "Teste: nada foi mudado nem enviado."
  exit
fi

if [ "$nova" != "$atual" ]; then
  mkdir -p notas
  [ -s "$notas" ] || escreve_notas >"$notas"
  sed -i -E "s/^version: .*/version: $nova+$build/" pubspec.yaml
  git add pubspec.yaml "$notas"
  git commit -q -m "chore: versão $nova"
fi
git push origin main
espera_build main

git rev-parse -q --verify "refs/tags/$tag" >/dev/null || git tag "$tag"
[ "$(git rev-parse "$tag^{commit}")" = "$(git rev-parse HEAD)" ] || para "$tag aponta para outro commit"
git push origin "refs/tags/$tag"
espera_build "$tag"

if git rev-parse -q --verify gh-pages >/dev/null; then git push origin gh-pages; fi
gh release view "$tag" --json url,assets -q '.url, (.assets[]|"  \(.name)  \(.size/1048576|floor) MB")'
