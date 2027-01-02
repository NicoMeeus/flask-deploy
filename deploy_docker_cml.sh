#!/bin/bash
# deploy_docker_cml.sh -- run on LABVM, inside ~/flask-deploy
#
#   bash deploy_docker_cml.sh         get the latest code from GitHub, send it to the
#                                     CML server, build both images there, replace the
#                                     containers and test everything
#   bash deploy_docker_cml.sh wipe    only erase the containers, images and code on the server
#
# Run prep_docker_cml.sh first (Docker must be installed on the server).
# The server has no internet, so the images are built on top of the local image
# "flask-base" (it already contains Python and all packages). Only the small code
# files travel from LABVM to the server.
# You type the server password (cisco) once; the connection is reused.

SERVER_IP="10.10.20.150"
SERVER_USER="cisco"
TARGET="$SERVER_USER@$SERVER_IP"
SSH_OPTS="-o StrictHostKeyChecking=accept-new -o ControlMaster=auto -o ControlPath=/tmp/cmldocker-ssh-%r@%h:%p -o ControlPersist=10m"

main() {
    set -e
    cd "$(dirname "$0")"

    echo "=== Start: $(date) ==="

    # A new sandbox has the same IP address but a new SSH key: forget the old one.
    ssh-keygen -R "$SERVER_IP" > /dev/null 2>&1 || true

    echo
    echo "=== 1/7 Check Docker on the server ==="
    ssh $SSH_OPTS "$TARGET" 'sudo docker --version && sudo docker image inspect flask-base > /dev/null && echo "base image flask-base found"' \
        || { echo "Docker or the base image is missing on the server. Run first: bash prep_docker_cml.sh"; exit 1; }

    echo
    echo "=== 2/7 Erase the old containers, images and code on the server ==="
    ssh $SSH_OPTS "$TARGET" 'bash -s' << 'EOF'
sudo docker rm -f flask-app flask-login > /dev/null 2>&1 || true
sudo docker rmi flask-app-image flask-login-image > /dev/null 2>&1 || true
rm -rf ~/flask-src
echo "containers now:"
sudo docker ps -a
echo "images now:"
sudo docker images
EOF

    if [ "$1" = "wipe" ]; then
        ssh $SSH_OPTS -O exit "$TARGET" > /dev/null 2>&1 || true
        echo
        echo "Everything erased. Recreate it with: bash deploy_docker_cml.sh"
        exit 0
    fi

    echo
    echo "=== 3/7 Get the latest version from GitHub (on LABVM) ==="
    git pull --ff-only || echo "WARNING: git pull failed, continuing with the files on LABVM"

    echo
    echo "=== 4/7 Send the code to the server ==="
    ssh $SSH_OPTS "$TARGET" "mkdir -p ~/flask-src"
    scp -q -r $SSH_OPTS flask_app_2.py flask_app_login.py requirements.txt templates static test_script_flask_app_login.sh "$TARGET:~/flask-src/"
    echo "code copied"

    echo
    echo "=== 5/7 Build both images on the server ==="
    ssh $SSH_OPTS "$TARGET" 'bash -s' << 'EOF'
set -e
cd ~/flask-src
printf 'FROM flask-base\nWORKDIR /app\nCOPY . .\nEXPOSE 8802\nCMD ["python", "flask_app_2.py"]\n' > Dockerfile.cmlapp
printf 'FROM flask-base\nWORKDIR /app\nCOPY . .\nEXPOSE 5555\nCMD ["python", "flask_app_login.py"]\n' > Dockerfile.cmllogin
sudo docker build -f Dockerfile.cmlapp -t flask-app-image .
sudo docker build -f Dockerfile.cmllogin -t flask-login-image .
EOF

    echo
    echo "=== 6/7 Start both containers on the server ==="
    ssh $SSH_OPTS "$TARGET" 'bash -s' << 'EOF'
set -e
sudo docker run -d --restart unless-stopped --name flask-app -p 8802:8802 flask-app-image
sudo docker run -d --restart unless-stopped --name flask-login -p 5555:5555 flask-login-image
sleep 4
sudo docker ps
EOF

    echo
    echo "=== 7/7 Test from LABVM (outside the server) ==="
    code1=$(curl -s -o /dev/null -w "%{http_code}" --max-time 10 "http://$SERVER_IP:8802/time" || true)
    code2=$(curl -k -s -o /dev/null -w "%{http_code}" --max-time 10 "https://$SERVER_IP:5555/" || true)
    echo "Flask app 1 (http,  port 8802, /time): HTTP $code1"
    echo "Login app   (https, port 5555, /):     HTTP $code2"
    echo
    echo "--- login test script (run on the server) ---"
    out=$(ssh $SSH_OPTS "$TARGET" 'cd ~/flask-src && bash test_script_flask_app_login.sh 2>&1' || true)
    echo "$out"

    ssh $SSH_OPTS -O exit "$TARGET" > /dev/null 2>&1 || true

    echo
    if [ "$code1" = "200" ] && [ "$code2" = "200" ] && echo "$out" | grep -q "V2 login successful"; then
        echo "=== Done: $(date) -- both containers are running and tested ==="
        echo "Open in the browser on your PC (VPN connected):"
        echo "  http://$SERVER_IP:8802/time"
        echo "  https://$SERVER_IP:5555/signup/v2"
    else
        echo "=== Finished, but a test failed. Look at the logs: ==="
        echo "  ssh $TARGET 'sudo docker logs flask-app; sudo docker logs flask-login'"
    fi
}

main "$@"
exit
