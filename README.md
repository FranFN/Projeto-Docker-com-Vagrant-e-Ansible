# Projeto 02 — Orquestração de Containers Docker com Vagrant e Ansible

**Instituição:** Instituto Federal da Paraíba (IFPB) — Campus João Pessoa  
**Curso / Disciplina:** Administração de Sistemas Abertos  
**Professor:** Leonidas Lima  
**Período Letivo:** 2026.2  

## Integrantes da Equipe

* **Francisco Farias do Nascimento** — Matrícula: `20251380001`
* **Kalel Aleksander Nery Bezerra** — Matrícula: `20251380030`

---

## Sumário

1. [Visão Geral do Projeto](#visão-geral-do-projeto)
2. [Arquitetura e Topologia de Rede](#arquitetura-e-topologia-de-rede)
3. [Detalhamento da Máquina Virtual e Containers](#detalhamento-da-máquina-virtual-e-containers)
4. [Estrutura do Repositório e Função de Cada Arquivo](#estrutura-do-repositório-e-função-de-cada-arquivo)
5. [Pré-requisitos do Ambiente Host](#pré-requisitos-do-ambiente-host)
6. [Configuração de Variáveis de Ambiente (`.env`)](#configuração-de-variáveis-de-ambiente-env)
7. [Passo a Passo para Execução](#passo-a-passo-para-execução)
8. [Guia de Validação e Testes dos Serviços](#guia-de-validação-e-testes-dos-serviços)
9. [Comandos Úteis de Gerenciamento](#comandos-úteis-de-gerenciamento)

---

## Visão Geral do Projeto

Este projeto implementa o provisionamento automatizado de uma pilha de aplicação web conteinerizada utilizando princípios de **Infraestrutura como Código (IaC)**, **Gerência de Configuração** e **Orquestração de Containers**.

A solução integra três camadas de automação:

* **Vagrant + VirtualBox:** Orquestra a criação da máquina virtual base **Debian 12 (`debian/bookworm64`)** com hostname `francisco.kalel`, alocação de memória RAM, configuração de rede privada com IP fixo e disparo automático do provisionamento.
* **Ansible:** Realiza a preparação idempotente do sistema operacional, configura o repositório oficial do Docker (via chave GPG), instala o **Docker Engine** e o plugin **Docker Compose**, ajusta permissões do usuário `vagrant`, transfere os manifestos para `/opt/wordpress` e inicializa os serviços.
* **Docker Compose + Nginx Customizado:** Orquestra uma arquitetura multicontainer isolada em rede *bridge* (`wordpress`), composta por banco de dados **MySQL 8.0**, aplicação **WordPress** com persistência em volumes nomeados e um **Proxy Reverso de Camada 4 (TCP)** baseado em Nginx escutando na porta `8080`.

---

## Arquitetura e Topologia de Rede

O acesso externo ocorre pela rede privada *Host-Only* do VirtualBox no endereço **`192.168.56.110`**, enquanto a comunicação entre os containers ocorre de forma isolada através da rede Docker interna (`wordpress` — driver `bridge`), expondo apenas a porta **`8080`** pelo proxy reverso.

```text
               [ Host Linux / VirtualBox: vboxnet0 ]
                      Rede Privada: 192.168.56.0/24
                                   │
                        Acesso HTTP: :8080
                                   ▼
┌─────────────────────────────────────────────────────────────────────┐
│               VM: francisco.kalel (Debian 12 Bookworm)              │
│                        IP Privado: 192.168.56.110                   │
│                                                                     │
│  ┌───────────────────────────────────────────────────────────────┐  │
│  │                 Rede Docker Bridge: wordpress                 │  │
│  │                                                               │  │
│  │   ┌───────────────────┐  TCP :80   ┌──────────────────────┐   │  │
│  │   │     webproxy      │ ─────────► │      webserver       │   │  │
│  │   │  (Nginx L4 Proxy) │            │  (WordPress Latest)  │   │  │
│  │   │   Porta 8080:8080 │            │   Volume: app        │   │  │
│  │   └───────────────────┘            └──────────┬───────────┘   │  │
│  │                                               │               │  │
│  │                                          TCP :3306            │  │
│  │                                               ▼               │  │
│  │                                    ┌──────────────────────┐   │  │
│  │                                    │       database       │   │  │
│  │                                    │     (MySQL 8.0)      │   │  │
│  │                                    │   Volume: my         │   │  │
│  │                                    └──────────────────────┘   │  │
│  └───────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────┘
```

### Resumo da Infraestrutura e Serviços

| Componente | Tipo | Imagem / Box | Endereço / Porta | Persistência / Recursos | Papel na Arquitetura |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **`francisco.kalel`** | VM (VirtualBox) | `debian/bookworm64` | `192.168.56.110` | 1024 MB RAM | Hospedeiro Docker provisionado via Ansible |
| **`webproxy`** | Container Docker | `ceboladequeijo/nginx-proxy:latest` | `0.0.0.0:8080 -> 8080/tcp` | Stateless (`restart: always`) | Proxy reverso TCP (Camada 4) para o WordPress |
| **`webserver`** | Container Docker | `wordpress:latest` | `80/tcp` (rede interna) | Volume `app` (`/var/www/html`) | Aplicação CMS WordPress |
| **`database`** | Container Docker | `mysql:8.0` | `3306/tcp` (rede interna) | Volume `my` (`/var/lib/mysql`) | Banco de dados relacional do WordPress |

---

## Detalhamento da Máquina Virtual e Containers

### 1. Máquina Virtual Host (`francisco.kalel`)

* **Sistema Base:** Debian 12 Bookworm (`debian/bookworm64`) com 1024 MB de RAM.
* **Política de Chaves e Plugins:** Mantém a chave insegura padrão do Vagrant (`config.ssh.insert_key = false`) e desativa atualizações automáticas do plugin `vagrant-vbguest` para agilizar o *boot*.
* **Provisionamento Docker (via Ansible):**
  * Atualização completa dos pacotes (`update_cache: yes`, `upgrade: dist`).
  * Instalação de dependências (`ca-certificates`, `curl`, `gnupg`), importação da chave GPG oficial em `/etc/apt/keyrings/docker.asc` e adição do repositório `docker.list` para `bookworm`.
  * Instalação do `docker-ce`, `docker-ce-cli`, `containerd.io`, `docker-buildx-plugin` e `docker-compose-plugin`.
  * Inclusão do usuário `vagrant` no grupo `docker` e habilitação do daemon `docker` no *boot*.
  * Criação do diretório de trabalho `/opt/wordpress`, cópia dos arquivos `docker-compose.yml` (`0644`) e `.env` (`0600`) e execução de `docker compose up -d`.

---

### 2. Proxy Reverso L4 (`webproxy`)

* **Imagem Customizada:** Construída a partir de `nginx:latest` (publicada como `ceboladequeijo/nginx-proxy:latest`).
* **Ferramentas de Diagnóstico:** Inclui os utilitários `iputils-ping` e `curl` instalados diretamente na imagem para testes de conectividade interna na rede Docker.
* **Load Balance / Proxy TCP (Camada 4):** Utiliza o módulo `stream` do Nginx (`/etc/nginx/nginx.conf`) para encaminhar conexões TCP recebidas na porta **`8080`** diretamente para o upstream `webserver:80`, sem necessidade de expor o container do WordPress ao host.

---

### 3. Aplicação Web (`webserver`)

* **Imagem Oficial:** `wordpress:latest`.
* **Orquestração e Dependência:** Configurado com `depends_on: database` e política `restart: always`.
* **Conexão com Banco:** Recebe via variáveis de ambiente (`WORDPRESS_DB_HOST`, `WORDPRESS_DB_USER`, `WORDPRESS_DB_PASSWORD`, `WORDPRESS_DB_NAME`) os parâmetros de acesso ao host `database:3306`.
* **Persistência:** Monta o volume nomeado `app` em `/var/www/html`, preservando temas, plugins e uploads mesmo após recriação dos containers.

---

### 4. Banco de Dados (`database`)

* **Imagem Oficial:** `mysql:8.0`.
* **Segurança e Inicialização:** Inicializado com as credenciais definidas no arquivo `.env` (`MYSQL_DATABASE`, `MYSQL_USER`, `MYSQL_PASSWORD`, `MYSQL_ROOT_PASSWORD`).
* **Persistência:** Monta o volume nomeado `my` em `/var/lib/mysql` para garantir a integridade dos dados armazenados.

---

## Estrutura do Repositório e Função de Cada Arquivo

```text
Projeto-02-Docker-Vagrant-Ansible/
├── .env                       # (Necessário criar localmente antes do vagrant up)
├── Dockerfile
├── README.md
├── Vagrantfile
├── docker-compose.yml
└── playbook_ansible.yml
```

### Descrição Detalhada dos Arquivos

* **`Vagrantfile`**
  * **Função:** Define a infraestrutura virtualizada e o gatilho de automação.
  * **O que faz:** Instancia a box `debian/bookworm64` com hostname `francisco.kalel`, configura `1024 MB` de memória no VirtualBox, atribui o IP estático `192.168.56.110` na rede privada e executa o provisionador `ansible` apontando para `playbook_ansible.yml`.

* **`playbook_ansible.yml`**
  * **Função:** Automação da configuração do servidor e implantação da stack.
  * **O que faz:** Atualiza o sistema Debian, configura o repositório oficial do Docker, instala o Docker Engine e o Docker Compose Plugin, gerencia permissões do usuário `vagrant`, cria `/opt/wordpress`, copia `docker-compose.yml` e `.env` (com permissão restrita `0600`) e sobe os containers em modo *detached* (`docker compose up -d`).

* **`docker-compose.yml`**
  * **Função:** Definição declarativa dos serviços, redes e volumes Docker.
  * **O que faz:** Orquestra os containers `database` (`mysql:8.0`), `webserver` (`wordpress:latest`) e `webproxy` (`ceboladequeijo/nginx-proxy:latest`), interligando-os pela rede *bridge* `wordpress`, gerenciando os volumes persistentes `app` e `my` e mapeando a porta `8080:8080`.

* **`Dockerfile`**
  * **Função:** Receita de construção da imagem customizada do proxy reverso (`ceboladequeijo/nginx-proxy:latest`).
  * **O que faz:** Parte da imagem `nginx:latest`, instala `iputils-ping` e `curl`, sobrescreve o `/etc/nginx/nginx.conf` com uma configuração de proxy TCP (`stream`) redirecionando a porta `8080` para `webserver:80` e expõe a porta `8080`.

* **`README.md`**
  * **Função:** Documentação técnica do projeto contendo arquitetura, topologia, detalhamento dos serviços, instruções de implantação e guia de validação.

---

## Pré-requisitos do Ambiente Host

Para executar este projeto, o sistema hospedeiro deve possuir:

* **VirtualBox** (com interface de rede Host-Only configurada para a sub-rede `192.168.56.0/24`)
* **Vagrant** (versão `2.3` ou superior)
* **Ansible** (instalado localmente no host para execução do provisionador `ansible`)

---

## Configuração de Variáveis de Ambiente (`.env`)

O `playbook_ansible.yml` copia o arquivo `.env` da raiz do projeto para `/opt/wordpress/.env` dentro da VM. Antes de iniciar o ambiente, certifique-se de que o arquivo `.env` exista na raiz do repositório com as seguintes variáveis definidas:

```env
DATABASE_DB_NAME=wordpress
DATABASE_USER_NAME=wp_user
DATABASE_USER_PWD=wp_password_segura
DATABASE_ROOT_PWD=root_password_segura
```

---

## Passo a Passo para Execução

### 1. Clonar o repositório e preparar o `.env`

```bash
git clone <URL_DO_REPOSITORIO>
cd <DIRETORIO_DO_PROJETO>
```

Crie o arquivo `.env` conforme indicado na seção anterior.

### 2. Iniciar e provisionar a infraestrutura

```bash
vagrant up
```

> **Nota:** Durante a execução do `vagrant up`, o Vagrant criará a VM `francisco.kalel` e executará automaticamente o `playbook_ansible.yml`, que instalará o Docker, baixará as imagens (`mysql:8.0`, `wordpress:latest`, `ceboladequeijo/nginx-proxy:latest`) e iniciará os três containers.

### 3. Acessar a aplicação WordPress

Abra o navegador no computador hospedeiro e acesse:

* **URL de Acesso (via Proxy Nginx L4):** `http://192.168.56.110:8080`

A tela inicial de instalação do WordPress será exibida, confirmando a comunicação funcional entre **Host → `webproxy` (:8080) → `webserver` (:80) → `database` (:3306)**.

---

## Guia de Validação e Testes dos Serviços

Acesse a VM via `vagrant ssh` e execute os comandos abaixo para auditar o ambiente:

| Componente / Teste | Onde Executar | Comando de Verificação | Comportamento Esperado |
| :--- | :--- | :--- | :--- |
| **Status dos Containers** | VM (`vagrant ssh`) | `docker ps` | Exibe `webproxy`, `webserver` e `database` com status `Up` |
| **Volumes Persistentes** | VM (`vagrant ssh`) | `docker volume ls` | Lista os volumes `wordpress_app` e `wordpress_my` |
| **Rede Bridge Interna** | VM (`vagrant ssh`) | `docker network inspect wordpress` | Mostra os 3 containers conectados na mesma rede bridge |
| **Ferramentas no Proxy** | VM (`vagrant ssh`) | `docker exec webproxy ping -c 2 webserver` | Responde com sucesso aos pacotes ICMP internos |
| **Proxy Reverso L4** | Host ou VM | `curl -I http://192.168.56.110:8080` | Retorna cabeçalho HTTP (`200 OK` ou `302 Found` para `wp-admin/install.php`) |
| **Configuração Nginx** | VM (`vagrant ssh`) | `docker exec webproxy cat /etc/nginx/nginx.conf` | Exibe o bloco `stream` encaminhando `8080` para `webserver:80` |
| **Logs do Banco de Dados** | VM (`vagrant ssh`) | `docker logs database --tail 20` | Exibe `ready for connections` na porta `3306` |

---

## Comandos Úteis de Gerenciamento

```bash
# Verificar o status da máquina virtual
vagrant status

# Acessar o terminal da VM via SSH
vagrant ssh

# Reexecutar apenas o playbook Ansible (validar idempotência)
vagrant provision

# Gerenciar os containers diretamente dentro da VM
cd /opt/wordpress && docker compose ps
cd /opt/wordpress && docker compose logs -f

# Desligar a VM preservando discos e volumes Docker
vagrant halt

# Remover completamente a VM do VirtualBox
vagrant destroy -f
```
