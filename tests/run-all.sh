#!/usr/bin/env bash
# Tous les tests : syntaxe Lua 5.1, banc fengari (test et réel) et Vitest (Companion Web).
set -euo pipefail
cd "$(dirname "$0")"
node check-syntax.js
out=$(node run.js test); echo "$out" | grep -E "^\[print\] (ok|ÉCHEC)" | sed 's/^\[print\] //'
if grep -q "ÉCHEC" <<<"$out"; then echo "Banc : échec"; exit 1; fi
grep -q "Erreurs : 0" <<<"$out" || { echo "Banc : erreurs détectées"; exit 1; }
grep -q "Harness terminé sans erreur" <<<"$out" || { echo "$out" | tail -5; exit 1; }
echo "Banc test : $(grep -c '^\[print\] ok' <<<"$out") vérifications OK"
real=$(node run.js real); echo "$real" | grep -E "Erreurs|NextStep|METIER|FARM|ULTRA|APRÈS ULTRA|GUIDAGE|LIVRES"
grep -q "Erreurs : 0" <<<"$real" || exit 1
if [ -d ../web/node_modules ]; then
  (cd ../web && npm test)
fi
echo "Tout est vert."
