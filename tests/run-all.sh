#!/usr/bin/env bash
# Tous les tests : syntaxe Lua, banc en mode test et réel, page sous jsdom.
set -euo pipefail
cd "$(dirname "$0")"
node check-syntax.js
out=$(node run.js test); echo "$out" | grep -E "^\[print\] (ok|ÉCHEC)" | sed 's/^\[print\] //'
echo "$out" | grep -q "ÉCHEC" && { echo "Banc : échec"; exit 1; }
echo "$out" | grep -q "Harness terminé sans erreur" || { echo "$out" | tail -5; exit 1; }
echo "Banc test : $(echo "$out" | grep -c '^\[print\] ok') vérifications OK"
real=$(node run.js real); echo "$real" | grep -E "Erreurs|NextStep|METIER|FARM|ULTRA|APRÈS ULTRA|GUIDAGE|LIVRES"
echo "$real" | grep -q "Erreurs : 0" || exit 1
for t in page/test.js page/test-reel.js page/route-check.js; do
  res=$(node "$t" | grep -E "^erreurs") ; echo "$t → $res"; echo "$res" | grep -q "erreurs: 0" || exit 1
done
echo "Tout est vert."
