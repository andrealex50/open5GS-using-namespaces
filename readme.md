# Implementação Open5GS + UERANSIM com Namespaces

Este projeto implementa um Core 5G (Open5GS) e simula a Rede de Acesso (UERANSIM) utilizando namespaces Linux para isolamento de rede.

---

## 1. Instalação e Dependências

### Pré-requisitos

Instalação de ferramentas de compilação, bibliotecas de rede e utilitários básicos.

```bash
sudo apt update
sudo apt install -y build-essential cmake libsctp-dev libssl-dev libyaml-dev \
iproute2 iptables net-tools curl iputils-ping git
```

### Base de Dados (MongoDB)

O Open5GS utiliza o MongoDB para armazenar os dados dos subscritores.

```bash
sudo apt install -y mongodb-org
sudo systemctl start mongod
sudo systemctl enable mongod
```

### Open5GS (5G Core)

Instalação a partir do repositório oficial.

> **Nota:** Os serviços do systemd são desativados para permitir a execução manual controlada pelos scripts de gestão.

```bash
sudo add-apt-repository ppa:open5gs/latest
sudo apt update
sudo apt install -y open5gs
sudo systemctl stop open5gs-*
sudo systemctl disable open5gs-*
```

### UERANSIM (Simulador RAN/UE)

Compilação do simulador de rádio.

```bash
cd ~
git clone https://github.com/aligungr/UERANSIM
cd UERANSIM
make
# Os executáveis (nr-gnb, nr-ue) ficarão localizados em ~/UERANSIM/build/
```

---

## 2. Estrutura do Projeto

### Scripts de Automação

Scripts localizados na raiz do projeto para gestão do ciclo de vida da rede.

| Ficheiro | Função |
|----------|--------|
| `restart_open5gs.sh` | Script Principal. Reinicia todo o ambiente (Stop → Reset → Setup → Start). |
| `setup_network.sh` | Cria a bridge br-5g, namespaces (ns-gnb1, ns-gnb2), IPs e rotas estáticas. |
| `start_open5gs.sh` | Inicia os processos do Core (AMF, SMF, UPF, etc.) dentro dos namespaces apropriados. |
| `stop_open5gs.sh` | Termina todos os processos e liberta recursos do sistema. |
| `reset_network.sh` | Limpa as configurações de rede (remove bridge, interfaces virtuais e rotas). |
| `add_subscribers.sh` | Regista os utilizadores (UE1 e UE2) na base de dados MongoDB. |
| `diagnose.sh` | Ferramenta de diagnóstico para verificar o estado dos processos e interfaces. |

### Ficheiros de Configuração

Devem ser copiados para `/etc/open5gs/` antes de iniciar.

- **Core Network:** `amf.yaml`, `smf.yaml`, `nssf.yaml`, `pcf.yaml`, `upf.yaml`, `upf2.yaml`
- **Radio Access Network (UERANSIM):** `gnb1.yaml`, `gnb2.yaml`, `ue1.yaml`, `ue2.yaml`

---

## 3. Guia de Execução

### Passo 1: Inicializar o Core Network

Execute o script de reinício para preparar o ambiente limpo e iniciar os serviços centrais.

```bash
# Opção A: Script tudo-em-um (Recomendado)
sudo bash restart_open5gs.sh

# Opção B: Execução manual passo-a-passo
sudo bash stop_open5gs.sh
sudo bash reset_network.sh
sudo bash setup_network.sh
sudo bash start_open5gs.sh
```

Após iniciar, registe os subscritores e verifique o estado:

```bash
sudo bash add_subscribers.sh
sudo bash diagnose.sh
```

### Passo 2: Iniciar as Estações Base (gNodeB)

Abra terminais separados para visualizar os logs de cada componente.

**Terminal 2 (gNodeB 1):**

```bash
sudo ip netns exec ns-gnb1 /home/$USER/UERANSIM/build/nr-gnb -c /etc/open5gs/gnb1.yaml
```

**Terminal 3 (gNodeB 2):**

```bash
sudo ip netns exec ns-gnb2 /home/$USER/UERANSIM/build/nr-gnb -c /etc/open5gs/gnb2.yaml
```

### Passo 3: Iniciar os Equipamentos de Utilizador (UE)

**Terminal 4 (UE 1 - Conecta ao gNB1):**

```bash
sudo ip netns exec ns-gnb1 /home/$USER/UERANSIM/build/nr-ue -c /etc/open5gs/ue1.yaml
```

**Terminal 5 (UE 2 - Conecta ao gNB2):**

```bash
sudo ip netns exec ns-gnb2 /home/$USER/UERANSIM/build/nr-ue -c /etc/open5gs/ue2.yaml
```

---

## 4. Validação e Testes

Para testar a conectividade de dados (Internet) através da rede 5G simulada, utilize a interface de túnel `uesimtun0` criada dentro dos namespaces.

**Teste de Ping (UE1):**

