"""Temporary point-to-point IPv4 link over authenticated SSH for mirrored WSL."""
import fcntl, ipaddress, os, select, struct, subprocess, sys

vm = str(ipaddress.IPv4Address(sys.argv[1]))
guest = len(sys.argv) == 2
dev = 'ssedlink'
fd = os.open('/dev/net/tun', os.O_RDWR)
fcntl.ioctl(fd, 0x400454ca, struct.pack('16sH', dev.encode(), 0x1001))
if guest:
    subprocess.run(['ip','addr','add','192.0.2.2','peer','192.0.2.1/32','dev',dev],check=True)
    subprocess.run(['ip','link','set',dev,'up'],check=True)
    inp,out = sys.stdin.buffer,sys.stdout.buffer
else:
    import shlex
    peer = subprocess.Popen(['ssh','-T','-i',os.path.expanduser('~/.ssh/ssed_taskflow'),
        '-o','BatchMode=yes','-o','StrictHostKeyChecking=yes','-o','UserKnownHostsFile=reports/vm-host',
        '-o','ProxyCommand=node.exe vm-ssh.cjs %h','ubuntu@'+vm,
        'sudo -n python3 -u -c '+shlex.quote(open(__file__).read())+' '+vm],
        stdin=subprocess.PIPE,stdout=subprocess.PIPE,bufsize=0)
    inp,out = peer.stdout,peer.stdin

def receive(size):
    data = b''
    while len(data)<size:
        part=os.read(inp.fileno(),size-len(data))
        if not part: sys.exit(0)
        data+=part
    return data

while True:
    ready=select.select([fd,inp],[],[])[0]
    if fd in ready:
        data=os.read(fd,65535)
        out.write(struct.pack('!H',len(data))+data)
        out.flush()
    if inp in ready:
        packet=receive(struct.unpack('!H',receive(2))[0])
        src,dst = (str(ipaddress.IPv4Address(packet[i:i+4])) for i in (12,16))
        if (src,dst)==(('192.0.2.1',vm) if guest else (vm,'192.0.2.1')):
            os.write(fd,packet)
