#!/bin/bash

# Função para iniciar NF com espera e logs
iniciar_nf() {
    NAMESPACE=$1
    DAEMON=$2
    CONFIG=$3
    NOME=$4
    DELAY=${5:-10}  # Delay personalizado, padrão 10s

    echo "-----------------------------------------------------"
    echo ">> A preparar para iniciar: $NOME ($DAEMON)"
    echo ">> Namespace: $NAMESPACE | Config: $CONFIG"
    echo ">> A aguardar $DELAY segundos para estabilização..."
    
    echo ">> A EXECUTAR: $DAEMON..."
    sudo ip netns exec $NAMESPACE $DAEMON -c $CONFIG >> /var/log/open5gs/startup.log 2>&1 &
    PID=$!
    
    sleep $DELAY
    
    if ps -p $PID > /dev/null 2>&1; then
        echo "$NOME iniciado com sucesso (PID: $PID)"
    else
        echo "$NOME pode ter falhado - verificar logs"
    fi
    echo "-----------------------------------------------------"
    echo ""
}

# Aguarda que um host:porta TCP fique disponível (usa /dev/tcp)
wait_tcp() {
    HOST=$1
    PORT=$2
    NAME=$3
    TIMEOUT=${4:-30}
    echo "A aguardar $NAME em $HOST:$PORT (até $TIMEOUT s)..."
    for i in $(seq 1 $TIMEOUT); do
        if (echo > /dev/tcp/$HOST/$PORT) >/dev/null 2>&1; then
            echo "$NAME disponível."
            return 0
        fi
        sleep 1
    done
    echo "Timeout ao aguardar $NAME em $HOST:$PORT"
    return 1
}

echo "====================================================="
echo "   INICIANDO O CORE OPEN5GS (COM DELAYS OTIMIZADOS)"
echo "====================================================="

# ===========================================================
# GRUPO 1: Infraestrutura e Repositório de Dados
# (Fundamentais para que os outros serviços se registem)
# ===========================================================
echo "### GRUPO 1: Infraestrutura e Dados ###"

iniciar_nf "ns-nrf" "open5gs-nrfd" "/etc/open5gs/nrf.yaml" "NRF (Network Repository Function)" 12

# Garantir que o NRF (SBI) está a ouvir antes dos restantes
wait_tcp 10.100.0.10 7777 "NRF (SBI)" 40

iniciar_nf "ns-scp" "open5gs-scpd" "/etc/open5gs/scp.yaml" "SCP (Service Communication Proxy)" 8

# Garantir que o MongoDB está disponível antes do UDR
wait_tcp 10.100.0.1 27017 "MongoDB" 40

iniciar_nf "ns-udr" "open5gs-udrd" "/etc/open5gs/udr.yaml" "UDR (Unified Data Repository)" 10

# ===========================================================
# GRUPO 2: Lógica de Dados, Autenticação e Políticas
# (Precisam do UDR e NRF prontos)
# ===========================================================
echo "### GRUPO 2: Dados, Autenticação e Slicing ###"

iniciar_nf "ns-udm" "open5gs-udmd" "/etc/open5gs/udm.yaml" "UDM (Unified Data Management)" 10
iniciar_nf "ns-ausf" "open5gs-ausfd" "/etc/open5gs/ausf.yaml" "AUSF (Authentication Server)" 8
## NSSF ativado para seleção de fatias (slice1 e slice2)
iniciar_nf "ns-nssf" "open5gs-nssfd" "/etc/open5gs/nssf.yaml" "NSSF (Network Slice Selection)" 8
## PCF ativo com políticas para slice1 e slice2
iniciar_nf "ns-pcf" "open5gs-pcfd" "/etc/open5gs/pcf.yaml" "PCF (Policy Control Function)" 10
## BSF desativado (não necessário para registo)
# iniciar_nf "ns-bsf" "open5gs-bsfd" "/etc/open5gs/bsf.yaml" "BSF (Binding Support Function)" 8

