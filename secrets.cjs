const crypto = require('node:crypto');
const random = () => crypto.randomBytes(32).toString('hex');
require('node:fs').writeFileSync('.env', 'POSTGRES_PASSWORD='+random()+'\nJWT_SECRET='+random()+'\n', {flag:'wx',mode:0o600});
