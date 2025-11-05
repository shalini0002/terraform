const express = require('express');
const app = express();
app.get('/', (req,res)=> res.json({ service:'express', message:'Hello from Express on ECS' }));
app.listen(3000, '0.0.0.0');
