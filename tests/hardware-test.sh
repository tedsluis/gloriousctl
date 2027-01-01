#!/bin/bash
# Interactive hardware test for a wired Glorious Model O (258a:0036, V103).
#
# UNLIKE `make check`, THIS WRITES TO THE REAL MOUSE. A backup of the
# configuration is made first and restored at the end, also when the script
# is aborted with Ctrl-C.
#
# Usage: tests/hardware-test.sh [PATH-TO-GLORIOUSCTL]
# The answers and all output are saved in hardware-test.log. Run it on a
# mouse whose effect settings are intact (4 DPI steps, step 4 active, Off).

BIN=${1:-./gloriousctl}
LOG=hardware-test.log
BACKUP=hardware-test-backup-$(date +%Y%m%d-%H%M%S).bin
BEFORE=$(mktemp)
AFTER=$(mktemp)

: > "$LOG"
log() { printf '%s\n' "$*" | tee -a "$LOG"; }

# Run gloriousctl, show and log the command, its output and exit status.
ctl() {
    log "\$ gloriousctl $*"
    "$BIN" "$@" 2>&1 | tee -a "$LOG"
    local rc=${PIPESTATUS[0]}
    [ "$rc" -eq 0 ] || log "  (exit status $rc)"
    return "$rc"
}

# Ask what the user sees and log the answer.
ask() {
    local answer
    printf '\n>>> %s\n>>> Antwoord: ' "$1"
    read -r answer
    printf 'VRAAG: %s\nANTWOORD: %s\n\n' "$1" "$answer" >> "$LOG"
}

restore() {
    trap - INT
    log ""
    log "=== Herstel van de beginstand ==="
    ctl --restore "$BACKUP"
    ctl --set-debounce-time 10

    "$BIN" --verbose --info > "$AFTER" 2>&1
    log ""
    log "=== Verschil tussen begin- en eindstand (leeg = identiek) ==="
    diff "$BEFORE" "$AFTER" | tee -a "$LOG"
    log "=== Einde ==="
    rm -f "$BEFORE" "$AFTER"
    printf '\nKlaar. Stuur de inhoud van %s terug.\n' "$LOG"
    printf 'De backup van de beginstand staat in %s\n' "$BACKUP"
}
trap 'log "AFGEBROKEN"; restore; exit 1' INT

log "=== 0. Beginstand ==="
log "\$ gloriousctl --version: $("$BIN" --version 2>&1)"
if ! "$BIN" --verbose --info > "$BEFORE" 2>&1; then
    cat "$BEFORE" | tee -a "$LOG"
    log "Kan de muis niet uitlezen; gestopt zonder iets te schrijven."
    exit 1
fi
cat "$BEFORE" | tee -a "$LOG"
if ! grep -q "Firmware version:   V103" "$BEFORE" || ! grep -q "258a:0036" "$BEFORE"; then
    log "Dit is geen Model O (258a:0036, V103); gestopt zonder iets te schrijven."
    exit 1
fi
if ! grep -q '\[\*\] DPI setting 4: 3200 DPI' "$BEFORE" || ! grep -q "RGB effect:         Off" "$BEFORE"; then
    log "De beginstand wijkt af van wat dit script verwacht (4 DPI-stappen, stap 4 actief,"
    log "effect Off); gestopt zonder iets te schrijven."
    exit 1
fi

if ! ctl --backup "$BACKUP"; then
    log "Kan geen backup maken; gestopt zonder iets te schrijven."
    exit 1
fi

log ""
log "=== 1. Geen wijziging: er mag niets geschreven worden ==="
ctl --set-dpi 400,800,1600,3200

log ""
log "=== 2. Polling rate ==="
ctl --set-polling-rate 500
"$BIN" --info 2>&1 | grep "Polling" | tee -a "$LOG"
ask "Werkt de muis nog normaal (cursor beweegt, klikken werkt)? ja/nee"
ctl --set-polling-rate 1000

log ""
log "=== 3. Debounce ==="
ctl --set-debounce-time 8
"$BIN" --info 2>&1 | grep "Debounce" | tee -a "$LOG"
ctl --set-debounce-time 10

log ""
log "=== 4. DPI-stappen en actieve stap ==="
ctl --set-dpi 400,800,1600 --select-dpi 2
"$BIN" --info 2>&1 | grep "DPI setting" | tee -a "$LOG"
ask "Voelt de cursor nu duidelijk trager (800 DPI i.p.v. 3200)? ja/nee"
ask "Druk een paar keer op de DPI-knop. Hoeveel verschillende stappen tel je (verwacht 3)?"
ctl --set-dpi 400,800,1600,3200 --select-dpi 4

log ""
log "=== 5. DPI-indicatorkleur (LED aan de onderkant) ==="
ctl --set-dpi-color 00FF00 --select-dpi 1
ask "Welke kleur heeft de DPI-indicator onder de muis? (verwacht groen; blauw = volgorde fout)"
ctl --set-dpi-color FFFF00 --select-dpi 4

log ""
log "=== 6. Effect single: kleur en helderheid ==="
ctl --set-effect single --set-colors 00FF00
ask "Welke kleur heeft de verlichting? (verwacht groen; blauw = volgorde fout)"
ctl --set-brightness 1
ask "Is de verlichting nu duidelijk zwakker dan net? ja/nee"
ctl --set-brightness 4

log ""
log "=== 6b. Twee schrijfacties direct na elkaar (ging eerder mis) ==="
ctl --set-colors 0000FF
ctl --set-brightness 2
"$BIN" --info 2>&1 | grep -A3 "RGB effect" | tee -a "$LOG"
ask "Welke kleur heeft de verlichting nu? (verwacht blauw, halve sterkte)"
ctl --set-brightness 4

log ""
log "=== 7. Effect rave: twee kleuren en snelheid ==="
ctl --set-effect rave --set-colors FF0000,00FF00
ask "Welke twee kleuren wisselen elkaar af? (verwacht rood en groen)"
ctl --set-speed 1
ask "Onthoud dit tempo. Druk Enter"
ctl --set-speed 3
ask "Is het tempo nu anders dan bij de vorige stap? sneller/trager/gelijk"
ctl --set-brightness 1
ask "Is rave nu zwakker? ja/nee"

log ""
log "=== 8. Effect wave: helderheid ==="
ctl --set-effect wave
ask "Zie je een golf-effect in meerdere kleuren? ja/nee"
ctl --set-brightness 1
ask "Is wave nu zwakker? ja/nee"

log ""
log "=== 9. Overige effecten ==="
ctl --set-effect glorious
ask "glorious: zie je een regenboog-effect? ja/nee"
ctl --set-speed 3
ask "glorious: is het tempo veranderd t.o.v. net? sneller/trager/gelijk"
ctl --set-effect breathing
ask "breathing: ademt de verlichting door verschillende kleuren? ja/nee"
ctl --set-speed 3
ask "breathing: is het tempo veranderd? sneller/trager/gelijk"
ctl --set-effect tail
ask "tail: zie je een lopend 'staart'-effect? ja/nee"
ctl --set-effect breathing1 --set-colors 00FF00
ask "breathing1: ademt de verlichting in een enkele kleur, en welke? (verwacht groen)"
ctl --set-effect breathing7 --set-colors FF0000,00FF00
ask "breathing7: welke kleuren wisselen elkaar ademend af? (verwacht rood en groen)"
ctl --set-effect off
ask "off: is de verlichting uit? ja/nee"

restore
