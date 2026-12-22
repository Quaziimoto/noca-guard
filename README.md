# noca-guard

An OpenRC service that blocks [NVIDIA NOCA](https://github.com/NVIDIA/NOCA)'s ports
from other machines, starting at boot.

NOCA's computer, browser and terminal services can listen on every network interface
(ports 8000 to 8002), and so can its gateway (8080). They need a token or certificate,
but the terminal service runs commands as your user. This keeps other machines from
reaching them at all.

Unofficial. Not affiliated with NVIDIA.

## Install

You need OpenRC, nftables (the `nft` command) and `make`. You do not need the
`nftables` service.

```sh
git clone https://github.com/Quaziimoto/noca-guard.git
cd noca-guard
sudo make install
sudo rc-update add noca-guard default
sudo rc-service noca-guard start
```

## Check it

```sh
sudo rc-service noca-guard status
```

This looks at the live firewall, not only at whether the service was started. Then,
with NOCA running, open `https://<this machine's address>:8000` from another device on
your network. It should time out.

Tested on Gentoo with OpenRC 0.64 and nftables 1.1.7. Starting at boot was
confirmed with a real reboot. Run `status` after your first one to check your own setup.

## Settings

Edit `/etc/conf.d/noca-guard`, then run `sudo rc-service noca-guard reload`.

| Setting | Default | Meaning |
| --- | --- | --- |
| `NOCA_GUARD_PORTS` | `8000-8002 8080` | TCP ports to block |
| `NOCA_GUARD_ALLOW_IFACES` | `lo docker0` | Interfaces that may still connect |

- If your containers use custom Docker networks, add `br-*` to the interfaces.
- If anything else on this machine uses those ports, other machines lose access to it too.
- **Do not use this on a machine that NOCA controls remotely.** It would block NOCA itself.

## How it works

It adds one nftables table, `inet noca_guard`, and only ever changes that table, so
Docker, Tailscale and other firewall rules are left alone. It covers IPv4 and IPv6.

It does not cover ports that Docker publishes from a container (`docker run -p`),
because that traffic is forwarded and does not pass through this rule.

If another firewall clears all rules while running, this one goes too. `status` reports
that, and `sudo rc-service noca-guard restart` puts it back.

## Test

```sh
make test
```

Sends real connections through the rules in a private network namespace. It needs no
root and does not touch your network. It requires `ip`, `unshare`, `nsenter`, `curl`,
`python3` and a kernel that allows unprivileged user namespaces.

## Uninstall

```sh
sudo rc-service noca-guard stop
sudo rc-update del noca-guard default
sudo make uninstall
```

This also deletes your settings file.

## License

Copyright (C) 2026 Quasimoto. GNU General Public License, version 3 or later. See [LICENSE](LICENSE).
