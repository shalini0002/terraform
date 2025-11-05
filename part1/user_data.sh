#!/bin/bash
set -euxo pipefail

# Amazon Linux 2023
sudo dnf -y update
sudo dnf -y install python3-pip nodejs

# Flask app
sudo mkdir -p /opt/flask_app
sudo tee /opt/flask_app/app.py > /dev/null <<'PYAPP'
from flask import Flask, jsonify
app = Flask(__name__)

@app.route('/')
def index():
    return jsonify({"service": "flask", "message": "Hello from Flask on EC2!"})

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=5000)
PYAPP

python3 -m pip install --upgrade pip
pip3 install flask
nohup python3 /opt/flask_app/app.py > /var/log/flask_app.log 2>&1 &

# Express app
sudo mkdir -p /opt/express_app
pushd /opt/express_app
npm init -y
npm install express --omit=dev
cat > server.js <<'JS'
const express = require('express');
const app = express();
const port = 3000;
app.get('/', (req, res) => {
  res.json({ service: 'express', message: 'Hello from Express on EC2!' });
});
app.listen(port, '0.0.0.0', () => console.log(`Express listening on ${port}`));
JS
nohup node server.js > /var/log/express_app.log 2>&1 &
popd

# Simple firewall (use SG for main control). Ensure services remain after reboot via rc.local style.
cat >> /etc/rc.d/rc.local <<'RC'
#!/bin/bash
nohup python3 /opt/flask_app/app.py > /var/log/flask_app.log 2>&1 &
(cd /opt/express_app && nohup node server.js > /var/log/express_app.log 2>&1 &)
RC
chmod +x /etc/rc.d/rc.local
