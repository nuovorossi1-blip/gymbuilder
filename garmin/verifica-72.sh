#!/usr/bin/env bash
# Eseguire in WSL dalla cartella garmin. Non legge/stampa il contenuto della chiave.
# Uso: bash verifica-72.sh /percorso/sdk /percorso/chiave-firma /percorso/Devices
set -u
cd -- "$(dirname -- "$0")" || exit 1
sdk=${1:?Indicare la cartella SDK Connect IQ 9.3.1}
key=${2:?Indicare il percorso della chiave di firma esistente, senza copiarne il contenuto}
devices=${3:-"$HOME/.Garmin/ConnectIQ/Devices"}
mkdir -p bin/contratto-72
failed=0
for product in $(python3 -c 'import xml.etree.ElementTree as E; print(" ".join(p.attrib["id"] for p in E.parse("manifest.xml").findall(".//{*}product")))'); do
    # Il log conserva solo i campi dei tasti/display/memoria; nessuna configurazione di account.
    python3 - "$devices/$product/compiler.json" > "bin/contratto-72/$product-profilo.txt" <<'PY'
import json, sys
with open(sys.argv[1]) as f:
    obj = json.load(f)
def walk(node, path=''):
    if isinstance(node, dict):
        for k, v in node.items():
            p = path + '.' + k
            if any(s in k.lower() for s in ('button', 'key', 'memory', 'display', 'screen')):
                print(p, json.dumps(v, ensure_ascii=False))
            else:
                walk(v, p)
    elif isinstance(node, list):
        for i, v in enumerate(node): walk(v, path + '[' + str(i) + ']')
walk(obj)
PY
    if [ $? -ne 0 ]; then failed=1; fi
    "$sdk/bin/monkeyc" -f monkey.jungle -d "$product" -w -l 3 -y "$key" -o "bin/contratto-72/$product.prg" > "bin/contratto-72/$product-build.log" 2>&1
    result=$?
    echo "$product build: $result"
    if [ "$result" -ne 0 ]; then failed=1; fi
    "$sdk/bin/monkeyc" -f monkey.jungle -d "$product" -w -l 3 -t -y "$key" -o "bin/contratto-72/$product-test.prg" > "bin/contratto-72/$product-test-build.log" 2>&1
    result=$?
    echo "$product test build: $result"
    if [ "$result" -ne 0 ]; then failed=1; fi
done
echo 'Esecuzione test, memoria e foto: avviare connectiq poi monkeydo bin/contratto-72/<prodotto>-test.prg <prodotto> -t.'
echo 'Venu X1: verificare PREPARATI, riscaldamento, serie/range, recupero/lavoro, calorie 4 cifre, zone, esercizio lungo, Dove sono, riepilogo live/finale; AOD, BACK breve/lungo, START, swipe e musica.'
exit "$failed"