```bash
sudo ip netns exec ns-gnb1 ping -I uesimtun0 -c 4 8.8.8.8
```

**Teste de Ping (UE2):**

```bash
sudo ip netns exec ns-gnb2 ping -I uesimtun0 -c 4 8.8.8.8
```

---

## 5. Arquitetura do Sistema

```mermaid
flowchart TB
    subgraph Host_Machine ["Host Linux (Infraestrutura)"]
        
        subgraph Bridge_Network ["Rede Bridge (br-5g)"]
            direction TB
            
            subgraph Core_Control_Plane ["5G Core - Control Plane"]
                direction LR
                style Core_Control_Plane fill:#e1f5fe,stroke:#01579b
                
                AMF("AMF<br/>(amf.yaml)"):::nf
                SMF("SMF<br/>(smf.yaml)"):::nf
                NRF("NRF<br/>(nrf.yaml)"):::nf
                PCF("PCF<br/>(pcf.yaml)"):::nf
                AUSF("AUSF<br/>(ausf.yaml)"):::nf
                UDM("UDM<br/>(udm.yaml)"):::nf
                
                NRF --- AMF & SMF & PCF & AUSF & UDM
                AUSF --- UDM
                AMF --- SMF
                AMF --- PCF
            end

            subgraph Databases ["Persistência"]
                MongoDB[("MongoDB<br/>(Subscritores)")]:::db
                UDM -.-> MongoDB
            end
            
            subgraph User_Plane ["User Plane (Data Path)"]
                UPF1("UPF Principal<br/>(upf.yaml)"):::nf
                UPF2("UPF Secundário<br/>(upf2.yaml)"):::nf
            end
        end

        subgraph Namespace_1 ["Namespace: ns-gnb1"]
            style Namespace_1 fill:#fff3e0,stroke:#e65100
            
            GNB1["gNodeB 1<br/>(gnb1.yaml)"]:::ran
            UE1["UE 1<br/>(ue1.yaml)"]:::ue
            Interface_Tun1[["uesimtun0<br/>(IP do UE)"]]:::int
            
            UE1 -- Rádio (Simulado) --> GNB1
            UE1 -.-> Interface_Tun1
        end

        subgraph Namespace_2 ["Namespace: ns-gnb2"]
            style Namespace_2 fill:#fff3e0,stroke:#e65100
            
            GNB2["gNodeB 2<br/>(gnb2.yaml)"]:::ran
            UE2["UE 2<br/>(ue2.yaml)"]:::ue
            Interface_Tun2[["uesimtun0<br/>(IP do UE)"]]:::int
            
            UE2 -- Rádio (Simulado) --> GNB2
            UE2 -.-> Interface_Tun2
        end

    end

    subgraph Internet ["Internet / Data Network"]
        DN((World Wide Web)):::web
    end

    %% Ligações Lógicas (Interfaces 3GPP)
    GNB1 -- "N2 (SCTP)<br/>Control" --> AMF
    GNB2 -- "N2 (SCTP)<br/>Control" --> AMF
    
    GNB1 -- "N3 (GTP-U)<br/>User Data" --> UPF1
    GNB2 -- "N3 (GTP-U)<br/>User Data" --> UPF2
    
    SMF -. "N4 (PFCP)" .- UPF1
    SMF -. "N4 (PFCP)" .- UPF2

    UPF1 -- "N6 (IP)" --> DN
    UPF2 -- "N6 (IP)" --> DN

    %% Estilos
    classDef nf fill:#bbdefb,stroke:#1565c0,color:black,font-weight:bold;
    classDef ran fill:#ffccbc,stroke:#bf360c,color:black,font-weight:bold;
    classDef ue fill:#d1c4e9,stroke:#4527a0,color:black,font-weight:bold;
    classDef db fill:#c8e6c9,stroke:#2e7d32,color:black;
    classDef int fill:#fff9c4,stroke:#fbc02d,color:black,stroke-dasharray: 5 5;
    classDef web fill:#b2ebf2,stroke:#006064,color:black;
```

---

## Legenda da Arquitetura

- **AMF** (Access and Mobility Management Function): Gestão de acessos e mobilidade
- **SMF** (Session Management Function): Gestão de sessões de dados
- **UPF** (User Plane Function): Encaminhamento de tráfego de utilizador
- **NRF** (Network Repository Function): Registo e descoberta de serviços
- **PCF** (Policy Control Function): Controlo de políticas
- **AUSF** (Authentication Server Function): Autenticação de utilizadores
- **UDM** (Unified Data Management): Gestão de dados de subscritores
- **gNodeB**: Estação base 5G
- **UE** (User Equipment): Equipamento do utilizador (smartphone, tablet, etc.)

---

## Notas Importantes

- Os namespaces permitem isolamento completo entre diferentes gNodeBs e UEs
- A interface `uesimtun0` é criada automaticamente pelo UERANSIM quando o UE se conecta com sucesso