# Entwicklungs- und Abnahmeplan

## Auswahl
Dynamisch 302408 Byte, /lib/ld-linux-aarch64.so.1, libc.so.6 und libutil.so.1,
GLIBC_2.17 und 2.25. Bevorzugt wegen Größe und gemeinsamer NSS- und
libc-Pflege mit der Firmware. Voraussetzung sind passende Zielbibliotheken.
Statisch 1040344 Byte, kein ELF-Interpreter. glibc kann zur Laufzeit NSS-Module
nachladen. Bei libc-Fixes neu bauen. Beide Varianten bei Dropbear- und
libtomcrypt-Fixes aktualisieren. Keine pauschale statische Ausweichinstallation.

## Lokale Ergebnisse
bash tests/run prüft beide Builds. QEMU mit synthetischem Root-Konto
und Ed25519 auf Loopback. UID 0, SCP hin und zurück bytegleich, Ablehnung
fremder Schlüssel, unsicherer authorized_keys, Passwortmethode und beider
Forwardings. Kein Start ohne Hostkey oder auf belegtem Port. Stop per TERM.
QEMU meldet beim Reexec /proc/self/fd/4. QEMU_LD_PREFIX war erforderlich.
Der SSH-Client ruft scp ohne Pfadvorgabe auf. Unter QEMU wurde die Auflösung
von /etc/g5ts-ssh/bin/scp über DEFAULT_ROOT_PATH geprüft. Nur der dortige
Wrapper startet die ARM64-Emulation. SCP wurde auch auf dem Gerät gefunden.
Keine explizite leere Passwortübermittlung, nur publickey angeboten.
Offen sind echte procd-Rennen, Respawn, LAN-Spätstart, UCI-Fehler, Syslog,
ein externer Test mit nativer IPv4 und die lückenlose Prüfung während eines Reloads.

## Interface-Bindung und automatischer Wiederanlauf
patches/interface.sed verwirft bei fehlgeschlagenem SO_BINDTODEVICE den
Socket vor bind und listen. Bei der einzigen festen IPv4-Adresse endet
der Start damit ohne Listener. Tests mit absent0 und lo liefen unter QEMU
für beide Varianten. Das Archiv enthält den Patch zur Nachvollziehbarkeit.
procd ruft bei jedem Start /etc/g5ts-ssh/launch auf. Der Launcher prüft
LAN und Firewall erneut. Synthetische Tests ersetzen die Systemaufrufe
und prüfen alle Startargumente sowie die Ablehnung bei Regelverlust oder
abweichender IP. Dienstneustart und regulärer Firewall-Reload wurden auf dem Gerät geprüft.

## Paketprüfung
scripts/archive.py übernimmt nur explizit aufgeführte Dateien mit festen
Rechten und verwirft Quell-Symlinks. tests/archive.py prüft Eigentümer und
Modi im Archiv, entpackt lokal, vergleicht die Binary und testet eine gezielt
beschädigte Kopie unter sh und BusyBox ash. Das generische --apply wird abgelehnt. Die benannten Schreibphasen sind aktiv. Kein Ersatz für Signaturprüfung oder Tests auf der Zielhardware.

