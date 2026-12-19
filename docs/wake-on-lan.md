# Wake-on-LAN and remote shutdown for the desktop

My desktop (Fedora) is woken and shut down from [UpSnap](https://github.com/seriousm4x/UpSnap) in the Docker VM, from home or over Tailscale.

## Waking

- The desktop is wired to the router. BIOS: Wake on LAN / Power On by PCI-E on, ErP/deep sleep off.
- NetworkManager keeps the setting across reboots: `nmcli connection modify "<wired>" 802-3-ethernet.wake-on-lan magic`. Check with `ethtool <iface> | grep Wake-on` (expect `g`).
- UpSnap runs with `network_mode: host` so its broadcast magic packets reach the LAN.

## Shutting down with a key that can do nothing else

UpSnap's shutdown command is an SSH call with a dedicated ed25519 key. On the desktop, that key is locked down twice:

```text
# ~/.ssh/authorized_keys on the desktop
command="sudo /usr/bin/systemctl poweroff",restrict ssh-ed25519 AAAA... upsnap
```

```text
# /etc/sudoers.d/upsnap-poweroff (edited with visudo -f)
<user> ALL=(root) NOPASSWD: /usr/bin/systemctl poweroff
```

- `command=` forces that one command whatever the client asks for; `restrict` turns off port forwarding, agent forwarding, X11 and PTY allocation.
- The sudoers rule allows exactly one command without a password.
- So a stolen key can power the desktop off and nothing more.
- UpSnap pins the host key with `StrictHostKeyChecking=accept-new` and its own `known_hosts` file in its data folder.

## Still to do

- Password logins off on the desktop's `sshd` (a drop-in that sorts before Fedora's `50-redhat.conf`), keys only.
- Check from outside the network over IPv6 that port 22 isn't reachable.
