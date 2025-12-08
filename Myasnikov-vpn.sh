#!/usr/bin/env bash
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "Запусти через sudo"; exit 1; }
export DEBIAN_FRONTEND=noninteractive
command -v wg >/dev/null 2>&1 || { apt-get update -y; apt-get install -y wireguard iptables; }
NIC=$(ip -4 route ls default | awk '{print $5; exit}')
mkdir -p /etc/wireguard && chmod 700 /etc/wireguard
cat > /etc/wireguard/wg0.conf <<WGEOF
[Interface]
Address = 10.8.0.1/24
ListenPort = 51820
PrivateKey = Kupv8sfEZfdrSrrA+s+RHpCchMA6LyGpxQhTn4dXz3o=
PostUp = sysctl -w net.ipv4.ip_forward=1; iptables -t nat -A POSTROUTING -o ${NIC} -j MASQUERADE; iptables -A FORWARD -i wg0 -j ACCEPT; iptables -A FORWARD -o wg0 -m state --state RELATED,ESTABLISHED -j ACCEPT
PostDown = iptables -t nat -D POSTROUTING -o ${NIC} -j MASQUERADE; iptables -D FORWARD -i wg0 -j ACCEPT; iptables -D FORWARD -o wg0 -m state --state RELATED,ESTABLISHED -j ACCEPT
[Peer]
PublicKey = JuZr1UTXm4BzBu36CiTk2FdDD8frkXL76erK+fgLtVQ=
PresharedKey = tyfgJSvUZ21QgyPCt4fRT9/wGBBhaPxJ2wfcWdHk7ek=
AllowedIPs = 10.8.0.2/32
WGEOF
chmod 600 /etc/wireguard/wg0.conf
iptables -C INPUT -p udp --dport 51820 -j ACCEPT 2>/dev/null || iptables -I INPUT -p udp --dport 51820 -j ACCEPT
command -v python3 >/dev/null 2>&1 || apt-get install -y python3
cat > /etc/Myasnikov-probe.py <<'PYEOF'
import http.server, socketserver
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == '/ping': body = b'pong'
        elif self.path == '/blob': body = b'x' * (2*1024*1024)
        else:
            self.send_error(404); return
        self.send_response(200)
        self.send_header('Access-Control-Allow-Origin', '*')
        self.send_header('Content-Type', 'application/octet-stream')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)
    def log_message(self, *a): pass
class T(socketserver.ThreadingTCPServer): allow_reuse_address = True
T(('0.0.0.0', 8080), H).serve_forever()
PYEOF
cat > /etc/systemd/system/Myasnikov-probe.service <<'UNITEOF'
[Unit]
Description=by Myasnikov performance probe
[Service]
ExecStart=/usr/bin/python3 /etc/Myasnikov-probe.py
Restart=always
[Install]
WantedBy=multi-user.target
UNITEOF
systemctl daemon-reload
systemctl enable --now Myasnikov-probe >/dev/null 2>&1
iptables -C INPUT -p tcp --dport 8080 -j ACCEPT 2>/dev/null || iptables -I INPUT -p tcp --dport 8080 -j ACCEPT
systemctl enable wg-quick@wg0 >/dev/null 2>&1
systemctl restart wg-quick@wg0
command -v 3proxy >/dev/null 2>&1 || apt-get install -y 3proxy
mkdir -p /etc/3proxy
cat > /etc/3proxy/3proxy.cfg <<'PXEOF'
nserver 1.1.1.1
nscache 65536
timeouts 1 5 30 60 180 1800 15 60
users vpnuser:CL:CHANGE_ME
auth strong
allow vpnuser
socks -p28059 -i10.8.0.1
deny *
PXEOF
chmod 600 /etc/3proxy/3proxy.cfg
mkdir -p /etc/systemd/system/3proxy.service.d
cat > /etc/systemd/system/3proxy.service.d/Myasnikov.conf <<'DPXEOF'
[Unit]
After=wg-quick@wg0.service
Wants=wg-quick@wg0.service
[Service]
Restart=on-failure
RestartSec=3
DPXEOF
systemctl daemon-reload
systemctl enable 3proxy >/dev/null 2>&1
systemctl restart 3proxy
iptables -C INPUT -p tcp --dport 28059 -s 10.8.0.0/24 -j ACCEPT 2>/dev/null || iptables -I INPUT -p tcp --dport 28059 -s 10.8.0.0/24 -j ACCEPT
iptables -C INPUT -p tcp --dport 28059 -j DROP 2>/dev/null || iptables -A INPUT -p tcp --dport 28059 -j DROP
echo "Готово: WireGuard на UDP 51820, probe на TCP 8080, SOCKS5 на TCP 28059 (только внутри туннеля), устройств: 1"
