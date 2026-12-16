#!/bin/sh
# Binary-only upgrades. No firewall, key, service configuration or boot changes.
set -eu
action=${1:---preview}
case "$action" in --preview|--install|--restore|--confirm-tested) ;; *) exit 2;; esac
cd "$(dirname "$0")/.."
sha256sum -c SHA256SUMS
. ./scripts/common.sh
platform
check_targets
check_state enabled
if [ "$action" != --preview ]; then
    [ "${2:-}" = --alternate-access-tested ] || die 'Unabhängigen Zugang zuerst testen'
    lock
fi
U=$D/update
M=$D/package.manifest
private "$M" || die 'Installationsmanifest fehlt'
regular "$B" && [ "$(stat -c %u:%a "$B")" = 0:755 ] || die 'Binary prüfen'
for f in $files; do
    [ "$f" = "$B" ] || same "$f" ".$f" || die "Migration für $f erforderlich"
done
for f in $links; do [ "$(readlink "$f")" = "$B" ] || die "Link prüfen: $f"; done
check_links
[ -x "$A" ] && [ -x "$Z" ] || die 'Autostart prüfen'
check_include
"$D/check-firewall"
private "$C" && private "$K/authorized_keys" && private "$D/host_ed25519" || die 'Rechte prüfen'
hash_file() { sha256sum "$1" | awk 'NR==1{print $1}'; }
verify_binary() {
    expected=$(awk -v path="${B#/}" '$2==path{print $1}' "$1")
    [ "${#expected}" = 64 ] && [ "$expected" = "$(hash_file "$2")" ] || die 'Binary und Manifest passen nicht zusammen'
}
swap_file() {
    next=$(mktemp "$D/.update.XXXXXX")
    trap 'rm -f "$next"' EXIT
    cat "$1" > "$next"
    chmod "$3" "$next"
    cmp -s "$1" "$next" || die 'Kopierfehler'
    mv "$next" "$2"
    trap - EXIT
}
check_backup() {
    [ -d "$U" ] && [ ! -L "$U" ] && [ "$(stat -c %u:%a "$U")" = 0:700 ] || die 'Keine gesicherte Version'
    private "$U/manifest" && private "$U/binary" || die 'Backup-Rechte'
    same "$U/target" SHA256SUMS || die 'Falsches Updatepaket'
    verify_binary "$U/manifest" "$U/binary"
    sha256sum -c "$U/unchanged" >/dev/null || die 'Schlüssel oder Konfiguration verändert'
}
clear_backup() {
    rm "$U/binary" "$U/manifest" "$U/target" "$U/unchanged"
    rmdir "$U"
}
case "$action" in
--preview|--install)
    verify_binary "$M" "$B"
    verify_binary SHA256SUMS ".$B"
    absent "$U" || die 'Vorheriges Update noch nicht abgeschlossen'
    if same "$B" ".$B"; then echo 'Identische Binary. Kein Update nötig.'; exit 0; fi
    enabled_config | cmp -s - "$C" || die 'Individuelle UCI-Konfiguration separat prüfen'
    only_lan || die 'Listener prüfen'
    df -Pk /overlay | awk 'NR==2 && $4>=4096{ok=1} END{exit !ok}' || die 'Platz prüfen'
    echo 'Vorschau: Binary und Manifest austauschen. Gesicherte Version bis zur Abnahme behalten.'
    [ "$action" = --install ] || exit 0
    mkdir -m 700 "$U"
    cat "$B" > "$U/binary"
    cat "$M" > "$U/manifest"
    cat SHA256SUMS > "$U/target"
    sha256sum "$D/host_ed25519" "$K/authorized_keys" "$C" "$F" > "$U/unchanged"
    check_backup
    swap_file ".$B" "$B" 755
    swap_file SHA256SUMS "$M" 600
    verify_binary "$M" "$B"
    echo 'Separater Dienstneustart und unabhängiger SSH/SCP-Test erforderlich.'
    ;;
--restore)
    check_backup
    same "$B" ".$B" || same "$B" "$U/binary" || die 'Unerwartete Binary'
    same "$M" SHA256SUMS || same "$M" "$U/manifest" || die 'Unerwartetes Manifest'
    swap_file "$U/binary" "$B" 755
    swap_file "$U/manifest" "$M" 600
    verify_binary "$M" "$B"
    clear_backup
    echo 'Vorversion wiederhergestellt. Dienst separat neu starten und prüfen.'
    ;;
--confirm-tested)
    check_backup
    same "$M" SHA256SUMS && same "$B" ".$B" || die 'Update nicht vollständig'
    only_lan || die 'Listener fehlt'
    pid=$(cat /var/run/g5ts-ssh.pid)
    case "$pid" in ''|*[!0-9]*) die 'PID ungültig';; esac
    cmp -s "/proc/$pid/exe" "$B" || die 'Neue Version läuft noch nicht'
    clear_backup
    echo 'Update bestätigt und Vorversion entfernt.'
    ;;
esac
