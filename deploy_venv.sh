#!/bin/bash
# deploy_venv.sh - deploys and starts the two Flask apps (venv method)
# Run prep_venv.sh once before this script.
set -e

BASE_DIR="$HOME/flask_apps"
VENV_DIR="$BASE_DIR/venv"
APP_DIR="$BASE_DIR/flask-deploy"

echo "1. Stopping old applications (if running)..."
for NAME in flask_app_2 flask_app_login; do
    if [ -f "$BASE_DIR/$NAME.pid" ]; then
        kill "$(cat "$BASE_DIR/$NAME.pid")" 2>/dev/null || true
        rm -f "$BASE_DIR/$NAME.pid"
    fi
done

echo "2. Getting the latest code from GitHub..."
git -C "$APP_DIR" pull

echo "3. Updating the Python packages..."
"$VENV_DIR/bin/pip" install -r "$APP_DIR/requirements.txt"

echo "4. Starting the applications..."
cd "$APP_DIR"
nohup "$VENV_DIR/bin/python" flask_app_2.py > "$BASE_DIR/flask_app_2.log" 2>&1 &
echo $! > "$BASE_DIR/flask_app_2.pid"
nohup "$VENV_DIR/bin/python" flask_app_login.py > "$BASE_DIR/flask_app_login.log" 2>&1 &
echo $! > "$BASE_DIR/flask_app_login.pid"

sleep 3
echo "5. Applications listening on:"
ss -lnt | grep -E ':8802|:5555' || echo "WARNING: nothing is listening, check the log files in $BASE_DIR"

echo "Deployment finished."
