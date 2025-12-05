#!/bin/bash
# diagnose.sh - Script de Diagnóstico Completo

echo "=================================================="
echo "  DIAGNÓSTICO DO OPEN5GS - Verificação Profunda"
echo "=================================================="
echo ""

# 1. Verificar MongoDB
echo "### 1. MONGODB ###"
systemctl is-active mongod > /dev/null 2>&1 && echo "✅ MongoDB está ativo" || echo "❌ MongoDB NÃO está ativo"
mongosh --eval "db.stats()" open5gs > /dev/null 2>&1 && echo "✅ MongoDB aceita conexões" || echo "❌ MongoDB não responde"
echo ""

# 2. Verificar Namespaces
echo "### 2. NAMESPACES ###"
for ns in ns-nrf ns-amf ns-smf ns-upf1 ns-upf2 ns-udr ns-udm ns-pcf ns-ausf ns-nssf ns-bsf ns-gnb1 ns-gnb2; do
    if ip netns list | grep -q $ns; then
        echo "✅ $ns existe"
    else
        echo "❌ $ns NÃO existe"
    fi
done
echo ""

# 3. Verificar Processos Open5GS
echo "### 3. PROCESSOS OPEN5GS ###"
ps aux | grep "open5gs-[a-z]*d" | grep -v grep | awk '{print "✅ " $11 " (PID " $2 ")"}'
echo ""

# 4. Verificar Portas (SBI, PFCP, NGAP)
echo "### 4. PORTAS CRÍTICAS ###"
echo "--- NRF (SBI 7777) ---"
sudo ip netns exec ns-nrf ss -tlnp | grep 7777 > /dev/null && echo "✅ NRF escuta em 7777" || echo "❌ NRF não escuta"

echo "--- AMF (NGAP 38412 SCTP e SBI 7777 TCP) ---"
# NGAP usa SCTP, não TCP!
sudo ip netns exec ns-amf ss -Slnp 2>/dev/null | grep 38412 > /dev/null && echo "✅ AMF NGAP escuta em SCTP 38412" || echo "❌ AMF NGAP não escuta em SCTP"
sudo ip netns exec ns-amf ss -tlnp | grep 7777 > /dev/null && echo "✅ AMF SBI escuta em TCP 7777" || echo "❌ AMF SBI não escuta"

echo "--- SMF (PFCP e SBI) ---"
sudo ip netns exec ns-smf ss -tlnp | grep 7777 > /dev/null && echo "✅ SMF SBI escuta em 7777" || echo "❌ SMF SBI não escuta"
sudo ip netns exec ns-smf ss -ulnp | grep 8805 > /dev/null && echo "✅ SMF PFCP escuta em 8805" || echo "❌ SMF PFCP não escuta"

echo "--- UPF1 (PFCP 8805) ---"
sudo ip netns exec ns-upf1 ss -ulnp | grep 8805 > /dev/null && echo "✅ UPF1 escuta em 8805" || echo "❌ UPF1 não escuta"

echo "--- UPF2 (PFCP 8805) ---"
sudo ip netns exec ns-upf2 ss -ulnp | grep 8805 > /dev/null && echo "✅ UPF2 escuta em 8805" || echo "❌ UPF2 não escuta"
echo ""

# 5. Verificar Conectividade Inter-Namespace
echo "### 5. CONECTIVIDADE REDE ###"
echo "--- SMF -> UPF1 ---"
sudo ip netns exec ns-smf ping -c 1 -W 1 10.100.0.7 > /dev/null 2>&1 && echo "✅ SMF pinga UPF1" || echo "❌ SMF não alcança UPF1"

echo "--- SMF -> UPF2 ---"
sudo ip netns exec ns-smf ping -c 1 -W 1 10.100.0.8 > /dev/null 2>&1 && echo "✅ SMF pinga UPF2" || echo "❌ SMF não alcança UPF2"

echo "--- AMF -> NRF ---"
sudo ip netns exec ns-amf ping -c 1 -W 1 10.100.0.10 > /dev/null 2>&1 && echo "✅ AMF pinga NRF" || echo "❌ AMF não alcança NRF"

echo "--- GNB1 -> AMF ---"
sudo ip netns exec ns-gnb1 ping -c 1 -W 1 10.100.0.5 > /dev/null 2>&1 && echo "✅ GNB1 pinga AMF" || echo "❌ GNB1 não alcança AMF"
echo ""

# 6. Verificar Logs de Erros Críticos
echo "### 6. ERROS NOS LOGS (Últimas 10 linhas) ###"
echo "--- SMF ---"
sudo ip netns exec ns-smf tail -n 10 /var/log/open5gs/smf.log 2>/dev/null | grep -i "error\|warn" || echo "Sem erros recentes"

echo ""
echo "--- AMF ---"
sudo ip netns exec ns-amf tail -n 10 /var/log/open5gs/amf.log 2>/dev/null | grep -i "error\|warn" || echo "Sem erros recentes"

echo ""
echo "--- AMF: Últimas 3 linhas completas ---"
sudo ip netns exec ns-amf tail -n 3 /var/log/open5gs/amf.log 2>/dev/null || echo "Sem logs disponíveis"
echo ""

# 7. Verificar Subscribers no MongoDB
echo "### 7. SUBSCRIÇÕES NO MONGODB ###"
COUNT=$(mongosh open5gs --quiet --eval "db.subscribers.countDocuments({})")

# Verifica se o valor de COUNT é um número maior que zero
if [ "$COUNT" -gt 0 ] 2>/dev/null; then
    echo "Total de subscribers: $COUNT"
    echo "Lista de IMSIs:"
    mongosh open5gs --quiet --eval "db.subscribers.find({}, {imsi: 1, _id: 0}).forEach(printjson)" | grep imsi
else
    echo "Total de subscribers: 0" 
    echo "⚠️ Nenhum subscriber registado!"
fi
echo ""

# 8. Verificar Rotas
echo "### 8. ROTAS (ns-smf) ###"
sudo ip netns exec ns-smf ip route
echo ""

# 9. Verificar Portas Detalhadamente (AMF)
echo "### 9. DETALHES AMF ###"
echo "Todas as portas TCP no ns-amf:"
sudo ip netns exec ns-amf ss -tlnp 2>/dev/null | grep -E "LISTEN|State" || echo "Nenhuma porta TCP aberta"
echo ""
echo "Todas as portas SCTP no ns-amf:"
sudo ip netns exec ns-amf ss -Slnp 2>/dev/null | grep -E "LISTEN|State" || echo "Nenhuma porta SCTP aberta"
echo ""

echo "=================================================="
echo "  DIAGNÓSTICO CONCLUÍDO"
echo "=================================================="
