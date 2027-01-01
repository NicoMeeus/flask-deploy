#!/bin/bash
# deploy_docker.sh -- run on LABVM, inside ~/flask-deploy
#
#   bash deploy_docker.sh         erase the old containers and images, get the latest
#                                 code from GitHub, build both images, start both
#                                 containers and test them
#   bash deploy_docker.sh wipe    only erase the containers and images
#
# Images:      flask-app-image   (Dockerfile.app,   flask_app_2.py,     port 8802)
#              flask-login-image (Dockerfile.login, flask_app_login.py, port 5555)
# Containers:  flask-app, flask-login
# You type your sudo password once at the start.

main() {
    set -e
    cd "$(dirname "$0")"

    echo "=== Start: $(date) ==="
    sudo -v

    echo
    echo "=== 1/7 Prepare: check Docker and the internet ==="
    if ! command -v docker > /dev/null 2>&1; then
        echo "Docker is not installed. Install it first, then run this script again."
        exit 1
    fi
    sudo docker --version
    if sudo docker info > /dev/null 2>&1; then
        echo "Docker service is running"
    else
        echo "Docker service is not running, starting it..."
        sudo systemctl start docker
    fi
    if getent hosts registry-1.docker.io > /dev/null 2>&1; then
        echo "name lookup works (Docker Hub found)"
    else
        echo "WARNING: cannot look up registry-1.docker.io. Check: cat /etc/resolv.conf (must show nameserver 8.8.8.8)"
    fi

    echo
    echo "=== 2/7 Erase the old containers and images ==="
    sudo docker rm -f flask-app flask-login > /dev/null 2>&1 || true
    sudo docker rmi flask-app-image flask-login-image > /dev/null 2>&1 || true
    sudo docker image prune -f > /dev/null 2>&1 || true
    echo "containers now:"
    sudo docker ps -a
    echo "images now:"
    sudo docker images

    if [ "$1" = "wipe" ]; then
        echo
        echo "Everything erased. Recreate it with: bash deploy_docker.sh"
        exit 0
    fi

    echo
    echo "=== 3/7 Get the latest version from GitHub ==="
    git pull --ff-only || echo "WARNING: git pull failed, continuing with the files on LABVM"

    echo
    echo "=== 4/7 Build the image for the first app ==="
    sudo docker build -f Dockerfile.app -t flask-app-image .

    echo
    echo "=== 5/7 Build the image for the login app ==="
    sudo docker build -f Dockerfile.login -t flask-login-image .

    echo
    echo "=== 6/7 Start both containers ==="
    sudo docker run -d --name flask-app -p 8802:8802 flask-app-image
    sudo docker run -d --name flask-login -p 5555:5555 flask-login-image
    sleep 4
    sudo docker ps

    echo
    echo "=== 7/7 Test ==="
    code1=$(curl -s -o /dev/null -w "%{http_code}" --max-time 10 "http://localhost:8802/time" || true)
    code2=$(curl -k -s -o /dev/null -w "%{http_code}" --max-time 10 "https://localhost:5555/" || true)
    codem=$(curl -s -o /dev/null -w "%{http_code}" --max-time 20 "http://localhost:8802/map" || true)
    codew=$(curl -s -o /dev/null -w "%{http_code}" --max-time 20 "http://localhost:8802/weather" || true)
    echo "Flask app 1 (http,  port 8802, /time):    HTTP $code1"
    echo "Flask app 1 (http,  port 8802, /map):     HTTP $codem"
    echo "Flask app 1 (http,  port 8802, /weather): HTTP $codew"
    echo "Login app   (https, port 5555, /):        HTTP $code2"
    echo
    echo "--- login test script ---"
    out=$(bash test_script_flask_app_login.sh 2>&1 || true)
    echo "$out"

    echo
    if [ "$code1" = "200" ] && [ "$code2" = "200" ] && echo "$out" | grep -q "V2 login successful"; then
        echo "=== Done: $(date) -- both containers are running and tested ==="
        echo "Open in the browser on LABVM:"
        echo "  http://localhost:8802/time"
        echo "  https://localhost:5555/signup/v2"
    else
        echo "=== Finished, but a test failed. Look at the logs: ==="
        echo "  sudo docker logs flask-app"
        echo "  sudo docker logs flask-login"
    fi
}

main "$@"
exit
