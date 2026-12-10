#!/bin/sh
# Install the kernel's nft_tproxy and nft_redir modules before running this test.
# The topology and policy-routing rules exist only in the new network namespace.
set -eu
cd "$(dirname "$0")/.."
exec unshare --net -- python3 tests/proxy_fixture.py --run "$(readlink /proc/self/ns/net)"
