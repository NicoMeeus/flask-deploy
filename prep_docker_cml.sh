#!/bin/bash
# prep_docker_cml.sh -- run on LABVM, inside ~/flask-deploy
#
#   bash prep_docker_cml.sh           prepare the CML server: install and start Docker
#                                     (offline, from files) and load the Flask images
#   bash prep_docker_cml.sh remove    remove Docker from the CML server again
#                                     (to practise and to show the preparation live)
#
# The CML sandbox server has no internet. The big files therefore come from LABVM:
#   ~/docker-offline/docker-29.10.2.tgz      Docker Engine (static binaries)
#   ~/docker-offline/flask-images.tar.gz     saved images of both Flask apps
# They are copied to the server once (about 13 minutes) and stay in its home folder.
# You type the server password (cisco) once; the connection is reused.

SERVER_IP="10.10.20.150"
SERVER_USER="cisco"
TARGET="$SERVER_USER@$SERVER_IP"
SSH_OPTS="-o StrictHostKeyChecking=accept-new -o ControlMaster=auto -o ControlPath=/tmp/cmldocker-ssh-%r@%h:%p -o ControlPersist=10m"
BIG_DIR="$HOME/docker-offline"
DOCKER_TGZ="docker-29.10.2.tgz"
IMAGES_TGZ="flask-images.tar.gz"

main() {
    set -e
    cd "$(dirname "$0")"

    echo "=== Start: $(date) ==="

    # A new sandbox has the same IP address but a new SSH key: forget the old one.
    ssh-keygen -R "$SERVER_IP" > /dev/null 2>&1 || true

    echo
    echo "=== 1/5 Connect to the server ==="
    ssh $SSH_OPTS "$TARGET" 'echo "connected to $(hostname), sudo works: $(sudo -n true && echo yes || echo NO)"'

    if [ "$1" = "remove" ]; then
        echo
        echo "=== Remove Docker from the server ==="
        ssh $SSH_OPTS "$TARGET" 'bash -s' << 'EOF'
sudo docker rm -f $(sudo docker ps -aq) > /dev/null 2>&1 || true
sudo systemctl disable --now docker > /dev/null 2>&1 || true
sudo pkill containerd > /dev/null 2>&1 || true
sleep 2
sudo sh -c 'umount /var/lib/docker/overlay2/*/merged 2> /dev/null || true'
sudo rm -f /etc/systemd/system/docker.service /etc/modules-load.d/docker.conf
sudo systemctl daemon-reload
sudo rm -rf /var/lib/docker /var/lib/containerd || true
for f in containerd containerd-shim-runc-v2 ctr docker dockerd docker-init docker-proxy runc; do
    sudo rm -f /usr/bin/$f
done
rm -rf ~/docker ~/flask-src
echo "Docker removed from the server (the big files stay in its home folder)"
EOF
        ssh $SSH_OPTS -O exit "$TARGET" > /dev/null 2>&1 || true
        echo
        echo "Recreate it with: bash prep_docker_cml.sh"
        exit 0
    fi

    echo
    echo "=== 2/5 Check the big files on the server ==="
    if ssh $SSH_OPTS "$TARGET" "test -f ~/$DOCKER_TGZ && test -f ~/$IMAGES_TGZ"; then
        echo "both files are already on the server"
    else
        if [ ! -f "$BIG_DIR/$DOCKER_TGZ" ] || [ ! -f "$BIG_DIR/$IMAGES_TGZ" ]; then
            echo "ERROR: the files are missing on LABVM in $BIG_DIR"
            exit 1
        fi
        echo "copying the files to the server (about 13 minutes, do not close the terminal)..."
        scp $SSH_OPTS "$BIG_DIR/$DOCKER_TGZ" "$BIG_DIR/$IMAGES_TGZ" "$TARGET:~/"
    fi

    echo
    echo "=== 3/5 Install and start Docker on the server (offline) ==="
    ssh $SSH_OPTS "$TARGET" 'bash -s' << 'EOF'
set -e
tar -xzf ~/docker-29.10.2.tgz -C ~
sudo cp ~/docker/* /usr/bin/
printf 'overlay\nbr_netfilter\n' | sudo tee /etc/modules-load.d/docker.conf > /dev/null
sudo modprobe overlay
sudo modprobe br_netfilter
printf '[Unit]\nDescription=Docker Engine (static binaries)\nAfter=network.target\n\n[Service]\nExecStart=/usr/bin/dockerd\nRestart=always\nDelegate=yes\nKillMode=process\nLimitNOFILE=infinity\n\n[Install]\nWantedBy=multi-user.target\n' | sudo tee /etc/systemd/system/docker.service > /dev/null
sudo systemctl daemon-reload
sudo systemctl enable --now docker
for i in $(seq 1 40); do
    sudo docker info > /dev/null 2>&1 && break
    sleep 1
done
sudo docker --version
EOF

    echo
    echo "=== 4/5 Load the Flask images on the server (no internet needed) ==="
    ssh $SSH_OPTS "$TARGET" 'bash -s' << 'EOF'
set -e
if ! sudo docker image inspect flask-base > /dev/null 2>&1; then
    sudo docker load -i ~/flask-images.tar.gz
    sudo docker tag flask-app-image flask-base
fi
sudo docker images
EOF

    echo
    echo "=== 5/5 Check that Docker works ==="
    ssh $SSH_OPTS "$TARGET" 'systemctl is-active docker; sudo docker info | head -n 12'

    ssh $SSH_OPTS -O exit "$TARGET" > /dev/null 2>&1 || true

    echo
    echo "=== Done: $(date) -- Docker is ready on the server ==="
    echo "Next: bash deploy_docker_cml.sh"
}

main "$@"
exit
