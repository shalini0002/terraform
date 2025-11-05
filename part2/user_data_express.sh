#!/bin/bash
set -euxo pipefail
sudo dnf -y update
sudo dnf -y install nodejs
sudo mkdir -p /opt/express_app
cat > /opt/express_app/server.js <<'JS'
const express = require('express');
const app = express();
app.get('/', (req, res)=> res.json({ service:'express', message:'Hello from Express (separate EC2)!'}));
app.listen(3000, '0.0.0.0');
JS
pushd /opt/express_app
npm init -y
npm install express --omit=dev
nohup node server.js > /var/log/express_app.log 2>&1 &
popd
