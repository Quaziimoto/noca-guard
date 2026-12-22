#!/bin/sh
# Copyright (C) 2026 Quasimoto
# SPDX-License-Identifier: GPL-3.0-or-later
# Sends real connections through the rules inside a private network namespace.
# Needs no root and does not touch this machine's network or firewall.
# Requires: nft, ip, unshare, nsenter, curl, python3.
cd "$(dirname "$0")" || exit 1
if [ "${1:-}" != inside ]; then
	exec unshare -rn sh "$PWD/test.sh" inside
fi

ebegin() { :; }; eend() { return "$1"; }
einfo() { :; }; ewarn() { :; }; eerror() { :; }
service_started() { return 0; }
RC_SVCNAME=noca-guard
. ./noca-guard.initd

pids=
trap 'kill $pids 2>/dev/null' EXIT
fails=0
check() { # description, expected result, command...
	what=$1 want=$2; shift 2
	if "$@" >/dev/null 2>&1; then got=yes; else got=no; fi
	if [ "$got" = "$want" ]; then echo "ok    $what"; else echo "FAIL  $what"; fails=$((fails + 1)); fi
}
get() { curl -s --noproxy '*' -o /dev/null -m 1 "http://$1/"; }
peer() { nsenter -t "$peer_pid" -n curl -s --noproxy '*' -o /dev/null -m 1 "http://$1/"; }

# A second namespace plays the part of another machine.
unshare -n sleep 60 & peer_pid=$!; pids="$pids $peer_pid"
while [ "$(readlink /proc/$peer_pid/ns/net)" = "$(readlink /proc/self/ns/net)" ]; do sleep 0.1; done
ip link set lo up
ip link add wifi0 type veth peer name far0 netns "$peer_pid"
ip addr add 10.9.0.1/24 dev wifi0
ip addr add fd09::1/64 dev wifi0 nodad
ip link set wifi0 up
nsenter -t "$peer_pid" -n sh -c 'ip addr add 10.9.0.2/24 dev far0; ip addr add fd09::2/64 dev far0 nodad; ip link set far0 up'
empty=$(mktemp -d)
for port in 8000 8002 8080 9000; do
	python3 -m http.server --bind :: -d "$empty" "$port" >/dev/null 2>&1 & pids="$pids $!"
done
for port in 8000 8002 8080 9000; do
	n=0; until get "127.0.0.1:$port" || [ $n -ge 50 ]; do n=$((n + 1)); sleep 0.1; done
done
rmdir "$empty"

check "before start: other machine connects" yes peer 10.9.0.1:8000
check "before start: other machine connects over IPv6" yes peer '[fd09::1]:8000'
check "status reports missing rules" no status
check "start" yes start
check "start again is harmless" yes start
check "status" yes status
check "8000 blocked" no peer 10.9.0.1:8000
check "8002 blocked" no peer 10.9.0.1:8002
check "8080 blocked" no peer 10.9.0.1:8080
check "8000 blocked over IPv6" no peer '[fd09::1]:8000'
check "unrelated port still open" yes peer 10.9.0.1:9000
check "this machine still connects" yes get 127.0.0.1:8000
check "this machine connects by its own address" yes get 10.9.0.1:8000

NOCA_GUARD_ALLOW_IFACES="lo wifi*"
check "reload with an allowed interface" yes reload
check "allowed interface connects" yes peer 10.9.0.1:8000
NOCA_GUARD_ALLOW_IFACES="lo docker0" NOCA_GUARD_PORTS="nonsense"
check "bad port setting is refused" no reload
check "bad setting keeps the previous rules" yes status
NOCA_GUARD_PORTS="99999"
check "out of range port is refused" no reload
NOCA_GUARD_PORTS="8000-8002 8080"
check "stop" yes stop
check "stop again is harmless" yes stop
check "after stop: other machine connects" yes peer 10.9.0.1:8000

[ "$fails" = 0 ] && echo "all passed" || { echo "$fails failed"; exit 1; }
