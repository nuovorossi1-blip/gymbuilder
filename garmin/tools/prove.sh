#!/usr/bin/env bash
# Prove Garmin. Da garmin/:  wsl -e bash tools/prove.sh test [orologi...]     compila e lancia i test (predefiniti fr255m fr255s venux1)
#                            wsl -e bash tools/prove.sh foto <orologio> <nome> [tasti...]   apre l'app vera e fotografa dopo ogni tasto
# Tasti: su giu start back attesa<secondi>. Foto in bin/prove/foto/<nome>-<n>.png
# Lucchetti condivisi con progetti/quadranti-255 (memoria di WSL poca, un solo simulatore).
cd "$(dirname "$0")/.." || exit 1
SDK=$(cat ~/.Garmin/ConnectIQ/current-sdk.cfg); K=~/garmin/chiave/developer_key.der
export DISPLAY=:9 GDK_BACKEND=x11
O=bin/prove; mkdir -p $O/foto
costruisci() { # orologio cartella [-t]
  rm -rf "$O/$2"; mkdir -p "$O/$2"
  "$SDK/bin/monkeyc" -f monkey.jungle -d "$1" -w -l 3 $3 -y "$K" -o "$O/$2/a.prg" > "$O/$2.log" 2>&1 8>&-
  echo "== BUILD $2: $(grep -c ERROR "$O/$2.log") errori, $(grep -c WARNING "$O/$2.log") avvisi"
  grep -E "ERROR|WARNING" "$O/$2.log" | cut -c1-260 | head -12
}
build_lucchetto() { exec 8>/tmp/quadranti-255-build.lock; flock -w 900 8 || { echo "ERROR: compilazioni occupate"; exit 1; }; }
spegni() { pkill -f "[m]onkeydo"; pkill -f "[b]in/simulator"; for i in $(seq 20); do pgrep -f "[b]in/simulator" >/dev/null || break; sleep .5; done; }
simulatore() {
  exec 9>/tmp/quadranti-255-sim.lock; flock -w 900 9 || { echo "ERROR: simulatore occupato"; exit 1; }
  trap spegni EXIT
  bash ../../../consegne/2026-12-22-gymbuilder-grafica-neon/schermo-virtuale.sh 9>&-
}
accendi() {
  spegni 2>/dev/null
  setsid nohup "$SDK/bin/connectiq" >/tmp/gb-sim.log 2>&1 </dev/null 9>&- &
  for i in $(seq 40); do xdotool search --name "CIQ Simulator" >/dev/null 2>&1 && break; sleep .5; done; sleep 3; xset b off 2>/dev/null
}
esito=0
case "$1" in
test) shift; [ $# = 0 ] && set -- fr255m fr255s venux1
  build_lucchetto
  for m in "$@"; do while [ "$(jobs -rp | wc -l)" -ge 2 ]; do wait -n; done; costruisci $m test-$m -t & done; wait; exec 8>&-
  simulatore
  for m in "$@"; do
    [ -f $O/test-$m/a.prg ] || { echo "ERROR: $m non compilato"; esito=1; continue; }
    for t in 1 2; do
      accendi; L=$O/$m-esito.txt; : > $L
      timeout 170 "$SDK/bin/monkeydo" $O/test-$m/a.prg $m -t > $L 2>&1 9>&- & p=$!
      while kill -0 $p 2>/dev/null; do grep -q "passed=" $L && { sleep 1; kill $p; break; }; sleep .5; done; wait $p 2>/dev/null
      grep -q "passed=" $L && break; echo "($m: nessun esito, riprovo)"
    done
    echo "== $m"; grep -E "  (FAIL|ERROR)|^(FAIL|ERROR)|Ran |passed=" $L | tail -15
    grep -q "^PASSED" $L || { echo "ERROR: $m test falliti o non eseguiti (vedi garmin/$L)"; esito=1; }
  done ;;
foto) m=$2; n=$3; shift 3
  build_lucchetto; costruisci $m app-$m; exec 8>&-
  simulatore; rm -f $O/foto/$n-*.png; pronta=0; i=0
  for t in 1 2 3; do   # aspetta che lo schermo non sia piu' vuoto (centro della finestra non uniforme)
    accendi; timeout 170 "$SDK/bin/monkeydo" $O/app-$m/a.prg $m > $O/foto/$n.log 2>&1 9>&- &
    for j in $(seq 30); do sleep 1; W=$(xdotool search --name "CIQ Simulator" | head -1); [ -n "$W" ] || continue
      v=$(import -silent -window $W -gravity center -crop 160x160+0-30 -format '%[fx:standard_deviation]' info: 2>/dev/null)
      awk -v v="$v" 'BEGIN{exit !(v+0>0.05)}' && { pronta=1; break; }; done
    [ $pronta = 1 ] && break; echo "(l'app non si vede, riavvio il simulatore)"
  done
  i=0
  [ $pronta = 1 ] || { echo "ERROR: l'app non si apre nel simulatore: foto NON valide"; exit 1; }
  sleep 2
  case $m in fr255s*) B="28 263 48 330 321 183 321 330";; *) B="28 318 48 405 373 215 373 405";; esac; set -- "$@"; read -r _ _ gx gy sx sy bx by <<< "$B"; ux=${B%% *}; uy=$(echo $B | cut -d' ' -f2)
  scatta() { import -silent -window $W $O/foto/$n-$i.png; }
  premi() { xdotool mousemove --window $W $1 $2; sleep .1; xdotool mousedown 1; sleep .12; xdotool mouseup 1; sleep 1.2; }
  scatta
  for t in "$@"; do i=$((i+1)); case $t in su) premi $ux $uy;; giu) premi $gx $gy;; start) premi $sx $sy;; back) premi $bx $by;; attesa*) sleep ${t#attesa};; esac; scatta; done
  grep -E "Error|Exception" -A4 $O/foto/$n.log | head; ls $O/foto/$n-*.png ;;
*) sed -n 2,5p "$0"; exit 2;;
esac
echo "FINE (errore=$esito)"; exit $esito
