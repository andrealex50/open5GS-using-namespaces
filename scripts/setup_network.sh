#!/bin/bash
# setup_network.sh - Versão Robusta

# ==========================================
# 1. Criar a Bridge Central (Switch Virtual)
# ==========================================
# Tenta limpar a bridge se ela já existir para evitar erros
ip link set br-5g down 2>/dev/null
ip link del br-5g 2>/dev/null

echo "A criar a ponte br-5g (Gateway: 10.100.0.1)..."
ip link add name br-5g type bridge
ip addr add 10.100.0.1/24 dev br-5g
ip link set br-5g up

# ==========================================
# 2. Definição da Função de Criação de NS
# ==========================================
create_ns() {
    NS=$1
    IP=$2
    echo "A configurar namespace $NS com IP $IP..."
    
    # 1. Garantir que o namespace está limpo antes de começar
    ip netns del $NS 2>/dev/null
    ip netns add $NS
    
    # 2. Criar par veth com nomes ÚNICOS para evitar conflitos
    # v-$NS fica no host, p-$NS é o peer temporário
    ip link add v-$NS type veth peer name p-$NS
    
    # 3. Ligar interface do host à bridge
    ip link set v-$NS master br-5g
    ip link set v-$NS up
    
    # 4. Mover o peer ÚNICO para o namespace
    ip link set p-$NS netns $NS
    
    # 5. Renomear para eth0 DENTRO do namespace e configurar IP
    ip netns exec $NS ip link set dev p-$NS name eth0
    ip netns exec $NS ip addr add $IP/24 dev eth0
    ip netns exec $NS ip link set eth0 up
    ip netns exec $NS ip link set lo up
    
    # 6. Definir Gateway
    ip netns exec $NS ip route add default via 10.100.0.1
}

# ==========================================
# 3. Criar Namespaces para o Core 5G
# ==========================================
create_ns ns-nrf  10.100.0.10
create_ns ns-amf  10.100.0.5
create_ns ns-smf  10.100.0.4
create_ns ns-upf1 10.100.0.7
create_ns ns-upf2 10.100.0.8
create_ns ns-udr  10.100.0.20
create_ns ns-udm  10.100.0.12
create_ns ns-pcf  10.100.0.13
create_ns ns-ausf 10.100.0.11
create_ns ns-nssf 10.100.0.14
create_ns ns-bsf  10.100.0.15
create_ns ns-scp  10.100.0.200

# ==========================================
# 4. Criar Namespaces para RAN
# ==========================================
create_ns ns-gnb1 10.100.0.30
create_ns ns-gnb2 10.100.0.31

# ==========================================
# 5. Configuração de NAT e Firewall
# ==========================================
echo "A configurar NAT e encaminhamento..."

sysctl -w net.ipv4.ip_forward=1

# Limpar regras antigas para não acumular
iptables -t nat -F POSTROUTING

# Regras de NAT
iptables -t nat -A POSTROUTING -s 10.100.0.0/24 ! -o br-5g -j MASQUERADE
iptables -t nat -A POSTROUTING -s 10.45.0.0/16 ! -o br-5g -j MASQUERADE
iptables -t nat -A POSTROUTING -s 10.46.0.0/16 ! -o br-5g -j MASQUERADE

# Permitir MongoDB
iptables -D INPUT -i br-5g -p tcp --dport 27017 -j ACCEPT 2>/dev/null
iptables -A INPUT -i br-5g -p tcp --dport 27017 -j ACCEPT

echo "Rede configurada com sucesso!"

# ==========================================
# 6. Configurar ogstun nos UPFs (User Plane)
# ==========================================
# Cria a interface TUN 'ogstun' dentro de ns-upf1 e ns-upf2
# e atribui os gateways das subnets usadas pelos UEs/DNNs.
# Isto resolve erros ogs_tun_write e permite tráfego do UE sair.

configure_ogstun() {
    NS=$1
    echo "A configurar ogstun em $NS..."
    # Apagar se existir
    ip netns exec $NS ip link del ogstun 2>/dev/null
    # Criar TUN
    ip netns exec $NS ip tuntap add name ogstun mode tun
    # Endereços para DNNs configurados no SMF
    ip netns exec $NS ip addr add 10.45.0.1/16 dev ogstun
    ip netns exec $NS ip addr add 10.46.0.1/16 dev ogstun
    ip netns exec $NS ip link set ogstun up
    # Encaminhamento dentro do namespace (melhora performance de retorno)
    ip netns exec $NS sysctl -w net.ipv4.ip_forward=1 >/dev/null
}

# Aplicar aos dois UPFs
configure_ogstun ns-upf1
configure_ogstun ns-upf2

echo "Interfaces ogstun configuradas nos UPFs."


# ==========================================
# 7. Configurar Rotas de Retorno no Host
# ==========================================
echo "A adicionar rotas estáticas para os UEs..."
# O "2>/dev/null || true" serve para não dar erro se a rota já existir
ip route add 10.45.0.0/16 via 10.100.0.7 2>/dev/null || echo " Rota 10.45.x.x já existia."
ip route add 10.46.0.0/16 via 10.100.0.8 2>/dev/null || echo " Rota 10.46.x.x já existia."