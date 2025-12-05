**Instalar:**

sudo apt update
sudo apt install -y build-essential cmake libsctp-dev libssl-dev libyaml-dev \
iproute2 iptables net-tools curl iputils-ping git


sudo apt install -y mongodb-org
sudo systemctl start mongod
sudo systemctl enable mongod


sudo add-apt-repository ppa:open5gs/latest
sudo apt update
sudo apt install -y open5gs
sudo systemctl stop open5gs-*
sudo systemctl disable open5gs-*


cd ~
git clone https://github.com/aligungr/UERANSIM
cd UERANSIM
make
# Os executáveis (nr-gnb, nr-ue) ficarão em ~/UERANSIM/build/



**Ficheiros: **
Ficheiro             	Função
restart_open5gs.sh	Script Principal: Reinicia tudo (Stop -> Reset -> Setup -> Start). Use este para arrancar.
setup_network.sh	Cria a bridge br-5g, namespaces, IPs e rotas estáticas.
start_open5gs.sh	Inicia os processos do Core (AMF, SMF, UPF, etc.) nos namespaces.
stop_open5gs.sh		Para todos os processos e liberta recursos.
reset_network.sh	Limpa todas as configurações de rede (bridge, interfaces, rotas).
add_subscribers.sh	Adiciona os utilizadores (UE1 e UE2) à base de dados MongoDB.
diagnose.sh		Ferramenta de diagnóstico para verificar se tudo está a correr bem.



**Ficheiros de Configuração (/etc/open5gs/)**
Devem ser copiados para a pasta /etc/open5gs/ antes de iniciar:
Core: amf.yaml, smf.yaml, nssf.yaml, pcf.yaml, upf.yaml, upf2.yaml.
Rádio (UERANSIM): gnb1.yaml, gnb2.yaml, ue1.yaml, ue2.yaml



**Ordem de execução:**
1.
sudo bash stop_open5gs.sh          (caso esteja a correr. melhor fazer)
sudo bash reset_network.sh         (limpar)
sudo bash setup_network.sh
sudo bash start_open5gs.sh

sudo bash addsubscribers.sh

sudo bash diagnose.sh

2. Em outro terminal:
sudo ip netns exec ns-gnb1 /home/$USER/UERANSIM/build/nr-gnb -c /etc/open5gs/gnb1.yaml

3. Em outro terminal:
sudo ip netns exec ns-gnb2 /home/$USER/UERANSIM/build/nr-gnb -c /etc/open5gs/gnb2.yaml

3. Em outro terminal:
sudo ip netns exec ns-gnb1 /home/$USER/UERANSIM/build/nr-ue -c /etc/open5gs/ue1.yaml

4. Em outro terminal:
sudo ip netns exec ns-gnb2 /home/$USER/UERANSIM/build/nr-ue -c /etc/open5gs/ue2.yaml


Testar ping com a internet:

UE1:
sudo ip netns exec ns-gnb1 ping -I uesimtun0 -c 4 8.8.8.8

UE2:
sudo ip netns exec ns-gnb2 ping -I uesimtun0 -c 4 8.8.8.8





