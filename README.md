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
