#!/usr/bin/env bash
# Shops Promo – skan sklepów, które blokują serwery GitHuba (CCC, eobuwie).
# Uruchamiany automatycznie przez crona na laptopie-serwerze; reszta sklepów skanuje się na GitHubie.
set -u
cd "$(dirname "$0")"
exec 9>/tmp/shops-promo.lock
flock -n 9 || { echo "$(date '+%F %T') poprzedni skan jeszcze trwa – pomijam"; exit 0; }
echo "===== $(date '+%F %T') start ====="

git config user.name  >/dev/null || git config user.name  "robot-okazji"
git config user.email >/dev/null || git config user.email "robot-okazji@users.noreply.github.com"

git pull --rebase -q || { echo "BŁĄD: git pull"; exit 1; }

# osobne środowisko Pythona w folderze .venv (tworzy się za pierwszym razem)
[ -d .venv ] || python3 -m venv .venv || { echo "BŁĄD: brak python3-venv (sudo apt install python3-venv)"; exit 1; }
.venv/bin/pip install -q --disable-pip-version-check curl_cffi playwright || { echo "BŁĄD: pip"; exit 1; }
# robot używa zainstalowanego Google Chrome; Chromium pobiera tylko, gdy Chrome'a nie ma
if ! command -v google-chrome >/dev/null && ! command -v google-chrome-beta >/dev/null && [ ! -f .venv/.chromium-ok ]; then
  .venv/bin/playwright install chromium && touch .venv/.chromium-ok
fi

# przeglądarka z oknem (sklepy łatwiej rozpoznają tryb bez okna) – na serwerze w wirtualnym ekranie xvfb
if command -v xvfb-run >/dev/null; then
  xvfb-run -a .venv/bin/python scraper.py --local || { echo "BŁĄD: skan"; exit 1; }
else
  SHOPS_HEADLESS=1 .venv/bin/python scraper.py --local || { echo "BŁĄD: skan"; exit 1; }
fi

git add docs data
git diff --cached --quiet || git commit -q -m "Skan z laptopa $(date '+%F %H:%M')"
for i in 1 2 3; do
  git pull --rebase -q && git push -q && { echo "===== $(date '+%F %T') wysłano ====="; exit 0; }
  git rebase --abort 2>/dev/null; sleep 30
done
echo "BŁĄD: nie udało się wysłać wyników"; exit 1
