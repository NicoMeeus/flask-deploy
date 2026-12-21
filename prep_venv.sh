#!/bin/bash
# prep_venv.sh - prepares a Linux server for the Flask apps (venv method)
set -e

BASE_DIR="$HOME/flask_apps"
VENV_DIR="$BASE_DIR/venv"
REPO_URL="https://github.com/NicoMeeus/flask-deploy.git"
APP_DIR="$BASE_DIR/flask-deploy"

echo "1. Installing Linux packages..."
sudo apt update
sudo apt install -y git python3 python3-pip python3-venv curl

echo "2. Creating folders..."
mkdir -p "$BASE_DIR"

echo "3. Creating the virtual environment..."
python3 -m venv "$VENV_DIR"
"$VENV_DIR/bin/python" -m pip install --upgrade pip

echo "4. Getting the latest code from GitHub..."
if [ -d "$APP_DIR/.git" ]; then
    git -C "$APP_DIR" pull
else
    git clone "$REPO_URL" "$APP_DIR"
fi

echo "5. Installing Python packages from requirements.txt..."
"$VENV_DIR/bin/pip" install -r "$APP_DIR/requirements.txt"

echo "Preparation finished."
