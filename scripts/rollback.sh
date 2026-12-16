#!/bin/sh
set -eu
action=${1:---preview}
case "$action" in --preview|--keep-keys|--purge) ;; *) exit 2;; esac
cd "$(dirname "$0")/.."
sha256sum -c SHA256SUMS
. ./scripts/common.sh
# Validate the old, pinned installation without allowing arbitrary manifest drift.
check_manifest() {
    private "$D/package.manifest" || die 'Installationsmanifest fehlt'
    same "$D/package.manifest" SHA256SUMS && return 0
    installed=$(sha256sum "$D/package.manifest")
    [ "${installed%% *}" = 668fec4c68d513e6b7649de63c20725cb0bc523421b463cbcafb7d349539d605 ] ||
        die 'Unbekanntes Installationsmanifest'
    # All installed payloads, including the config template, must still match.
    grep '  etc/' "$D/package.manifest" | sha256sum -c - >/dev/null ||
        die 'Paketinhalt stimmt nicht mit der Altinstallation überein'
    echo 'Geprüfter Overlay-Installationsstand vom 16.12.2026'
}

# Compare whole UCI sections as a multiset. Never sort directives or run UCI
# commits. The reference already includes exactly one validated project block.
plan_firewall_removal() {
    private "$D/firewall.before" && private "$D/firewall.after" || die 'Sicherung fehlt'
    with_include | cmp -s - "$D/firewall.after" || die 'Sicherung inkonsistent'
    fw_digest=$(sha256sum "$F")
    if same "$F" "$D/firewall.after"; then
        fw_line=original
        return 0
    fi
    [ "$(tail -c 1 "$F" | wc -l)" -eq 1 ] || die 'Unvollständige Firewall-Datei'
    fw_line=$(awk '
        function finish() {
            if (block!="") counts[block] += (file==1 ? 1 : -1)
            block=""
        }
        FNR==1 { finish(); file++ }
        /^config[ \t]/ { finish() }
        length($0) { block=block $0 "\n" }
        $1=="config" && $2=="include" && $3=="\047g5ts_ssh\047" {
            if (file==1) reference++
            else { found++; start=FNR }
        }
        file==2 && start && FNR<=start+2 && !length($0) {bad=1}
        END {
            finish()
            if (bad || reference!=1 || found!=1) exit 1
            for (key in counts) if (counts[key]!=0) exit 1
            print start
        }' "$D/firewall.after" "$F") || die 'Firewall-Inhalt verändert oder Include nicht eindeutig'
    [ "$fw_digest" = "$(sha256sum "$F")" ] || die 'Firewall parallel geändert'
    echo 'Andere Abschnittsreihenfolge erkannt. Nur das eigene Include wird entfernt.'
}

unchanged_firewall() {
    private "$F" && [ "$fw_digest" = "$(sha256sum "$F")" ] || die 'Firewall parallel geändert'
}

remove_include() {
    unchanged_firewall
    if [ "$fw_line" = original ]; then
        replace_fw "$D/firewall.after" "$D/firewall.before"
        return
    fi
    candidate=$(mktemp /etc/config/.g5ts-ssh.XXXXXX)
    trap 'rm -f "$candidate"' EXIT
    # Retain the current order, including all unrelated whitespace and comments.
    sed "${fw_line},$((fw_line+2))d" "$F" > "$candidate"
    chmod 600 "$candidate"
    if grep -qE 'g5ts_ssh|/etc/g5ts-ssh/fw3-include' "$candidate"; then
        die 'Projektverweis verblieben'
    fi
    unchanged_firewall
    mv "$candidate" "$F"
    trap - EXIT
}

platform
if [ "$action" != --preview ]; then
    [ "${2:-}" = --alternate-access-tested ] || die 'Unabhängigen Zugang zuerst testen'
    lock
fi
state=$(cat "$D/state")
case "$state" in staging|prepared|staged|starting|trial|enabled) ;; *) die 'Unvollständige Installation separat prüfen';; esac
check_state "$state"
check_manifest
absent "$D/update" || die "Update zuerst abschließen oder zurücknehmen"
check_links
if [ "$state" = staging ] || [ "$state" = prepared ]; then
    # Nothing has started. Never remove an unjournaled or changed file.
    private "$D/owned" || die 'Journal unvollständig'
    for f in $files "$C" $links; do
        absent "$f" && continue
        grep -Fxq "$f" "$D/owned" || die "Kein Nachweis für $f"
        case " $links " in
            *" $f "*) [ "$(readlink "$f")" = "$B" ] || die "Fremder Link $f";;
            *) same "$f" ".$f" || die "Abweichung $f";;
        esac
    done
    restore=no
    if [ "$state" = prepared ] && ! same "$F" "$D/firewall.before"; then
        plan_firewall_removal
        restore=yes
    elif grep -q g5ts_ssh "$F"; then die 'Include verändert'; fi
    echo 'Unterbrochene Vorbereitung. Nur bestätigte Dateien rückbauen.'
    [ "$action" != --preview ] || exit 0
    [ -d "$K" ] && [ ! -L "$K" ] || die 'Schlüsselverzeichnis prüfen'
    if [ "$action" = --purge ] && { ! absent "$D/host_ed25519" || ! absent "$K/authorized_keys"; }; then
        private "$D/keys.sha256" && sha256sum -c "$D/keys.sha256" >/dev/null || die 'Schlüssel nicht belegt, nur Erhalt möglich'
    fi
    if [ "$restore" = yes ]; then remove_include; fi
    for f in $links $files "$C" "$D/firewall.before" "$D/firewall.after" "$D/package.manifest" "$D/owned" "$D/keys.sha256" "$D/state"; do
        if ! absent "$f"; then rm "$f"; fi
    done
    if ! absent "$D/bin"; then rmdir "$D/bin"; fi
    if [ "$action" = --purge ]; then
        if ! absent "$D/host_ed25519"; then rm "$D/host_ed25519" "$K/authorized_keys"; fi
        if ! absent "$K"; then rmdir "$K"; fi
        rmdir "$D"
    fi
    exit 0
fi
check_files rollback
if [ "$action" = --purge ]; then
    sha256sum -c "$D/keys.sha256" >/dev/null || die 'Geänderte Schlüssel bleiben erhalten'
fi
same "$C" ".$C" || enabled_config | cmp -s - "$C" || die 'Konfiguration geändert'
[ ! -L "$K" ] && [ -d "$K" ] && private "$D/host_ed25519" && private "$K/authorized_keys" || die 'Schlüsselpfade prüfen'
echo 'Stop, eigene Autostartlinks, Include, Regeln und Projektdateien entfernen. Schlüssel standardmäßig erhalten.'
[ "$action" != --preview ] || exit 0
unchanged_firewall
if [ "$state" != staged ]; then "$I" stop 9>&-; fi
wait_for free_port || die 'Listener aktiv, Firewall bleibt erhalten'
for f in "$A" "$Z"; do if ! absent "$f"; then rm "$f"; fi; done
if ! absent "$D/armed"; then rm "$D/armed"; fi
if [ "$state" != staged ]; then "$D/firewall" remove; fi
remove_include
for f in $links $files "$C"; do rm "$f"; done
rmdir "$D/bin"
rm "$D/firewall.before" "$D/firewall.after" "$D/state" "$D/package.manifest" "$D/keys.sha256" "$D/owned"
if [ "$action" = --purge ]; then
    rm "$D/host_ed25519" "$K/authorized_keys"
    rmdir "$K" "$D"
fi
