#!/usr/bin/env python3
import asyncio, socket, ssl, time, os

LOG_PATH = os.path.expanduser("~/.eimza/proxy.log")
CERT_FILE = os.path.expanduser("~/.eimza/tls/localhost-cert.pem")
KEY_FILE = os.path.expanduser("~/.eimza/tls/localhost-key.pem")

def log(msg):
    try:
        with open(LOG_PATH, "a") as f:
            f.write(f"[{time.strftime('%H:%M:%S')}] {msg}\n")
    except Exception:
        pass

async def pipe(reader, writer):
    try:
        while True:
            data = await reader.read(65536)
            if not data:
                break
            writer.write(data)
            await writer.drain()
    except Exception:
        pass
    finally:
        try:
            writer.close()
            await writer.wait_closed()
        except Exception:
            pass

def make_handler(proto_name):
    async def handle(c_reader, c_writer):
        peer = c_writer.get_extra_info("peername")
        try:
            u_reader, u_writer = await asyncio.open_connection("127.0.0.1", 5976)
        except Exception as e:
            log(f"{proto_name} upstream 5976 error from {peer}: {e}")
            c_writer.close()
            return
        log(f"{proto_name} connection from {peer}")
        await asyncio.gather(pipe(c_reader, u_writer), pipe(u_reader, c_writer))
    return handle

def bind_sock(family, addr, port):
    s = socket.socket(family, socket.SOCK_STREAM)
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    if family == socket.AF_INET6:
        s.setsockopt(socket.IPPROTO_IPV6, socket.IPV6_V6ONLY, 1)
    s.bind((addr, port))
    s.listen(128)
    s.setblocking(False)
    return s

async def main():
    servers = []
    # HTTP 5975 (IPv4 + IPv6)
    servers.append(await asyncio.start_server(make_handler("HTTP:5975"), sock=bind_sock(socket.AF_INET, "127.0.0.1", 5975)))
    servers.append(await asyncio.start_server(make_handler("HTTP6:5975"), sock=bind_sock(socket.AF_INET6, "::1", 5975)))

    # HTTPS 5977 (IPv4 + IPv6)
    if os.path.exists(CERT_FILE) and os.path.exists(KEY_FILE):
        ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        ctx.load_cert_chain(certfile=CERT_FILE, keyfile=KEY_FILE)
        servers.append(await asyncio.start_server(make_handler("HTTPS:5977"), sock=bind_sock(socket.AF_INET, "127.0.0.1", 5977), ssl=ctx))
        servers.append(await asyncio.start_server(make_handler("HTTPS6:5977"), sock=bind_sock(socket.AF_INET6, "::1", 5977), ssl=ctx))
        log("Bridge ready: HTTP :5975 + HTTPS :5977 (IPv4+IPv6) -> 127.0.0.1:5976")
    else:
        log("Bridge ready: HTTP :5975 only (TLS certs missing)")

    await asyncio.gather(*(srv.serve_forever() for srv in servers))

if __name__ == "__main__":
    asyncio.run(main())
