#!/bin/bash
# deploy_cml.sh -- run on LABVM, inside ~/flask-deploy
#
#   bash deploy_cml.sh         erase everything on the CML server and recreate it
#   bash deploy_cml.sh wipe    only erase everything on the CML server
#
# The CML sandbox server has no internet. The Python packages therefore come from
# the "wheels" folder on LABVM and are unpacked on the server (no pip needed there).
# You type the server password (cisco) once; the connection is reused.

SERVER_IP="10.10.20.150"
SERVER_USER="cisco"
TARGET="$SERVER_USER@$SERVER_IP"
SSH_OPTS="-o StrictHostKeyChecking=accept-new -o ControlMaster=auto -o ControlPath=/tmp/cml-ssh-%r@%h:%p -o ControlPersist=10m"

set -e
cd "$(dirname "$0")"

echo "=== Start: $(date) ==="

# A new sandbox has the same IP address but a new SSH key: forget the old one.
ssh-keygen -R "$SERVER_IP" > /dev/null 2>&1 || true

echo
echo "=== 1/6 Erase everything on the server ==="
ssh $SSH_OPTS "$TARGET" 'pkill -f "[p]ython3 flask_app"; rm -rf ~/flask-deploy; echo "server erased"'

if [ "$1" = "wipe" ]; then
    ssh $SSH_OPTS -O exit "$TARGET" > /dev/null 2>&1 || true
    echo
    echo "Server is empty. Recreate everything with: bash deploy_cml.sh"
    exit 0
fi

echo
echo "=== 2/6 Check the Python packages (wheels) on LABVM ==="
if ls wheels/*.whl > /dev/null 2>&1; then
    echo "wheels found: $(ls wheels/*.whl | wc -l) files"
else
    echo "no wheels yet, downloading them (LABVM needs internet)"
    mkdir -p wheels
    python3 -m pip download -r requirements.txt -d wheels --only-binary=:all: --python-version 3.12 --implementation cp --platform manylinux2014_x86_64 --platform manylinux_2_17_x86_64 --platform manylinux_2_28_x86_64
fi

echo
echo "=== 3/6 Copy the apps and the packages to the server ==="
ssh $SSH_OPTS "$TARGET" "mkdir -p ~/flask-deploy"
scp -q -r $SSH_OPTS wheels static templates flask_app_2.py flask_app_login.py requirements.txt test_script_flask_app_login.sh "$TARGET:~/flask-deploy/"
echo "files copied"

echo
echo "=== 4/6 Unpack the packages on the server (offline install) ==="
ssh $SSH_OPTS "$TARGET" 'bash -s' << 'EOF'
cd ~/flask-deploy
mkdir -p libs
for w in wheels/*.whl; do python3 -m zipfile -e "$w" libs/; done
PYTHONPATH=libs python3 -c "import flask, requests, geopy, cryptography; print('all packages OK')"
EOF

echo
echo "=== 5/6 Start both apps on the server ==="
ssh $SSH_OPTS "$TARGET" 'bash -s' << 'EOF'
cd ~/flask-deploy
PYTHONPATH=libs nohup python3 flask_app_2.py > app2.log 2>&1 < /dev/null &
PYTHONPATH=libs nohup python3 flask_app_login.py > login.log 2>&1 < /dev/null &
sleep 3
echo "apps started"
EOF

echo
echo "=== 6/6 Test from LABVM (outside the CML lab) ==="
sleep 2
code1=$(curl -s -o /dev/null -w "%{http_code}" --max-time 10 "http://$SERVER_IP:8802/time" || true)
code2=$(curl -k -s -o /dev/null -w "%{http_code}" --max-time 10 "https://$SERVER_IP:5555/" || true)
echo "Flask app 1 (http,  port 8802, /time): HTTP $code1"
echo "Login app   (https, port 5555, /):     HTTP $code2"

ssh $SSH_OPTS -O exit "$TARGET" > /dev/null 2>&1 || true

echo
if [ "$code1" = "200" ] && [ "$code2" = "200" ]; then
    echo "=== Done: $(date) -- both apps are running ==="
    echo "Open in the browser on your PC (VPN connected):"
    echo "  http://$SERVER_IP:8802/time"
    echo "  https://$SERVER_IP:5555/signup/v2"
else
    echo "=== Finished, but an app did not answer with 200. Check the log on the server: ==="
    echo "  ssh $TARGET 'tail -n 20 ~/flask-deploy/app2.log ~/flask-deploy/login.log'"
fi