# ===========================================================
# GRUPO 3: User Plane (UPFs)
# (Caminho dos dados - Slicing)
# ===========================================================
echo "### GRUPO 3: User Plane (UPFs) ###"

iniciar_nf "ns-upf1" "open5gs-upfd" "/etc/open5gs/upf.yaml" "UPF 1 (Slice Internet)" 12
iniciar_nf "ns-upf2" "open5gs-upfd" "/etc/open5gs/upf2.yaml" "UPF 2 (Slice IMS/Serviços)" 12

# Verificar se os UPFs estão a ouvir na porta PFCP 8805
echo "A verificar disponibilidade dos UPFs..."
sleep 5

UPF1_READY=0
UPF2_READY=0

for i in {1..10}; do
    if sudo ip netns exec ns-upf1 ss -uln | grep 8805 > /dev/null 2>&1; then
        UPF1_READY=1
        echo "UPF1 PFCP ativo (8805)"
        break
    fi
    echo "A aguardar UPF1... tentativa $i/10"
    sleep 2
done

for i in {1..10}; do
    if sudo ip netns exec ns-upf2 ss -uln | grep 8805 > /dev/null 2>&1; then
        UPF2_READY=1
        echo "UPF2 PFCP ativo (8805)"
        break
    fi
    echo "A aguardar UPF2... tentativa $i/10"
    sleep 2
done

if [ $UPF1_READY -eq 0 ] || [ $UPF2_READY -eq 0 ]; then
    echo "AVISO: Nem todos os UPFs responderam - SMF pode falhar ao associar"
fi
echo ""

# ===========================================================
# GRUPO 4: Controlo e Acesso
# (Ligação ao rádio e gestão de sessões)
# ===========================================================
echo "### GRUPO 4: Controlo e Acesso ###"

# Aguardar mais tempo antes de iniciar o SMF (crítico!)
echo "A aguardar 5 segundos adicionais antes de iniciar SMF..."
sleep 5

iniciar_nf "ns-smf" "open5gs-smfd" "/etc/open5gs/smf.yaml" "SMF (Session Management)" 15

# On the host (not in a netns)
if ip link show ogstun >/dev/null 2>&1; then
  sudo ip addr add 10.45.0.1/16 dev ogstun 2>/dev/null
  sudo ip addr add 10.46.0.1/16 dev ogstun 2>/dev/null
fi

# Também configurar o ogstun dentro dos namespaces dos UPFs
if sudo ip netns exec ns-upf1 ip link show ogstun >/dev/null 2>&1; then
    sudo ip netns exec ns-upf1 ip addr add 10.45.0.1/16 dev ogstun 2>/dev/null
    sudo ip netns exec ns-upf1 ip link set ogstun up 2>/dev/null
fi
if sudo ip netns exec ns-upf2 ip link show ogstun >/dev/null 2>&1; then
    sudo ip netns exec ns-upf2 ip addr add 10.46.0.1/16 dev ogstun 2>/dev/null
    sudo ip netns exec ns-upf2 ip link set ogstun up 2>/dev/null
fi

iniciar_nf "ns-amf" "open5gs-amfd" "/etc/open5gs/amf.yaml" "AMF (Access Management)" 12

echo "====================================================="
echo "   TODOS OS COMPONENTES FORAM INICIADOS!"
echo ""
echo "VERIFICAÇÃO FINAL:"
echo "   • Logs SMF: sudo ip netns exec ns-smf tail -f /var/log/open5gs/smf.log"
echo "   • Logs AMF: sudo ip netns exec ns-amf tail -f /var/log/open5gs/amf.log"
echo "   • Processos: ps aux | grep open5gs"
echo "====================================================="
echo "   Para ver o AMF: sudo ip netns exec ns-amf tail -f /var/log/open5gs/amf.log"
echo "====================================================="