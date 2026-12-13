# Projeto 02 - Docker com Vagrant e Ansible

Provisionamento automatizado de infraestrutura como código (IaC) para a disciplina de Administração de Sistemas Abertos (IFPB).

## Arquitetura
- **Vagrant:** Cria uma VM `debian/bookworm64` no VirtualBox com IP privado.
- **Ansible:** Atualiza o sistema, instala Docker/Docker Compose e sobe os containers.
- **Docker Compose:** Orquestra WordPress (`webserver`), MySQL (`database`) e Nginx como proxy reverso L4 (`webproxy`) na porta `8080`.

## Como executar:
```bash
vagrant up
