#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

flutter_bin="${FLUTTER_BIN:-flutter}"
python_bin="${PYTHON_BIN:-python3}"
if [[ -n "${JAVA_HOME:-}" ]]; then
  export PATH="$JAVA_HOME/bin:$PATH"
fi

for executable in "$flutter_bin" "$python_bin" java javac; do
  command -v "$executable" > /dev/null || {
    printf 'Comando ausente: %s\n' "$executable" >&2
    exit 1
  }
done

javac_version="$(javac -version 2>&1)"
java_version="$(java -version 2>&1)"
if [[ ! "$javac_version" =~ ^javac\ 21([.[:space:]]|$) ]] || ! grep -q '"21[."-]' <<< "$java_version"; then
  printf 'A validação curricular exige java e javac do JDK 21.\n%s\n%s\n' "$javac_version" "$java_version" >&2
  exit 1
fi

if ! "$python_bin" -c 'import jsonschema' 2>/dev/null; then
  printf 'Instale jsonschema no Python selecionado para validar o catálogo.\n' >&2
  exit 1
fi

if [[ ! -f .dart_tool/package_config.json ]]; then
  printf 'Execute flutter pub get antes da bateria de QA.\n' >&2
  exit 1
fi

printf '\nFlutter analyze\n'
"$flutter_bin" --no-version-check analyze --no-pub --fatal-infos --fatal-warnings

printf '\nQA-08 · Catálogo, schema e JDK 21\n'
"$python_bin" tool/validate_curriculum.py

printf '\nFlutter test · Regressão da Sprint 1\n'
"$flutter_bin" --no-version-check test --no-pub --reporter expanded
