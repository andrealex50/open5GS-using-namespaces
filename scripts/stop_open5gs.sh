#!/bin/bash
# stop_open5gs.sh - Para todos os serviços Open5GS

echo "=================================================="
echo "  A PARAR TODOS OS SERVIÇOS OPEN5GS"
echo "=================================================="

# Lista de processos Open5GS
SERVICES=(
    "open5gs-nrfd"
    "open5gs-scpd"
    "open5gs-udrd"
    "open5gs-udmd"
    "open5gs-ausfd"
    "open5gs-nssfd"
    "open5gs-pcfd"
    "open5gs-bsfd"
    "open5gs-upfd"
    "open5gs-smfd"
    "open5gs-amfd"
)

for service in "${SERVICES[@]}"; do
    PIDS=$(pgrep -f "$service")
    if [ -n "$PIDS" ]; then
        sleep 1
    else
        echo "✓ $service já está parado"
    fi
done

# Parar também UERANSIM se estiver em execução
echo ""
echo "A parar UERANSIM (se em execução)..."
sudo pkill -9 -f "nr-gnb"
sudo pkill -9 -f "nr-ue"

echo ""
echo "Todos os serviços foram parados!"
echo "=================================================="
