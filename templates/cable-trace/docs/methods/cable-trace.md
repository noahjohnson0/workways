# Tracing in-wall Ethernet with two computers

For apartments and houses with structured wiring where nobody labeled the runs: a wall jack in one room, a bundle of loose RJ45 ends in a closet, and no idea which goes where. Two computers with wired ports and `scripts/linkwatch.sh` replace a tone tracer for the common case.

## How it works

Ethernet link (carrier) comes up only when both ends of a cable have a live PHY. Put a computer (or a powered switch) on the wall jack, plug the second computer into each loose closet end in turn, and watch for LINK. No DHCP, IP or router is involved, so it works on runs that go nowhere near the network.

`linkwatch.sh` shows each wired interface as a big green LINK / red "no link" block, refreshed twice a second, with a log of state changes and timestamps. Run it fullscreen on the closet machine so it can be read from across the room. Works on Linux (`/sys/class/net/*/carrier`) and macOS (`ifconfig` status), bash 3.2 safe.

## Procedure

1. Desk end: plug the jack into something that keeps a PHY up (a laptop, or a small switch that is powered).
2. Closet end: start `linkwatch.sh` on the second machine, plug in each loose end, wait about 3 s per cable (autonegotiation takes 1-3 s).
3. Before blaming the cables, prove the adapter: plug the closet machine into a known-live port and confirm LINK. A USB Ethernet adapter that is down administratively shows "no link" forever; the script tries `sudo -n ip link set dev X up` on Linux.
4. If no closet end links, the jack is dead (punchdown, damaged run) or it terminates somewhere else. Next step is a continuity tester with a remote (for example Klein VDV526-100), which also finds runs that are open on one pair.

## Gotchas

- **macOS has many fake `en*` interfaces** (Thunderbolt bridge ports, "Ethernet Adapter (enN)" virtual ports). The script filters them by `networksetup -listallhardwareports` port name.
- **bash 3.2 on macOS has no `declare -A`.** The script keeps last-state as `iface state` lines in a string.
- **Stopping it remotely:** `pkill -f linkwatch.sh` run over ssh matches the ssh session's own command line (`bash -c '... pkill -f linkwatch.sh'`) and kills it (exit 255). Anchor the pattern and break the self-match: `pkill -f '^bash /path/to/[l]inkwatch'`.
- **Showing it on a remote Linux box's own screen:** run it on that box's local tty/terminal (or a terminal panel you can type into), not just over ssh, so the person in the closet can see it.
