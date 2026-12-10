"""Exercise real Netfilter TPROXY, routing marks and DNS redirects."""

import ipaddress
import json
import os
import selectors
import socket
import struct
import subprocess
import sys
import time
from contextlib import ExitStack, contextmanager
from pathlib import Path

MANAGED = "02:00:00:00:00:01"
WAN = ("203.0.113.2", "2001:db8:3::2")
ROUTER = ("192.0.2.1", "2001:db8:1::1")
OTHER_LAN = ("198.51.100.2", "2001:db8:2::2")
DNS_QUERY = (
    b"\x41\x21\x01\x00\x00\x01\x00\x00\x00\x00\x00\x00"
    b"\x07fixture\x07invalid\x00\x00\x01\x00\x01"
)
DNS_REPLY = DNS_QUERY[:2] + b"\x81\x83" + DNS_QUERY[4:]


def run(*args, **kwargs):
    return subprocess.run(args, check=True, text=True, **kwargs)


def finish(proc):
    if proc.poll() is None:
        proc.terminate()
        proc.wait(timeout=3)
    if proc.stdout is not None:
        proc.stdout.close()


def peer(stack, name, ipv4, segment, mac):
    proc = subprocess.Popen(["unshare", "--net", "--", "sleep", "180"])
    stack.callback(finish, proc)
    namespace = Path(f"/proc/{proc.pid}/ns/net")
    initial = Path("/proc/self/ns/net").readlink()
    for _ in range(100):
        if namespace.readlink() != initial:
            break
        time.sleep(0.02)
    else:
        raise RuntimeError(f"Could not create {name} network namespace")

    run("ip", "link", "add", name, "type", "veth", "peer", "name", "eth0", "netns", str(proc.pid))
    run("ip", "link", "set", name, "up")
    run("ip", "addr", "add", f"{ipv4}.1/24", "dev", name)
    run("ip", "-6", "addr", "add", f"2001:db8:{segment}::1/64", "dev", name, "nodad")
    ns = ("nsenter", "--net=" + str(namespace), "--")
    run(*ns, "ip", "link", "set", "lo", "up")
    run(*ns, "ip", "link", "set", "eth0", "address", mac, "up")
    run(*ns, "ip", "addr", "add", f"{ipv4}.2/24", "dev", "eth0")
    run(*ns, "ip", "route", "add", "default", "via", f"{ipv4}.1")
    run(*ns, "ip", "-6", "addr", "add", f"2001:db8:{segment}::2/64", "dev", "eth0", "nodad")
    run(*ns, "ip", "-6", "route", "add", "default", "via", f"2001:db8:{segment}::1")
    return namespace


@contextmanager
def entering(namespace):
    # Sockets keep their network namespace after the caller switches back.
    with Path("/proc/self/ns/net").open("rb") as current, namespace.open("rb") as selected:
        os.setns(selected.fileno(), os.CLONE_NEWNET)
        try:
            yield
        finally:
            os.setns(current.fileno(), os.CLONE_NEWNET)


def proxy_rules():
    run("ip", "rule", "add", "pref", "100", "fwmark", "1", "lookup", "100")
    run("ip", "route", "add", "local", "0.0.0.0/0", "dev", "lo", "table", "100")
    run("ip", "-6", "rule", "add", "pref", "100", "fwmark", "1", "lookup", "100")
    run("ip", "-6", "route", "add", "local", "::/0", "dev", "lo", "table", "100")
    run("nft", "-f", "-", input=f"""
table inet proxy_fixture {{
    counter marked4 {{ }}
    counter marked6 {{ }}
    counter dns4 {{ }}
    counter dns6 {{ }}
    counter proxy4 {{ }}
    counter proxy6 {{ }}
    chain mark_policy {{
        type filter hook prerouting priority -149; policy accept;
        iifname {{ "client", "peer" }} ip daddr {WAN[0]} meta l4proto {{ tcp, udp }} th dport 443 counter name marked4 meta mark set 1
        iifname {{ "client", "peer" }} ip6 daddr {WAN[1]} meta l4proto {{ tcp, udp }} th dport 443 counter name marked6 meta mark set 1
    }}
    chain dns_redirect {{
        type nat hook prerouting priority -101; policy accept;
        iifname {{ "client", "peer" }} ip daddr {WAN[0]} udp dport 53 counter name dns4 redirect to :15053
        iifname {{ "client", "peer" }} ip6 daddr {WAN[1]} udp dport 53 counter name dns6 redirect to :15053
    }}
    chain transparent_in {{
        type filter hook prerouting priority -100; policy accept;
        meta nfproto ipv4 meta l4proto {{ tcp, udp }} meta mark 1 counter name proxy4 tproxy ip to :15080 accept
        meta nfproto ipv6 meta l4proto {{ tcp, udp }} meta mark 1 counter name proxy6 tproxy ip6 to :15080 accept
    }}
}}
""")


