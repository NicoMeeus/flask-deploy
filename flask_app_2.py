from flask import Flask
from flask import request
from flask import render_template
import datetime
import requests
from geopy.geocoders import Nominatim

microweb_app = Flask(__name__)

@microweb_app.route("/")
def main():
    return render_template("index.html" , datetime_now = datetime.datetime.now())

@microweb_app.route("/time")
def time():
    return render_template("time.html")

@microweb_app.route("/map")
def map():
    place = request.args.get("place", "Gent, Belgium")
    geolocator = Nominatim(user_agent="flask_app_2_school")
    location = geolocator.geocode(place, timeout=10)
    if location is None:
        return "Place not found: " + place
    return render_template("map.html", place=location.address, lat=location.latitude, lon=location.longitude)

@microweb_app.route("/weather")
def weather():
    place = request.args.get("place", "Gent, Belgium")
    geolocator = Nominatim(user_agent="flask_app_2_school")
    location = geolocator.geocode(place, timeout=10)
    if location is None:
        return "Place not found: " + place
    url = "https://api.open-meteo.com/v1/forecast?latitude=" + str(location.latitude) + "&longitude=" + str(location.longitude) + "&current_weather=true"
    data = requests.get(url, timeout=10).json()
    current = data["current_weather"]
    return render_template("weather.html", place=location.address, temp=current["temperature"], wind=current["windspeed"], obs_time=current["time"])

@microweb_app.route("/login")
def login():
    return render_template("login.html")

@microweb_app.route("/account")
def account():
    return render_template("account.html")

if __name__ == "__main__":
    microweb_app.run(host="0.0.0.0", port=8802)