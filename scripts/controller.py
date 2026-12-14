"""Run OpenTofu against a local controller whose certificate names a different host."""
import os
import select
import socket
import socketserver
import ssl
import subprocess
import sys
import threading


class Forward(socketserver.BaseRequestHandler):
    def handle(self):
        with socket.create_connection((address, 443), timeout=15) as upstream:
            # TrueNAS handles TLS in the provider, including SCRAM channel binding.
            with upstream if nas else context.wrap_socket(upstream, server_hostname="unifi.local") as remote:
                remote.settimeout(None)
                while True:
                    ready, _, _ = select.select([self.request, remote], [], [], 180)
                    if not ready:
                        return
                    for src in ready:
                        dst = remote if src is self.request else self.request
                        while True:
                            data = src.recv(65536)
                            if not data:
                                return
                            dst.sendall(data)
                            if nas or src != remote or not remote.pending():
                                break


if __name__ == "__main__":
    service = sys.argv[1]
    nas = service == "truenas"
    address = {"truenas": "10.0.10.180", "unifi": "10.0.10.1"}[service]
    if not nas:
        # UniFi presents a self-signed leaf. Trust only that exact certificate.
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
        context.load_verify_locations(cafile="terraform/certs/unifi.pem")
    with socketserver.ThreadingTCPServer(("127.0.0.1", 0), Forward) as server:
        server.daemon_threads = True
        port = server.server_address[1]
        if nas:
            os.environ["TRUENAS_ENDPOINT"] = f"wss://localhost:{port}/api/current"
        else:
            os.environ["UNIFI_API"] = f"http://127.0.0.1:{port}"
        threading.Thread(target=server.serve_forever, daemon=True).start()
        sys.exit(subprocess.call(sys.argv[2:]))