def counters():
    result = run("nft", "-j", "list", "table", "inet", "proxy_fixture", capture_output=True)
    return {
        item["counter"]["name"]: item["counter"]["packets"]
        for item in json.loads(result.stdout)["nftables"]
        if "counter" in item
    }


def apply_block(mode):
    old = r'render_chain "$1" uplink'
    dual_stack = (
        r'render_rules "$1" uplink "$2" "client peer" '
        r'"192.0.2.0/24,198.51.100.0/24,203.0.113.1" '
        r'"2001:db8:1::/64,2001:db8:2::/64,2001:db8:3::1"'
    )
    timed = f"{MANAGED} timeout 6s" if mode == "timed" else ""
    mac = "" if timed else MANAGED
    body = run(
        "sh", "-ec",
        ". ./root/usr/share/family-control/common.sh; " + (old if mode == "old" else dual_stack),
        "proxy-test", mac, timed, capture_output=True,
    ).stdout
    rule = (
        "add table inet family_control\ndelete table inet family_control\n"
        "table inet family_control {\n" + body + "}\n"
    )
    run("nft", "-c", "-f", "-", input=rule)
    run("nft", "-f", "-", input=rule)


def listener(family, kind, port, transparent=False, address=None):
    sock = socket.socket(family, kind)
    sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    if family == socket.AF_INET6:
        sock.setsockopt(socket.IPPROTO_IPV6, socket.IPV6_V6ONLY, 1)
    if transparent:
        # Linux IP_TRANSPARENT and IPV6_TRANSPARENT permit non-local source IPs.
        level, option = (socket.IPPROTO_IP, 19) if family == socket.AF_INET else (socket.IPPROTO_IPV6, 75)
        sock.setsockopt(level, option, 1)
    sock.bind((address or ("0.0.0.0" if family == socket.AF_INET else "::"), port))
    if kind == socket.SOCK_STREAM:
        sock.listen()
    sock.setblocking(False)
    return sock


def server(mode):
    with ExitStack() as stack:
        events = stack.enter_context(selectors.DefaultSelector())

        def register(sock, handler):
            stack.enter_context(sock)
            events.register(sock, selectors.EVENT_READ, handler)

        def tcp_accept(sock, prefix):
            connection, _ = sock.accept()
            connection.setblocking(False)
            register(connection, ("echo", prefix))

        for family, external in zip((socket.AF_INET, socket.AF_INET6), WAN):
            register(listener(family, socket.SOCK_STREAM, 15081), ("accept", b"local:"))
            register(listener(family, socket.SOCK_DGRAM, 15081), ("datagram", b"local:"))
            register(listener(family, socket.SOCK_DGRAM, 53), ("dns", None))
            if mode != "router":
                continue
            register(listener(family, socket.SOCK_STREAM, 15080, transparent=True), ("accept", b"proxy:"))
            reply = stack.enter_context(listener(family, socket.SOCK_DGRAM, 443, True, external))
            register(listener(family, socket.SOCK_DGRAM, 15080, transparent=True), ("proxy", reply))
            register(listener(family, socket.SOCK_DGRAM, 15053), ("dns", None))
        if mode == "router":
            register(listener(socket.AF_INET, socket.SOCK_DGRAM, 67), ("datagram", b"dhcp-path:"))

        print("ready", flush=True)
        while True:
            for entry, _ in events.select():
                sock, (action, data) = entry.fileobj, entry.data
                if action == "accept":
                    tcp_accept(sock, data)
                elif action == "echo":
                    payload = sock.recv(4096)
                    if payload:
                        sock.sendall(data + payload)
                    else:
                        events.unregister(sock)
                        sock.close()
                else:
                    payload, origin = sock.recvfrom(4096)
                    if action == "dns":
                        assert payload == DNS_QUERY
                        sock.sendto(DNS_REPLY, origin)
                    elif action == "proxy":
                        data.sendto(b"proxy:" + payload, origin)
                    else:
                        sock.sendto(data + payload, origin)


def start_server(stack, mode, namespace=None):
    command = [sys.executable, __file__, "--serve", mode]
    if namespace:
        command = ["nsenter", "--net=" + str(namespace), "--", *command]
    proc = subprocess.Popen(command, stdout=subprocess.PIPE, text=True)
    stack.callback(finish, proc)
    with selectors.DefaultSelector() as ready:
        ready.register(proc.stdout, selectors.EVENT_READ)
        if not ready.select(5) or proc.stdout.readline().strip() != "ready":
            raise RuntimeError(f"{mode} listeners did not start")


def client(namespace, address, port, kind):
    family = socket.AF_INET if ipaddress.ip_address(address).version == 4 else socket.AF_INET6
    with entering(namespace):
        sock = socket.socket(family, kind)
    sock.settimeout(0.65)
    try:
        sock.connect((address, port))
    except BaseException:
        sock.close()
        raise
    return sock