## Release-Prüfung am 15.12.2026
Die Signatur vom 09.12.2026 (RSA 4096, SHA-512) ist für die tatsächlich
verwendeten Bytes in src/source.tar.bz2 gültig. Öffentlicher Schlüssel und
Signatur stammen aus https://matt.ucc.asn.au/dropbear/releases/ (dropbear-key-2015.asc
und dropbear-2026.95.tar.bz2.asc). Der vollständige Fingerabdruck
F7347EF2EE2E07A267628CA944931494F29C6773 stimmt mit dem Arch-Linux-Paket
überein (https://www.mail-archive.com/arch-commits%40lists.archlinux.org/msg1047303.html).
bash scripts/verify-source.sh prüft offline Archivhash, Schlüsselbund und
Signatur samt Fingerabdruck. Bei Versionswechsel neue Signatur bereitstellen,
Schlüsselstatus erneut prüfen. Die Signatur betrifft nur das Originalarchiv.
Lokaler Patch, Toolchain und Vorschaupaket sind davon ausgenommen.

## Gerätebefund und Freigabeplan

Lesend am 15.12.2026 bestätigt über zwrt_common_info.common_config:
hardware_version G5TSHW_1.0.0, wa_inner_version BD_MEDDEG5TSV1.0.0B09,
wa_module_version BD_MEDDEG5TSV1.0.0B12. Diese Werte müssen gemeinsam passen.
Root ist einziger Benutzer mit UID 0 bzw. Home /root (0700), Shell /bin/ash.
glibc, libutil, libnss_files und Loader 2.31 vorhanden. Zuletzt 41824 KiB frei.
fw3, iptables und ip6tables 1.8.7 legacy. Beide INPUT-Policies ACCEPT.
wan1 ist zugeordnet, v4-wan1 nicht explizit. ZTE nutzt input_permanent_chain
und /sbin/firewall_init.sh. 14 UCI-Änderungszeilen bei der Momentaufnahme.
Die Skripte führen weder uci commit noch eine globale Firewall-Neuladung aus.

Vor dem ersten Eingriff einen vom SSH-Dienst unabhängigen Rückweg prüfen.
Paket, Admin-Key und Host-Fingerprint vor Ort über einen unabhängigen,
vertrauenswürdigen Weg prüfen. Keine privaten Benutzerschlüssel übertragen.
Alle Routeränderungen einschließlich temporärer Übertragung separat freigeben.

### 1 · Nur flüchtige Bereitstellung und Vorschau
Nach Freigabe ausschließlich ein neues privates Verzeichnis auf bestätigtem
tmpfs unter /tmp verwenden. Archivhash vor dem Entpacken extern vergleichen.
Den ausgewählten Ed25519-Public-Key separat root:root 0600 bereitstellen.
Vom entpackten Paket aus prüft scripts/install.sh --preview mit absolutem
Public-Key-Dateipfad Rechte, Format, Firmware, freie Pfade, Speicher und Port.
Die Syntaxprüfung ersetzt keine kryptografische Schlüsselprüfung. Public Key
vorher lokal mit ssh-keygen validieren. Die Vorschau startet keinen Dienst.
Bereinigung der temporären Dateien gesondert abstimmen.

### 2 · Vorbereitung nach eigener Freigabe
--stage mit demselben absoluten Pfad erstellt /etc/g5ts-ssh (0700) mit
Phasenstatus, Paketmanifest, Dateijournal, Firewall-Sicherung, Hilfsskripten
und individuellem Ed25519-Hostkey. /root/.g5ts-ssh/authorized_keys enthält
nur Typ und Schlüssel. Beide Schlüsseldateien haben 0600. Dazu kommen
/etc/g5ts-ssh/bin/dropbearmulti sowie die Links dropbearkey, scp und dropbear
im selben privaten Verzeichnis (0700), /etc/config/g5ts_ssh und
/etc/init.d/g5ts_ssh.
Bestehende Pfade sind Konflikte. Das einzige ersetzte Original ist
/etc/config/firewall. Die neue Datei enthält die Originalbytes plus ein
benanntes Include mit reload=1. Vor dem Umbenennen erfolgt ein Vergleich.
Keine gleichzeitigen Web-UI- oder UCI-Änderungen. Die Projektsperre ist
keine Sperre gegenüber Firmwareprozessen. Der Include bleibt ohne armed
inaktiv. Host-Fingerprint bestätigen, die effektiven UCI-Werte und bisherige
Dienste prüfen. Kein SSH-Start, kein Autostart.

### 3 · Testbetrieb nach eigener Freigabe
--trial prüft Dateien, Schlüssel und Port erneut. Zwei markierte DROP-Regeln
für INPUT TCP 22 sperren IPv4 außerhalb br-lan und IPv6 insgesamt.
LAN-Zulassung erfolgt durch die vorhandene LAN-Zone. Keine Änderung der
Standardpolicy. fw3-include ruft bei Reload den idempotenten Regelabgleich
auf. Der Dienst verwendet die feste Adresse 192.168.0.1 und den gepatchten
Interfacezwang. Der Prüfer fordert beide Regeln an erster Stelle. Bei
Regelverlust während fw3 flush oder restart garantiert der Hook keine
lückenlose Filterung. Bei einem Fehler protokolliert der Hook eine Warnung.
Der gebundene Socket bleibt die zusätzliche Barriere. Reihenfolge nach jedem Firmware-Wechsel prüfen.
Der Teststart verlangt genau einen IPv4-Listener und keinen weiteren auf
TCP 22. Prozesszuordnung und Fingerprint unabhängig prüfen.

Zweite Sitzung aus dem LAN mit gepinntem Hostkey, UID, Negativtests,
SCP -O in beide Richtungen mit synthetischen Daten, Syslog, Forwarding,
IPv4/IPv6 von außerhalb, Webinterface, Internet und DDNS verifizieren.
Firewall-Reload und Dienstneustart erfordern jeweils eigene Zustimmung.

### 4 · Autostart und Boot separat
Erst nach diesen Tests und Freigabe setzt --enable-after-test genau die
Links /etc/rc.d/S96g5ts_ssh und K10g5ts_ssh. Es prüft Regeln und Listener,
kann den unabhängigen Login nicht selbst belegen. Kein automatischer Reboot.
Vor gesondertem Neustart Wiederherstellbarkeit und Backup bestätigen.
Nach Boot erneut Hostkey, Login, Firewall, WAN-Sperre, SCP und Dienste prüfen.
Separate bestehende Zugänge werden durch die Projektskripte nicht verändert.

### Rückbau und Updates
Bei umsortierter Firewall das aktualisierte Paket und einen separat
geprüften alternativen Zugang verwenden. --preview liest den Zustand. --keep-keys und separat freizugebendes
--purge benötigen zusätzlich --alternate-access-tested als Bestätigung.
Nur nach konkreter Zustimmung ausführen. Rückbau stoppt den Dienst, prüft
Portfreiheit, entfernt eigene Links und markierte Regeln, stellt die Sicherung
bei unverändertem Dateistand wieder her und entfernt die Projektdateien.
Bei fremden Änderungen abbrechen und manuell abgleichen. Veränderte Schlüssel
blockieren --purge. Laufzeitsperrdateien unter /var/lock können bis zum Boot
verbleiben. Bei unvollständigem Journal oder Stromausfall während des Rückbaus
keine automatische Fortsetzung. Erhaltene Schlüssel vor Neuinstallation
separat prüfen und übernehmen.

### Binary-Update

Das Update ist auf den Austausch von dropbearmulti mit unveränderten
Hilfsdateien begrenzt. Es verändert keine UCI-Einstellungen, SSH-Schlüssel,
Firewall-Regeln oder Autostartlinks. Abweichende Dienstkonfigurationen
erfordern eine gesonderte Migration. Nie ein ungeprüftes Paket verwenden.

1. Den unabhängigen Zugang und eine aktuelle Sicherung prüfen. Das vollständige
   neue Paket auf tmpfs bereitstellen, Archiv extern authentifizieren. Vom
   Paket aus zuerst `sh scripts/update.sh --preview` ausführen. Identische
   Binaries benötigen kein Update.
2. Nach separater Freigabe `--install --alternate-access-tested` verwenden.
   Alte Binary und altes Manifest bleiben unter /etc/g5ts-ssh/update. Die
   beiden Zielpfade werden nacheinander einzeln atomar ersetzt. Keine
   Transaktion über beide Dateien. Bei Unterbrechung zuerst Zustand prüfen.
3. Dienst nach eigener Freigabe neu starten. Neue unabhängige Anmeldung,
   Host-Fingerprint, SCP und Schutzregeln prüfen. Danach löscht ausschließlich
   `--confirm-tested --alternate-access-tested` die Update-Sicherung im
   Erfolgsfall. Das Skript kontrolliert die laufende Binary über /proc.
4. Bei Problemen mit demselben neuen Paket und unabhängigem Zugang
   `--restore --alternate-access-tested` ausführen. Die Vorversion wird
   zurückkopiert. Dienst anschließend separat neu starten und erneut testen.
   Bei unvollständiger Sicherung oder Konflikten manuell prüfen.
   Ein offenes Update sperrt die Deinstallation.

Die Simulation tests/update prüft Austausch, eine Unterbrechung zwischen
beiden Umbenennungen, Rückkehr zur vorherigen Version, Ablehnung einer
verfrühten Bestätigung und bytegleichen Erhalt von Konfiguration und Schlüsseln.
Ein echtes Versionsupgrade auf dem Gerät steht aus.

### Lokale Abnahme
bash tests/lifecycle verwendet BusyBox ash mit simulierten UCI-, fw3-,
iptables-, Dienst- und Schlüsseloperationen. Geprüft sind Vorbereitung,
Abbruch bei Hostkey-Fehler, Konflikte, Schlüsseländerungen, zusätzlicher
IPv6-Listener, Regelverlust und Wiederherstellung durch erneuten Hook-Aufruf,
Autostartlinks, fehlende Rückwegbestätigung, abweichende Firewall-Datei,
Rückbau mit und ohne Schlüsselerhalt. Keine Aussage über echte Paketfilter
oder tatsächliches Bootverhalten. ARM64-Funktionstests separat unter QEMU.

## Befund nach dem ersten Installationsversuch
Der erste Versuch stoppte im Zustand staging vor der ersten Binary.
Der freigegebene Rückbau über das zugehörige alte Paket war erfolgreich.
Beide angelegten Projektverzeichnisse wurden entfernt. Die Firewall war
bytegleich. Das alte RAM-Paket ist nicht mehr verwendbar.
Die projektspezifische Laufzeitsperrdatei darf bis zum Boot verbleiben.

Die neue Prüfung wertet pro Ziel den längsten passenden Pfad in /proc/mounts
aus. Die Root-Shell meldete selbst für SquashFS bei test -w Erfolg. Auf dem
Gerät wurden /usr/bin und /usr/sbin mit ro korrekt verworfen. Alle neuen
Ziele bestanden den lesenden Mounttest. Dies ist kein Schreib- oder Starttest.
Die Simulation verwirft zusätzlich noexec für Programme, flüchtige
Schlüsselablagen und schreibgeschützte Konfigurationsverzeichnisse.
Für diese Firmware gilt DEFAULT_ROOT_PATH=/etc/g5ts-ssh/bin:/usr/sbin:/usr/bin:/sbin:/bin.
Die Einstellung ist auf Dropbear beschränkt. Keine globale PATH-Änderung.

## Stand nach dem Boot am 16.12.2026

Der installierte Overlay-Build startete automatisch. SSH, Host-Fingerprint,
SCP in beiden Richtungen und die beiden INPUT-Schutzregeln wurden bestätigt. 
Der externe IPv6-Verbindungsversuch endete nach sechs Sekunden ohne Verbindung.
Der DROP-Zähler blieb unverändert. Der Ort der Filterung ist unbekannt.
Bei CLAT gab es kein eindeutig zugeordnetes öffentliches IPv4-Testziel.

Beim Reload (6,90 s, Exit 0) bestanden 79 von 80 Prüfungen. Die xtables-Sperre
verhinderte eine Messung. Zwischen erfolgreichen Prüfabschlüssen lagen 7,16 s.
Danach standen beide Regeln an erster Stelle und eine neue Anmeldung gelang.
Die Zahl identischer MASQUERADE-Regeln für v4-wan1 stieg von vier auf fünf.
Die Firmware meldete unter anderem fehlende NAT-Ketten und ungültigen fwmark.
Der genaue Auslöser der Duplikate ist offen. Keine automatische Bereinigung.
Das Include g5ts_ssh wechselte von Abschnitt 27 auf 19 vor zte_firewall.
Die übrigen Abschnitte blieben inhaltlich erhalten.

Das aktualisierte Rollback prüft zuerst Paket und Installation. Für den
alten Stand ist genau der SHA-256-Wert des gespeicherten Installationsmanifests
668fec4c68d513e6b7649de63c20725cb0bc523421b463cbcafb7d349539d605
zugelassen. Alle darin enthaltenen etc-Dateien müssen auch im neuen
Archiv übereinstimmen. Andere unbekannte Manifeste führen zum Abbruch.

Bei unveränderter Datei wird wie bisher die Originaldatei wiederhergestellt.
Andernfalls vergleicht das Skript die vollständigen UCI-Abschnitte samt
Anzahl und interner Zeilenfolge. Leere Trennzeilen dürfen abweichen. Nur der
unveränderte dreizeilige Projektblock wird entfernt. Die aktuelle Reihenfolge
und alle anderen Zeilen bleiben erhalten. Dieses Verfahren ist auf die von
der Firmware erzeugte Textform beschränkt. Es interpretiert keine beliebigen
UCI-Umschreibungen. Es gibt keinen pauschalen UCI-Commit.
Der Dateihash wird vor dem Dienststopp und vor dem Ersetzen geprüft.
Keine parallelen Änderungen vornehmen. Bei spätem Konflikt kann der Dienst
bereits gestoppt sein. Kein automatischer Wiederanlauf nach Fehlern.

Lokale Prüfung mit bash scripts/package.sh und bash tests/lifecycle.
tests/reordered simuliert den Bootwechsel unter BusyBox ash im isolierten
Docker-chroot. Geprüft sind auch das Originalmanifest, geänderte fremde
Reihenfolge, doppelte und fehlende Blöcke, geänderte Listeneinträge,
veränderte Optionen, unterbrochene Vorbereitung, Schlüsselerhalt und
vollständiger Rückbau. Die Vorschau des korrigierten Rückbaus bestand auf der Hardware. Der vollständige Rückbau blieb auf das Labor beschränkt.
