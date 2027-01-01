# Flask deployment exercise

Two small Flask applications that are deployed on a Linux server in a CML network.

## Applications
- flask_app_2.py : shows date/time, a map and the weather. Port 8802 (http).
- flask_app_login.py : signup and login (v1 insecure, v2 hashed passwords). Port 5555 (https, self-signed certificate).

## Files
- requirements.txt : Python packages (flask, requests, geopy, cryptography)
- templates/ and static/ : HTML pages and CSS
- test_script_flask_app_login.sh : tests the login app with curl

## Run manually (venv)
    python3 -m venv venv
    source venv/bin/activate
    pip install -r requirements.txt
    python flask_app_2.py
    python flask_app_login.py

## Test the login app
Start flask_app_login.py, then in a second terminal run:

    bash test_script_flask_app_login.sh



## Run with Docker
Each application has its own Dockerfile (Dockerfile.app and Dockerfile.login). The .dockerignore file keeps the wheels folder, databases, logs and scripts out of the images. Docker Engine must be installed.

Note: the images use python:3.12-slim-bullseye because the old Docker 19.03 on LABVM cannot run pip inside python:3.12-slim.

### Build the images
    sudo docker build -f Dockerfile.app -t flask-app-image .
    sudo docker build -f Dockerfile.login -t flask-login-image .

### Start the containers
    sudo docker run -d --name flask-app -p 8802:8802 flask-app-image
    sudo docker run -d --name flask-login -p 5555:5555 flask-login-image

The option -p host_port:container_port publishes the container port on the host. The option -d runs the container in the background.

### Test
    sudo docker ps
    curl http://localhost:8802/time
    bash test_script_flask_app_login.sh

The map and weather pages need internet access from the container.

### Stop, remove and redeploy
    sudo docker stop flask-app flask-login
    sudo docker rm flask-app flask-login

After a code change, build the images again and start new containers with the commands above.