def exchange(sock, payload, expected):
    sock.sendall(payload)
    received = sock.recv(4096)
    assert received == expected, (received, expected)


def probe(namespace, address, port, kind, payload, expected):
    with client(namespace, address, port, kind) as sock:
        exchange(sock, payload, expected)


def dropped(callback, *args):
    try:
        callback(*args)
    except TimeoutError:
        return
    raise AssertionError(f"Expected packet drop: {callback.__name__} {args[:4]}")


def dhcp_path(namespace):
    # UDP/67 broadcast must reach the router's DHCP listener path.
    with entering(namespace):
        broadcast = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    with broadcast:
        broadcast.setsockopt(socket.SOL_SOCKET, socket.SO_BROADCAST, 1)
        broadcast.bind(("0.0.0.0", 68))
        broadcast.settimeout(1)
        bootp = struct.pack("!BBBBIHH", 1, 1, 6, 0, 0x4121, 0, 0x8000)
        discover = (
            bootp + b"\0" * 16 + bytes.fromhex(MANAGED.replace(":", ""))
            + b"\0" * 202 + b"\x63\x82\x53\x63\x35\x01\x01\xff"
        )
        broadcast.sendto(discover, ("255.255.255.255", 67))
        assert broadcast.recv(4096) == b"dhcp-path:" + discover


def proxied(namespace):
    for address in WAN:
        probe(namespace, address, 443, socket.SOCK_STREAM, b"tcp", b"proxy:tcp")
        probe(namespace, address, 443, socket.SOCK_DGRAM, b"udp443", b"proxy:udp443")
        probe(namespace, address, 53, socket.SOCK_DGRAM, DNS_QUERY, DNS_REPLY)


def main():
    with ExitStack() as stack:
        run("ip", "link", "set", "lo", "up")
        origin = peer(stack, "client", "192.0.2", 1, MANAGED)
        other = peer(stack, "peer", "198.51.100", 2, "02:00:00:00:00:02")
        peer(stack, "uplink", "203.0.113", 3, "02:00:00:00:00:03")
        run("sysctl", "-qw", "net.ipv4.ip_forward=1", "net.ipv6.conf.all.forwarding=1")
        proxy_rules()
        start_server(stack, "router")
        start_server(stack, "lan", other)

        # A forward-only policy still allows locally intercepted traffic.
        apply_block("old")
        proxied(origin)
        warm = counters()
        assert len(warm) == 6 and all(warm.values()), warm
        established = [
            stack.enter_context(client(origin, address, 443, kind))
            for address in WAN for kind in (socket.SOCK_STREAM, socket.SOCK_DGRAM)
        ]
        for sock in established:
            exchange(sock, b"before", b"proxy:before")

        apply_block("permanent")
        blocked_at = counters()
        for sock in established:
            dropped(exchange, sock, b"after", b"proxy:after")
            sock.close()
        for address in WAN:
            for kind in (socket.SOCK_STREAM, socket.SOCK_DGRAM):
                dropped(probe, origin, address, 443, kind, b"new", b"proxy:new")
            dropped(probe, origin, address, 53, socket.SOCK_DGRAM, DNS_QUERY, DNS_REPLY)
        assert counters() == blocked_at, "Packets reached the mark, redirect or proxy chains"

        # Cold neighbor caches also exercise ARP and IPv6 neighbor discovery.
        run("nsenter", "--net=" + str(origin), "--", "ip", "neigh", "flush", "dev", "eth0")
        for address in (*ROUTER, *OTHER_LAN, "203.0.113.1", "2001:db8:3::1"):
            probe(origin, address, 15081, socket.SOCK_STREAM, b"lan", b"local:lan")
        for address in (*ROUTER, *OTHER_LAN):
            probe(origin, address, 53, socket.SOCK_DGRAM, DNS_QUERY, DNS_REPLY)
        dhcp_path(origin)
        assert counters() == blocked_at, "Local traffic unexpectedly reached the proxy"
        proxied(other)

        apply_block("timed")
        expiry = time.monotonic() + 6
        for address in WAN:
            dropped(probe, origin, address, 443, socket.SOCK_DGRAM, b"timed", b"proxy:timed")
        time.sleep(max(0, expiry - time.monotonic()) + 0.1)
        proxied(origin)
        run("nft", "delete", "table", "inet", "family_control")
        proxied(origin)
        print("TPROXY and DNS redirect test passed for IPv4/IPv6, new and established TCP/UDP, and timed expiry.")


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "--serve":
        server(sys.argv[2])
    elif (
        len(sys.argv) == 3
        and sys.argv[1] == "--run"
        and Path("/proc/self/ns/net").readlink() != Path(sys.argv[2])
    ):
        main()
    else:
        sys.exit("Run this fixture through tests/proxy.sh in a private network namespace.")
