#!/usr/bin/env bash
# Script de controle VolunteerMatch.
# Code de sortie 0 = tout est OK, different de 0 = echec.
# Usage : bash scripts/check.sh
#         HEALTH_URL=http://localhost:8000/health bash scripts/check.sh

set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT/backend" || { echo "[ECHEC] dossier backend introuvable"; exit 1; }

# Choix de l'interpreteur Python (venv Windows, venv Linux, ou python du systeme)
if [ -x ".venv/Scripts/python.exe" ]; then
  PY=".venv/Scripts/python.exe"
elif [ -x ".venv/bin/python" ]; then
  PY=".venv/bin/python"
else
  PY="python"
fi

echo "== 1/3 Verification de la configuration Django =="
if ! "$PY" manage.py check; then
  echo "[ECHEC] manage.py check a echoue"
  exit 1
fi

echo "== 2/3 Execution des tests =="
if ! "$PY" manage.py test; then
  echo "[ECHEC] des tests ont echoue"
  exit 2
fi

echo "== 3/3 Controle de sante =="
if [ -n "${HEALTH_URL:-}" ]; then
  if ! curl -fsS --max-time 10 "$HEALTH_URL"; then
    echo
    echo "[ECHEC] $HEALTH_URL ne repond pas correctement"
    exit 3
  fi
  echo
else
  echo "HEALTH_URL non defini : controle de sante ignore"
fi

echo "[OK] tous les controles sont passes"
exit 0