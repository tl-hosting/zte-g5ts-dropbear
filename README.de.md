# ZTE G5TS Dropbear · 1.0.0-rc.1

SSH-Zugang für Eigentümer eines ZTE G5TS mit bereits vorhandenem,
autorisiertem administrativem Zugriff. Das Projekt installiert Dropbear
2026.95 im beschreibbaren Overlay. Es enthält weder Firmware noch eine
Methode zur Erlangung von Root-Rechten. Unabhängiges Community-Projekt.

[English](README.md)

## Kompatibilität

| Merkmal | Auf einem Gerät geprüft |
|---|---|
| Hardware | G5TSHW_1.0.0, ARM64 |
| Interne Firmware | BD_MEDDEG5TSV1.0.0B09 |
| Modul | BD_MEDDEG5TSV1.0.0B12 |
| System | Linux 5.4.154, glibc 2.31, procd, UCI, fw3 |
| LAN | br-lan, 192.168.0.1/24, TCP 22 |

Andere Firmwarestände, LAN-Adressen, Bridge-Modus und andere Modelle
sind nicht freigegeben. Ein Firmware-Update oder Werksreset kann das
Overlay ersetzen. Vor Änderungen einen unabhängigen Rückweg testen.

## Stand der Prüfung

Auf dem Testgerät hat die enthaltene Binary den Neustart mit demselben
Hostschlüssel bestanden. SSH, SCP in beide Richtungen, Ablehnung fremder
Schlüssel, deaktivierte Passwortanmeldung und Forwarding sowie die beiden
Firewall-Regeln wurden geprüft. Die Schutzregeln waren nach dem regulären
Reload vorhanden. Die xtables-Sperre führte zu einer Messlücke von
7,16 Sekunden. Eine weitere identische NAT-Regel kam hinzu. Der externe
IPv6-Test endete ohne Verbindung bei unverändertem DROP-Zähler. Für IPv4
über CLAT fehlte ein eindeutig zugeordnetes öffentliches Testziel. Die Rollback-Vorschau lief auf dem
Gerät. Update und vollständige Deinstallation wurden im Labor simuliert.
Dieser Release-Kandidat wurde nicht als Ganzes auf dem Router installiert.

## Lokal bauen und testen

Erforderlich sind Linux x86_64, Docker mit Linux-Containern, Bash, GNU tar,
bzip2, curl, GnuPG mit gpgv, binutils, Python 3.12+, BusyBox, flock und
OpenSSH-Client. Das Image wird ohne Projektdateien gebaut. Der erste
Quellabruf und der Image-Build brauchen Internetzugriff.

```sh
docker build --platform linux/amd64 -t g5ts-dropbear-toolchain:bullseye - < Dockerfile
bash scripts/build.sh
bash scripts/verify.sh
bash scripts/package.sh
bash tests/lifecycle
```

Optional startet `bash tests/run` QEMU mit zwei temporären Ed25519-
Testidentitäten im flüchtigen Speicher eines netzlosen Containers.
`bash scripts/source.sh` erzeugt das separate Quellarchiv. Die Werkzeuge
benötigen weder ein DDNS-Projekt noch Routerzugriff. Debian-Basis und
Quellarchiv sind per Digest festgelegt. Die APT-Paketstände sind nicht
eingefroren. Bei abweichenden Binary-Hashes bricht die Paketprüfung ab.

## Betrieb

Das Paket enthält schreibende Optionen. Das Archiv zuerst über einen
vertrauenswürdigen Kanal prüfen und in ein leeres privates Verzeichnis auf
tmpfs entpacken. Niemals direkt über das Wurzeldateisystem entpacken.
Die lokale SHA256SUMS im Archiv ersetzt keine Prüfung seiner Herkunft.

1. `sh scripts/install.sh --preview /absoluter/pfad/admin.pub` prüft die
   Voraussetzungen mit einem separat bereitgestellten Ed25519-Public-Key.
2. Vorbereitung, Testbetrieb und Autostart sind getrennte Schritte.
   Vor jedem Schritt die Auswirkungen in [docs/plan.md](docs/plan.md) prüfen.
3. Den Host-Fingerprint vor der Anmeldung unabhängig abgleichen.
   Dateiübertragung über klassisches `scp -O`. Kein SFTP-Server enthalten.
4. `sh scripts/update.sh --preview` prüft ein Binary-Update.
   `sh scripts/rollback.sh --preview` prüft die Deinstallation.
   Vor einem Rückbau auf dem installierten Stand das passende Paket sichern.

Im Installationsarchiv liegt der Plan als plan.md im Hauptverzeichnis.
Schlüssel, Benutzerkonfiguration und Sicherungen gehören ausschließlich
auf das Gerät. Keine privaten Schlüssel, Verbindungsdaten, vollständigen
Routerlogs oder Konfigurationsdateien in Issues oder Pull Requests hochladen.

## Herkunft und Lizenzhinweise

Dropbear stammt von https://matt.ucc.asn.au/dropbear/releases/ und wird
mit lokalen Änderungen an Interface-Bindung, Suchpfad und Funktionen gebaut.
Die OpenPGP-Signatur gilt für den Originalquelltext. Die Hashes und Details
stehen in versions.env und im Plan. Die Originalhinweise für Dropbear,
LibTomCrypt und LibTomMath liegen im Installationsarchiv. Diese Hinweise
gelten für die jeweiligen Fremdkomponenten. Der eigene Integrationscode steht unter der MIT-Lizenz (LICENSE im Quellpaket, licenses/integration.txt im Installationspaket).
