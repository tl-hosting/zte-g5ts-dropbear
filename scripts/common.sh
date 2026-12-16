# Shared by install and rollback. Run only from a verified private package.
set -eu
umask 077
PATH=/usr/sbin:/usr/bin:/sbin:/bin
D=/etc/g5ts-ssh
K=/root/.g5ts-ssh
C=/etc/config/g5ts_ssh
F=/etc/config/firewall
I=/etc/init.d/g5ts_ssh
B=/etc/g5ts-ssh/bin/dropbearmulti
A=/etc/rc.d/S96g5ts_ssh
Z=/etc/rc.d/K10g5ts_ssh
files="$B $I $D/launch $D/check-firewall $D/firewall $D/fw3-include"
links="/etc/g5ts-ssh/bin/dropbearkey /etc/g5ts-ssh/bin/scp /etc/g5ts-ssh/bin/dropbear"
die() { echo "$*" >&2; exit 1; }
absent() { [ ! -e "$1" ] && [ ! -L "$1" ]; }
regular() { [ -f "$1" ] && [ ! -L "$1" ]; }
same() { regular "$1" && cmp -s "$1" "$2"; }
private() { regular "$1" && [ "$(stat -c %u:%g:%a "$1")" = 0:0:600 ]; }
platform() {
    [ "$(id -u)" = 0 ] && [ "$(uname -m)" = aarch64 ] || die 'Root auf ARM64 erforderlich'
    for pair in hardware_version:G5TSHW_1.0.0 wa_inner_version:BD_MEDDEG5TSV1.0.0B09 wa_module_version:BD_MEDDEG5TSV1.0.0B12; do
        [ "$(uci -q get zwrt_common_info.common_config.${pair%%:*})" = "${pair#*:}" ] || die 'Unbekannter Firmwarestand'
    done
    [ ! -L /root ] && [ "$(stat -c %u:%a /root)" = 0:700 ] || die 'Root-Home'
    awk -F: '$3==0 || $6=="/root"{n++;if($1=="root" && $3==0 && $4==0 && $6=="/root" && $7=="/bin/ash")ok++} END{exit !(n==1 && ok==1)}' /etc/passwd || die 'Konten prüfen'
    private "$F" || die 'Firewall-Dateirechte prüfen'
}
free_port() {
    awk '$2 ~ /:0016$/ && $4=="0A"{busy=1} END{if(busy)exit 1}' /proc/net/tcp /proc/net/tcp6
}
lock() {
    exec 9>>/var/lock/g5ts_ssh.lock
    flock -n 9 || die 'Andere Aktion läuft'
}
phase() {
    printf '%s\n' "$1" > "$D/state.new"
    mv "$D/state.new" "$D/state"
}
check_state() {
    [ -d "$D" ] && [ ! -L "$D" ] && [ "$(stat -c %u:%a "$D")" = 0:700 ] || die 'Projektordner fehlt'
    private "$D/state" && [ "$(cat "$D/state")" = "$1" ] || die 'Unerwartete Installationsphase'
}
# Only append our named include to an exact, private snapshot. Never commit UCI deltas.
with_include() {
    cat "$D/firewall.before"
    printf "\nconfig include 'g5ts_ssh'\n\toption path '/etc/g5ts-ssh/fw3-include'\n\toption reload '1'\n"
}
replace_fw() {
    tmp=$(mktemp /etc/config/.g5ts-ssh.XXXXXX)
    cat "$2" > "$tmp"
    chmod 600 "$tmp"
    same "$F" "$1" || die 'Firewall wurde parallel geändert'
    mv "$tmp" "$F"
}
check_files() {
    for f in $files; do same "$f" ".$f" || die "Abweichung $f"; done
    for f in $links; do [ "$(readlink "$f")" = "$B" ] || die "Fremder Link $f"; done
    private "$D/firewall.before" && private "$D/firewall.after" || die 'Sicherung fehlt'
    with_include | cmp -s - "$D/firewall.after" || die 'Sicherung inkonsistent'
    case ${1:-strict} in
        rollback) plan_firewall_removal;;
        strict) same "$F" "$D/firewall.after" || die 'Firewall abweichend, manuell abgleichen';;
        *) die 'Unbekannter Prüfmodus';;
    esac
    check_include
}
check_include() {
    [ "$(uci -q get firewall.g5ts_ssh.path)" = "$D/fw3-include" ] &&
    [ "$(uci -q get firewall.g5ts_ssh.reload)" = 1 ] || die 'Include unwirksam'
}
key_ok() {
    private "$1" || return 1
    awk 'NR==1 && $1=="ssh-ed25519" && length($2)==68 && $2~/^AAAAC3NzaC1lZDI1NTE5AAAAI[A-Za-z0-9+\/]+$/ {ok=1} END{exit !(ok && NR==1)}' "$1"
}
enabled_config() { sed "s/option enable '0'/option enable '1'/" ".$C"; }
check_links() {
    for f in "$A" "$Z"; do
        absent "$f" || [ "$(readlink "$f")" = ../init.d/g5ts_ssh ] || die "Fremder Autostart $f"
    done
}

# Reject any second or wildcard SSH listener, even if the LAN listener exists.
only_lan() {
    awk '$2 ~ /:0016$/ && $4=="0A" {n++; if ($2=="0100A8C0:0016") ok++}
         END{exit !(n==1 && ok==1)}' /proc/net/tcp /proc/net/tcp6
}
wait_for() {
    n=0
    until "$1"; do
        [ "$n" -lt 5 ] || return 1
        sleep 1
        n=$((n+1))
    done
}

# Match the longest mountpoint on a directory boundary. Root access tests
# alone incorrectly report writable paths on this firmware's squashfs.
target_mount() {
    awk -v path="$1" -v executable="$2" '
        $2=="/" || $2==path || index(path,$2 "/")==1 {
            if (length($2)>=best) {
                best=length($2); mount=$2; fs=$3; opts="," $4 ","
            }
        }
        END {
            if (!best || opts !~ /,rw,/ || opts ~ /,ro,/ ||
                (fs!="overlay" && fs!="ubifs") ||
                (executable=="exec" && opts ~ /,noexec,/)) {
                print "Ungeeignetes Ziel:",path,mount,fs,opts
                exit 1
            }
        }' /proc/mounts
}
check_targets() {
    for dest in "$D" "$D/bin" $files $links "$A" "$Z"; do
        target_mount "$dest" exec || die "Mountprüfung fehlgeschlagen: $dest"
    done
    for dest in "$K" "$C" "$F"; do
        target_mount "$dest" data || die "Mountprüfung fehlgeschlagen: $dest"
    done
    for parent in /etc /etc/config /etc/rc.d /etc/init.d /root; do
        [ -d "$parent" ] && [ ! -L "$parent" ] && [ -w "$parent" ] || die "Zielverzeichnis prüfen: $parent"
    done
}
