#!/bin/bash
set -euxo pipefail
sudo dnf -y update
sudo dnf -y install python3-pip
sudo mkdir -p /opt/flask_app
sudo tee /opt/flask_app/app.py > /dev/null <<'PY'
from flask import Flask, jsonify
app = Flask(__name__)
@app.route('/')
def i():
    return jsonify({"service":"flask","message":"Hello from Flask (separate EC2)!"})
if __name__ == '__main__':
    app.run(host='0.0.0.0', port=5000)
PY
pip3 install flask
nohup python3 /opt/flask_app/app.py > /var/log/flask_app.log 2>&1 &
