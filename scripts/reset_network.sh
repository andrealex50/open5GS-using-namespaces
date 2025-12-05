#!/bin/bash
# reset_network.sh - Limpeza Profunda

echo "A limpar TUDO (Namespaces + Interfaces + Bridge)..."

# Lista de componentes
COMPONENTS=("nrf" "amf" "smf" "upf1" "upf2" "udr" "udm" "pcf" "ausf" "nssf" "bsf" "scp" "gnb1" "gnb2")

# 1. Apagar Namespaces e Interfaces presas no Host
for comp in "${COMPONENTS[@]}"; do
    ns="ns-$comp"
    
    # Apagar o namespace
    sudo ip netns del $ns 2>/dev/null
    
    # IMPORTANTE: Apagar as interfaces veth que ficaram presas no host
    # O erro "File exists" acontece porque estas ainda existem aqui fora
    sudo ip link del v-$ns 2>/dev/null
    sudo ip link del p-$ns 2>/dev/null
    
    # Limpeza de segurança para versões antigas do script
    sudo ip link del v-peer 2>/dev/null 
done

# 2. Apagar a Bridge
sudo ip link set br-5g down 2>/dev/null
sudo ip link del br-5g 2>/dev/null

# 3. Limpar regras de Firewall/NAT
sudo iptables -t nat -F POSTROUTING
sudo iptables -D INPUT -i br-5g -p tcp --dport 27017 -j ACCEPT 2>/dev/null

# 4. Limpar Rotas Estáticas do Host
echo "A limpar rotas antigas..."
ip route del 10.45.0.0/16 2>/dev/null
ip route del 10.46.0.0/16 2>/dev/null

echo "Limpeza profunda concluída! O sistema está limpo."