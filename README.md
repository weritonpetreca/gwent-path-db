# Witcher's Path DB - A Modern PostgreSQL Showcase

![PostgreSQL](https://img.shields.io/badge/PostgreSQL-16-336791?style=for-the-badge&logo=postgresql&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-Compose-2496ED?style=for-the-badge&logo=docker&logoColor=white)
![Grafana](https://img.shields.io/badge/Grafana-Monitoring-F46800?style=for-the-badge&logo=grafana&logoColor=white)
![E-book](https://img.shields.io/badge/E--book-Grimório_do_Bruxo-8A2BE2?style=for-the-badge&logo=read-the-docs&logoColor=white)

Um banco de dados robusto e rico em funcionalidades, projetado para gerenciar contratos de bruxo, bestiário e atividades da escola. Este projeto serve como uma vitrine prática para recursos avançados do PostgreSQL 16, totalmente orquestrado com Docker para uma configuração e implantação simplificadas.

---

## 📖 O Grimório do Bruxo (E-book)

Este repositório inclui um e-book completo, o **"Grimório do Bruxo de Dados"**, que serve como um guia detalhado de todo o projeto. Ele explica:

*   O **"porquê"** por trás de cada decisão de design.
*   Conceitos teóricos de forma prática e com analogias do universo Witcher.
*   Um guia passo a passo para testar todas as funcionalidades implementadas.

➡️ **[Leia o E-book completo aqui](./EBOOK.md)**

---

## ✨ Funcionalidades Principais

- **PostgreSQL 16 Avançado**: Utiliza particionamento de tabelas, Row-Level Security (RLS), auditoria detalhada e otimização de performance com índices.
- **Totalmente Containerizado**: A stack completa (PostgreSQL, pgAdmin, Grafana) é gerenciada pelo Docker Compose para uma configuração com um único comando.
- **Inicialização Automática**: O esquema do banco de dados, as roles de segurança e os dados iniciais são provisionados automaticamente na primeira execução. Nenhuma configuração manual é necessária.
- **Controle de Acesso Baseado em Roles (RBAC)**: Roles pré-configuradas (`role_leitor`, `role_editor`, `role_admin`) para demonstrar segurança granular.
- **Segurança em Camadas**: Utiliza funções `SECURITY DEFINER` e triggers para monitorar atividades suspeitas e proteger contra SQL Injection em nível de banco de dados.
- **Monitoramento e Gestão**: Inclui o pgAdmin para administração do banco de dados e o Grafana para a criação de dashboards de monitoramento.

## 🛠️ Tech Stack

- **Banco de Dados**: PostgreSQL 16
- **Orquestração**: Docker & Docker Compose
- **Gerenciamento de DB**: pgAdmin 4
- **Monitoramento**: Grafana

## ⚙️ Pré-requisitos

- Docker
- Docker Compose (geralmente incluído na instalação do Docker Desktop)

## 🚀 Início Rápido


1. **Clone o repositório**
   Clone este repositório para a sua máquina local.

2. **Suba os Contêineres**
   Na raiz do projeto, execute o seguinte comando:
   ```bash
   docker compose up -d
   ```
   Este comando irá construir as imagens, criar os contêineres e inicializar automaticamente o banco de dados com todos os esquemas, roles e dados. A primeira execução pode levar alguns minutos.

## 🖥️ Acessando os Serviços

Após os contêineres estarem em execução, você pode acessar os serviços no seu navegador:

### pgAdmin 4 (Gerenciamento do Banco de Dados)
*   **URL**: <http://localhost:5050>
*   **Login**: `admin@witcher.com` / `admin`

*   **Conexão Automática**: O servidor `Witcher DB Docker` aparecerá na lista e se conectará automaticamente, sem a necessidade de inserir a senha.

### Grafana (Monitoramento)
*   **URL**: <http://localhost:3000>
*   **Login**: `admin` / `admin`

*   **Fonte de Dados**: A conexão com o PostgreSQL já estará configurada automaticamente como `Witcher PostgreSQL`. Você pode ir direto para a criação de dashboards.

---

## 📁 Estrutura do Projeto

```
.
├── init-db/              # Scripts SQL para inicialização automática do DB
│   ├── 01_schema.sql     # Cria esquemas, tabelas e funções
│   ├── 02_security.sql   # Cria roles e políticas de segurança (RLS)
│   └── 03_data_seed.sql  # Insere os dados iniciais
├── grafana-provisioning/ # Configuração automática do Grafana
│   └── datasources/
│       └── datasources.yml
├── pgadmin/
│   ├── pgpass              # Senha para conexão automática do pgAdmin
│   └── servers.json      # Define a conexão automática do pgAdmin
├── .gitignore            # Arquivo para ignorar arquivos não versionados
├── docker-compose.yml    # Define e orquestra todos os serviços
├── EBOOK.md              # Guia completo do projeto
└── README.md             # Você está aqui
```
```mermaid
graph TD
    subgraph "Witcher's Path DB"
        direction LR
        subgraph "init-db"
            direction TB
            i_schema["01_schema.sql"]
            i_security["02_security.sql"]
            i_seed["03_data_seed.sql"]
        end

        subgraph "grafana-provisioning"
            direction TB
            g_ds["datasources.yml"]
        end

        subgraph "pgadmin"
            direction TB
            p_servers["servers.json"]
            p_pgpass["pgpass"]
        end

        d_compose["docker-compose.yml"]
        ebook["EBOOK.md"]
        readme["README.md"]
        gitignore[".gitignore"]
    end

    d_compose -->|"orquestra e provisiona"| i_schema
    d_compose --> i_security
    d_compose --> i_seed
    d_compose --> g_ds
    d_compose --> p_servers
    d_compose --> p_pgpass

    readme -.->|"documenta em"| ebook

```

---

##  troubleshoot 💡 Solução de Problemas e Dicas

*   **Conexão via Host**: Se desejar conectar-se ao banco de dados diretamente da sua máquina local (fora do Docker) usando uma ferramenta como `psql`, use a porta `5433`.
    ```sh
    psql -h localhost -p 5433 -U postgres -d postgres
    ```
*   **Codificação de Caracteres no Windows**: Caso encontre erros de codificação (com acentos) ao usar o `psql` no Windows, defina a variável de ambiente do cliente antes de conectar:
    *   **PowerShell**: `$env:PGCLIENTENCODING="UTF8"`
    *   **CMD**: `SET PGCLIENTENCODING=UTF8`
*   **Verificando Logs**: Se algo der errado durante a inicialização, o primeiro lugar para procurar pistas é nos logs do contêiner do PostgreSQL:
    ```sh
    docker logs witcher_postgres_v2
    ```

---

## 🗺️ Próximos Passos

*   **API REST**: Desenvolver uma API (Angular/Java) que se conecta ao banco de dados utilizando a role `app_witcher_api` para interagir com os dados de forma segura.
*   **Backups Automatizados**: Implementar uma estratégia de backup robusta utilizando ferramentas como `pgBackRest` ou `wal-g` para garantir a recuperação de desastres.
*   **Monitoramento Avançado**: Conectar o Grafana a uma fonte de dados Prometheus, exportando métricas do PostgreSQL com o `pg_exporter` para criar alertas e dashboards em tempo real.