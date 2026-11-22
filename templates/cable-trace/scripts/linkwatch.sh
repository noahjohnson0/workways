#!/usr/bin/env bash
# linkwatch: show live wired-Ethernet link state, big, for tracing in-wall cables.
# Put one computer on a wall jack, another on the closet end; whichever cable
# shows LINK on both screens is the run. Works on Linux and macOS. Ctrl-C quits.
set -uo pipefail

G=$'\e[1;97;42m'; R=$'\e[1;97;41m'; D=$'\e[2m'; N=$'\e[0m'

wired_ifaces() {
  if [[ $(uname) == Darwin ]]; then
    # skip Wi-Fi, Thunderbolt ports and the virtual "Ethernet Adapter (enN)" ones
    local skip; skip=$(networksetup -listallhardwareports |
      awk '/^Hardware Port: (Wi-Fi|Thunderbolt|Ethernet Adapter \(en)/{getline; print $2}')
    ifconfig -l | tr ' ' '\n' | grep '^en' | grep -vxF "${skip:-none}" | while read -r i; do
      ifconfig "$i" 2>/dev/null | grep -q 'media:' && echo "$i"
    done
  else
    for p in /sys/class/net/*; do
      i=${p##*/}
      [[ -e $p/device && ! -e $p/wireless && ! -e $p/phy80211 ]] && echo "$i"
    done
  fi
}

state() {  # prints "UP <speed>" or "DOWN"
  local i=$1
  if [[ $(uname) == Darwin ]]; then
    local out; out=$(ifconfig "$i" 2>/dev/null)
    if grep -q 'status: active' <<<"$out"; then
      echo "UP $(sed -n 's/.*media: [^(]*(\([^ <)]*\).*/\1/p' <<<"$out")"
    else echo DOWN; fi
  else
    [[ $(cat /sys/class/net/$i/operstate 2>/dev/null) == down ]] &&
      sudo -n ip link set dev "$i" up 2>/dev/null
    if [[ $(cat /sys/class/net/$i/carrier 2>/dev/null) == 1 ]]; then
      echo "UP $(cat /sys/class/net/$i/speed 2>/dev/null)Mb/s"
    else echo DOWN; fi
  fi
}

last=""   # lines "iface state" (bash 3.2 on macOS has no assoc arrays)
get_last() { awk -v i="$1" '$1==i{ $1=""; sub(/^ /,""); print }' <<<"$last"; }
log=()
trap 'printf "\e[0m\n"; exit' INT TERM
while :; do
  ifs=$(wired_ifaces)
  buf=$'\e[H\e[2J'"linkwatch on $(hostname)   $(date +%T)"$'\n\n'
  [[ -z $ifs ]] && buf+="${R}  NO WIRED ETHERNET PORT FOUND - plug in the adapter  ${N}"$'\n'
  for i in $ifs; do
    s=$(state "$i")
    prev=$(get_last "$i")
    if [[ $prev != "$s" ]]; then
      log=("$(date +%T)  $i  ${prev:-start} -> $s" "${log[@]:0:9}")
      last=$(awk -v i="$i" '$1!=i' <<<"$last"; echo "$i $s")
    fi
    if [[ $s == UP* ]]; then
      buf+="${G}                                        ${N}"$'\n'
      buf+="${G}   LINK   $i   ${s#UP }$(printf '%*s' $((28 - ${#i} - ${#s})) '')${N}"$'\n'
      buf+="${G}                                        ${N}"$'\n\n'
    else
      buf+="${R}   no link   $i$(printf '%*s' $((28 - ${#i})) '')${N}"$'\n\n'
    fi
  done
  buf+="${D}changes:"$'\n'
  for l in "${log[@]+"${log[@]}"}"; do buf+="  $l"$'\n'; done
  printf '%s%s' "$buf" "$N"
  sleep 0.5
done
