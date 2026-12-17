// Windows transport for OpenSSH when mirrored WSL lacks the Multipass route.
const net = require('node:net');
const ip = process.argv[2];
if (!net.isIPv4(ip) || !/^10\.97\.[0-2]\./.test(ip)) throw Error('Expected Multipass zone address');
const socket = net.connect(22,ip);
process.stdin.pipe(socket).pipe(process.stdout);
socket.on('error', e => {console.error(e.message);process.exit(1)});
socket.on('close',()=>process.exit());
