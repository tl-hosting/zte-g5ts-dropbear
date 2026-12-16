#!/bin/sh
set -eu
action=${1:---preview}
case "$action" in --preview|--stage|--trial|--enable-after-test) ;; *) exit 2;; esac
cd "$(dirname "$0")/.."
sha256sum -c SHA256SUMS
. ./scripts/common.sh
platform
check_targets
if [ "$action" != --preview ]; then lock; fi
case "$action" in
--preview|--stage)
    echo 'Vorschau ohne Änderungen: Modell, Konten, Platz, Port, Pfade, Firewall und Schlüssel'
    for f in /lib/ld-2.31.so /lib/libc-2.31.so /lib/libutil-2.31.so /lib/libnss_files-2.31.so /lib/ld-linux-aarch64.so.1 /lib/libc.so.6 /lib/libutil.so.1; do
        [ -r "$f" ] || die "Fehlt: $f"
    done
    for f in "$K" "$D" "$C" "$I" "$B" $links "$A" "$Z"; do absent "$f" || die "Konflikt $f"; done
    for cmd in sshd dropbear scp; do if command -v "$cmd" >/dev/null; then die "Konflikt $cmd"; fi; done
    free_port || die 'TCP 22 belegt'
    df -Pk /overlay | awk 'NR==2 && $4>=4096{ok=1} END{exit !ok}' || die 'Platz prüfen'
    if uci -q get firewall.g5ts_ssh >/dev/null || grep -q g5ts_ssh "$F"; then die 'Vorhandenes Include'; fi
    ./etc/g5ts-ssh/firewall unused || die 'Regelkennung belegt'
    [ "$#" = 2 ] && key_ok "$2" || die 'Eine absolute öffentliche Ed25519-Schlüsseldatei (root, 0600) erforderlich'
    case "$2" in /*) ;; *) die 'Absoluter Pfad erforderlich';; esac
    echo 'Plan: eigene Dateien und Hostkey, Include am Dateiende, Dienst deaktiviert.'
    [ "$action" = --stage ] || exit 0
    mkdir -m 700 "$D"
    phase staging
    cp SHA256SUMS "$D/package.manifest"
    : > "$D/owned"
    mkdir -m 700 "$K"
    mkdir -m 700 "$D/bin"
    cp "$F" "$D/firewall.before"
    with_include > "$D/firewall.after"
    for f in $files "$C"; do
        absent "$f" || die "Konflikt $f"
        (set -C; cat ".$f" > "$f")
        echo "$f" >> "$D/owned"
        case "$f" in "$C") chmod 600 "$f";; "$B"|"$I") chmod 755 "$f";; *) chmod 700 "$f";; esac
        same "$f" ".$f" || die "Kopierfehler $f"
    done
    for f in $links; do ln -s "$B" "$f"; echo "$f" >> "$D/owned"; done
    awk '{print $1,$2}' "$2" > "$K/authorized_keys"
    key_ok "$K/authorized_keys"
    /etc/g5ts-ssh/bin/dropbearkey -t ed25519 -f "$D/host_ed25519" >/dev/null
    chmod 600 "$D/host_ed25519"
    /etc/g5ts-ssh/bin/dropbearkey -y -f "$D/host_ed25519" | grep '^Fingerprint:'
    sha256sum "$D/host_ed25519" "$K/authorized_keys" > "$D/keys.sha256"
    phase prepared
    replace_fw "$D/firewall.before" "$D/firewall.after"
    check_files
    phase staged
    echo 'Vorbereitet. Kein Listener, kein Autostart.'
    ;;
--trial)
    check_state staged
    check_files
    free_port || die 'TCP 22 belegt'
    same "$C" ".$C" && key_ok "$K/authorized_keys" && private "$D/host_ed25519" || die 'Konfiguration oder Schlüssel prüfen'
    sha256sum -c "$D/keys.sha256" >/dev/null || die 'Schlüssel seit Vorbereitung geändert'
    phase starting
    : > "$D/armed"
    "$D/firewall" ensure
    enabled_config > "$D/config.new"
    mv "$D/config.new" "$C"
    "$I" start 9>&-
    wait_for only_lan || die 'Kein eindeutiger LAN-Listener, Zustand starting prüfen'
    phase trial
    echo 'Teststart angefordert. LAN-Anmeldung, Fingerprint, SCP und WAN-Sperre separat prüfen.'
    ;;
--enable-after-test)
    check_state trial
    check_files
    sha256sum -c "$D/keys.sha256" >/dev/null || die 'Schlüssel seit Test geändert'
    "$D/check-firewall"
    enabled_config | cmp -s - "$C" || die 'Konfiguration verändert'
    only_lan || die "LAN-Listener fehlt oder weiterer Listener aktiv"
    absent "$A" && absent "$Z" || die 'Autostart belegt'
    ln -s ../init.d/g5ts_ssh "$Z"
    ln -s ../init.d/g5ts_ssh "$A"
    phase enabled
    ;;
esac
