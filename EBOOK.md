🐺 O Grimório do Bruxo de Dados: Construindo um Banco de Dados PostgreSQL de Elite
---
## Introdução: Forjando a Lâmina de Prata
Bem-vindo, aprendiz de bruxo de dados! Este grimório não contém feitiços para derrotar monstros, mas sim o conhecimento para forjar a mais poderosa das armas no arsenal de um engenheiro de software: um banco de dados robusto, seguro e performático.

Neste guia, vamos dissecar a criação do **Witcher's Path DB**, um banco de dados PostgreSQL 16 projetado para ser o coração de uma aplicação complexa. Mais do que apenas um conjunto de tabelas, este projeto é uma vitrine de boas práticas e funcionalidades avançadas, totalmente automatizado com Docker.

Ao final desta jornada, você não apenas entenderá o código, mas também a filosofia de design por trás dele, capacitando-o a construir suas próprias fortalezas de dados.
---
## Capítulo 1: A Planta da Fortaleza (Design do Schema)

Assim como Vesemir organizou Kaer Morhen em alas específicas (arsenal, biblioteca, laboratório), um banco de dados profissional começa com uma organização lógica através de schemas.

**Conceito-chave:** A separação em schemas (`core`, `audit`, `admin`) previne o caos do schema `public` e estabelece fronteiras claras de responsabilidade.

* `core`: Contém as tabelas de negócio, o coração da aplicação. O arsenal.
* `audit`: Armazena os registros históricos de todas as alterações. A biblioteca.
* `admin`: Guarda as ferramentas e rotinas de manutenção. O laboratório de alquimia.

### As Tabelas Principais (`core`)

O arquivo `01_schema.sql` é a planta da nossa fortaleza.
```sql
-- Tabela ALDEIA
CREATE TABLE IF NOT EXISTS core.aldeia (
    id_aldeia       BIGSERIAL PRIMARY KEY,
    nome            VARCHAR(80) NOT NULL UNIQUE,
    ...
);

-- Tabela MONSTRO
CREATE TABLE IF NOT EXISTS core.monstro (
    id_monstro      BIGSERIAL PRIMARY KEY,
    especie         VARCHAR(80) NOT NULL UNIQUE,
    fraquezas       TEXT[], -- Array de fraquezas
    ...
);
```
### **Decisões de Design:**

* `BIGSERIAL` vs `INTEGER`: Usamos `BIGSERIAL` para chaves primárias. Ele é um inteiro de 8 bytes que se autoincrementa, garantindo que nunca fiquemos sem IDs, mesmo em tabelas com bilhões de registros.
* `VARCHAR(n)` vs `TEXT`: `VARCHAR(n)` é usado para dados com um limite de tamanho conhecido e razoável (nomes, títulos). `TEXT` é usado para descrições de tamanho variável e potencialmente longas. Em termos de performance, a diferença é mínima no PostgreSQL moderno.
* `TEXT[]` **(Array)**: Para `fraquezas` e `resistencias`, um tipo array é muito mais eficiente e limpo do que criar uma tabela de junção separada, simplificando as consultas.
* `CHECK` **Constraints**: Garantem a integridade dos dados no nível do banco (ex: `nivel_perigo BETWEEN 1 AND 10`), prevenindo a entrada de dados inválidos pela aplicação.

### A Arte do Particionamento: A Tabela `contrato`

A tabela `contrato` é a mais movimentada do nosso sistema. Com o tempo, ela pode crescer para milhões de registros. Consultá-la se tornaria um gargalo.

**Conceito-chave: Particionamento de Tabela** é a técnica de dividir uma tabela logicamente grande em pedaços físicos menores.

```sql
CREATE TABLE IF NOT EXISTS core.contrato (
    ...
    data_postagem   DATE NOT NULL,
...
    PRIMARY KEY (id_contrato, data_postagem)
) PARTITION BY RANGE (data_postagem);
```
**Decisões de Design:**
* `PARTITION BY RANGE (data_postagem)`: Escolhemos particionar por data. Isso significa que todos os contratos de Julho de 2025 ficarão em um "arquivo" físico, os de Agosto em outro, e assim por diante.
* **Benefícios:**
  1. **Performance (`Partition Pruning`)**: Quando você busca contratos de um mês específico, o PostgreSQL é inteligente o suficiente para ignorar todas as outras partições (arquivos), resultando em uma velocidade de busca drasticamente maior.
  2. **Manutenção:** Arquivar dados antigos se torna uma operação instantânea. Em vez de um `DELETE` lento e custoso, podemos simplesmente "desanexar" ou "deletar" uma partição antiga (`DROP TABLE core.contrato_2024_01`).
  
Para evitar a criação manual de partições, criamos uma função "mágica":
```sql
-- Função para criar partições mensais dinamicamente
CREATE OR REPLACE FUNCTION admin.create_monthly_partition(target_table TEXT, target_date DATE)
RETURNS TEXT AS $$
...
```
Esta função PL/pgSQL calcula o nome e o intervalo da partição para uma data e a cria se ela não existir. Isso torna nosso sistema autossuficiente e pronto para o futuro.

## **As Runas de Prata: Estratégia de Indexação**

Índices são como os índices de um grimório: eles permitem encontrar informações rapidamente sem ter que ler o livro inteiro.
* **Índice Simples:** `CREATE INDEX ON core.aldeia (regiao);` -> Acelera buscas por região.
* **Índice Composto:** `CREATE INDEX ON core.monstro (nivel_perigo DESC, recompensa_base);` -> Otimizado para encontrar os contratos mais perigosos e bem pagos. A ordem (`DESC`) é crucial.
* **Índice Parcial:** `CREATE INDEX ON core.bruxo (escola, ativo) WHERE ativo = true;` -> Um feitiço de otimização. O índice só armazena entradas para bruxos ativos, economizando espaço e tornando as buscas por bruxos disponíveis ainda mais rápidas.
***
## Capítulo 2: Os Guardiões (Modelo de Segurança)
Um banco de dados sem segurança é uma fortaleza com os portões abertos. Nosso modelo se baseia em camadas, como as defesas de Kaer Morhen. O arquivo `02_security.sql` é o nosso livro de leis.

### Camada 1: Controle de Acesso Baseado em Roles (RBAC)

**Conceito-chave:** O Princípio do Menor Privilégio. Ninguém deve ter mais permissões do que o estritamente necessário para seu trabalho.
1. `role_base_bruxo`: Privilégio mínimo, apenas para se conectar.
2. `role_leitor`: Pode ler dados, mas não modificar. Ideal para dashboards e BI.
3. `role_editor`: Pode ler e escrever dados. O papel da nossa API.
4. `role_admin`: Controle quase total sobre os dados e a estrutura.
```sql
-- Role leitor: herda da base e ganha SELECT
GRANT role_base_bruxo TO role_leitor;
GRANT SELECT ON ALL TABLES IN SCHEMA core TO role_leitor;
```
Também criamos usuários específicos para as aplicações (`app_witcher_api`, `app_dashboard`) e atribuímos a eles a role apropriada. Isso desacopla a aplicação do banco: se a senha da API vazar, podemos simplesmente trocá-la sem afetar outros usuários.

### Camada 2: Segurança em Nível de Linha (RLS)

**Conceito-chave:** **Row-Level Security (RLS)** é um feitiço poderoso que filtra os dados que um usuário pode ver no nível da linha. A mesma query `SELECT * FROM core.contrato` retorna resultados diferentes para usuários diferentes.

```sql
-- Habilitando RLS na tabela de contratos
ALTER TABLE core.contrato ENABLE ROW LEVEL SECURITY;

-- Política: Bruxos só veem contratos atribuídos a eles ou não atribuídos
CREATE POLICY pol_contrato_bruxo ON core.contrato
    FOR ALL TO role_editor
    USING (
        id_bruxo IS NULL OR id_bruxo = core.get_current_bruxo_id()
    );
```
**Decisões de Design:**
* A lógica de segurança vive no banco, não na aplicação. Isso a torna à prova de falhas: mesmo que um desenvolvedor cometa um erro na API, ele não conseguirá vazar dados que o RLS proíbe.
* A função `core.get_current_bruxo_id()` é um truque de performance. Em vez de uma subquery na política (que pode ser lenta), usamos uma função `STABLE` que o PostgreSQL pode otimizar.

### Camada 3: Guardiões Automatizados (Triggers de Segurança)

Para uma defesa proativa, criamos um trigger que inspeciona os dados antes que eles sejam salvos.
```sql
-- Função para detectar tentativas de SQL Injection
CREATE OR REPLACE FUNCTION audit.detectar_sql_injection()
RETURNS TRIGGER AS $$
BEGIN
    -- Detecta padrões suspeitos em campos de texto
    IF NEW.descricao ~* '(drop|delete|truncate|...)' THEN
        INSERT INTO audit.acao_log (..., acao, ...) 
        VALUES (..., 'SQL_INJECTION_ATTEMPT', ...);
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Aplicar o trigger
CREATE TRIGGER tr_contrato_security
    BEFORE INSERT OR UPDATE ON core.contrato
    FOR EACH ROW EXECUTE FUNCTION audit.detectar_sql_injection();
```
Este trigger age como uma sentinela, procurando por palavras-chave de SQL suspeitas nos campos de texto e registrando um alerta de segurança se as encontrar.
***
## Capítulo 3: O Escriba (Auditoria Genérica)
***
Saber quem fez o quê e quando é crucial. Nossa solução de auditoria é genérica e reutilizável.

**Conceito-chave:** Um único trigger de auditoria que pode ser aplicado a qualquer tabela.

Nossa implementação se baseia em três pilares:
### 1. O Livro de Registros (`audit.acao_log`)
Esta é a tabela central que armazena cada mudança. As colunas mais importantes são:
* `registro_id JSONB`: A decisão de usar `JSONB` aqui é fundamental. Ela nos permite armazenar chaves primárias simples (ex: `{"id_bruxo": 1}`) ou compostas (ex: `{"id_contrato": 101, "data_postagem": "2025-07-15"}`) na mesma coluna, tornando a tabela universal.
* `dados_antigos/dados_novos JSONB`: Armazenamos o "antes e depois" de cada alteração como um objeto JSON, fornecendo um histórico completo e detalhado da mudança.
### 2. A Pena Mágica (`audit.log_changes`)
Esta é a função de trigger genérica, o cérebro da operação.
```sql
CREATE OR REPLACE FUNCTION audit.log_changes()
     RETURNS TRIGGER AS $$
     DECLARE
         pk_columns TEXT[];
        pk_values_jsonb JSONB := '{}'::jsonb;
        pk_col TEXT;
     BEGIN
        -- 1. Os nomes das colunas da PK são passados como argumentos para o trigger
         pk_columns := TG_ARGV;

        -- 2. Constrói um objeto JSONB com os valores da chave primária
        FOREACH pk_col IN ARRAY pk_columns
        LOOP
            IF TG_OP IN ('UPDATE', 'INSERT') THEN
                pk_values_jsonb := pk_values_jsonb || jsonb_build_object(pk_col, row_to_json(NEW)->pk_col);
            ELSE -- DELETE
                pk_values_jsonb := pk_values_jsonb || jsonb_build_object(pk_col, row_to_json(OLD)->pk_col);
            END IF;
        END LOOP;

        -- 3. Insere o log com base na operação (INSERT, UPDATE, DELETE)
        IF (TG_OP = 'INSERT') THEN
            INSERT INTO audit.acao_log(tabela_nome, registro_id, acao, dados_novos)
            VALUES(TG_TABLE_NAME, pk_values_jsonb, TG_OP, row_to_json(NEW));
        ELSIF (TG_OP = 'UPDATE') THEN
            INSERT INTO audit.acao_log(tabela_nome, registro_id, acao, dados_antigos, dados_novos)
            VALUES(TG_TABLE_NAME, pk_values_jsonb, TG_OP, row_to_json(OLD), row_to_json(NEW));
        ELSIF (TG_OP = 'DELETE') THEN
            INSERT INTO audit.acao_log(tabela_nome, registro_id, acao, dados_antigos)
            VALUES(TG_TABLE_NAME, pk_values_jsonb, TG_OP, row_to_json(OLD));
        END IF;

        RETURN NEW;
    END;
$$ LANGUAGE plpgsql;CREATE OR REPLACE FUNCTION audit.log_changes()
    RETURNS TRIGGER AS $$
    DECLARE
        pk_columns TEXT[];
    BEGIN
        -- Os nomes das colunas da chave primária são passados como argumentos
        pk_columns := TG_ARGV;
        ...
```
Esta função usa a variável especial `TG_ARGV` para receber os nomes das colunas da chave primária como argumentos na hora da criação do trigger. Isso a torna incrivelmente reutilizável.
### 3. Anexando a Pena (Aplicação do Trigger)
Agora, podemos "anexar" nossa função de auditoria a qualquer tabela, simplesmente informando quais são suas chaves primárias.
```sql
-- Aplicar na tabela 'bruxo' (chave simples)
CREATE TRIGGER tr_bruxo_audit
    AFTER INSERT OR UPDATE OR DELETE ON core.bruxo
    FOR EACH ROW EXECUTE FUNCTION audit.log_changes('id_bruxo');
 
-- Aplicar na tabela 'contrato' (chave composta)
CREATE TRIGGER tr_contrato_audit
    AFTER INSERT OR UPDATE OR DELETE ON core.contrato
    FOR EACH ROW EXECUTE FUNCTION audit.log_changes('id_contrato', 'data_postagem');
```
Com uma única função, cobrimos todas as nossas necessidades de auditoria. É o epítome da engenharia de software: código DRY (Don't Repeat Yourself).
***
## Capítulo 4: O Alquimista (Populando o Mundo)
***
Um banco de dados vazio não serve para nada. O script 03_data_seed.sql é nossa poção de vida, enchendo o mundo com dados realistas para desenvolvimento e teste.

**Técnicas Utilizadas:**
* `INSERT` **em Lote:**
```sql
INSERT INTO core.aldeia (nome, regiao) VALUES
        ('Novigrad', 'Redania'),
        ('Oxenfurt', 'Redania'),
        ...
```
Inserir múltiplas linhas em um único comando é ordens de magnitude mais rápido do que `INSERT`s individuais, pois reduz a sobrecarga de comunicação com o banco.
* **Transações com `SAVEPOINT`:**
```sql
BEGIN;
    ...
    SAVEPOINT antes_contratos_menores;
    ...
    COMMIT;
```
Uma transação garante que um grupo de operações seja "tudo ou nada". O `SAVEPOINT` é um marcador dentro da transação. Se algo desse errado após o savepoint, poderíamos reverter apenas para aquele ponto (`ROLLBACK TO antes_contratos_menores`) sem desfazer o trabalho anterior.
* **`UPSERT` (`ON CONFLICT DO UPDATE`):**
```sql
INSERT INTO core.bruxo (nome, nivel) VALUES ('Geralt de Rívia', 96)
    ON CONFLICT (nome) DO UPDATE SET nivel = EXCLUDED.nivel;
```
Esta construção atômica tenta inserir um registro. Se ele já existir (conflito na chave `nome`), ele executa a ação `UPDATE`. É a maneira correta e segura de "inserir ou atualizar".
* **Geração de Dados Aleatórios:** O bloco `DO $$ ... $$` no final do script usa `RANDOM()` para gerar 100 contratos históricos com dados variados, essenciais para testar a performance do particionamento e dos índices.
***
## Capítulo 5: O Construtor de Golem (Automação com Docker)
***
A etapa final é automatizar a criação de todo o ambiente. Um bruxo não forja sua espada toda vez que vai caçar; ele a mantém pronta.

**Conceito-chave:** **Infraestrutura como Código (IaC)**. O `docker-compose.yml` é a receita do nosso golem. Ele define todos os serviços, suas configurações e como eles se relacionam.

**Decisões de Design no `docker-compose.yml`:**
* **`volumes: ./init-db:/docker-entrypoint-initdb.d`:** Este é o coração da automação. A imagem oficial do PostgreSQL procura por esta pasta e executa todos os scripts `.sql` dentro dela, em ordem alfabética, na primeira vez que o contêiner é criado com um volume de dados vazio.
* **`healthcheck e depends_on`:**
```YAML
    depends_on:
      postgres:
        condition: service_healthy
```
Isso resolve um problema clássico de "condição de corrida". O Grafana não apenas espera o contêiner `postgres` iniciar, mas espera ativamente que o `healthcheck` (que verifica se o banco está pronto para aceitar conexões) passe. Isso garante que a inicialização funcione de forma confiável na primeira vez.
* **Provisionamento do Grafana:** O volume `./grafana-provisioning:/etc/grafana/provisioning` e o arquivo `datasources.yml` dentro dele configuram a fonte de dados do Grafana automaticamente. É uma automação "zero-touch".

---
## Capítulo 6: O Laboratório do Bruxo (Guia Prático)

A teoria é a planta da fortaleza, mas a prática é o teste de cerco. Neste capítulo, vamos usar nossas ferramentas para interagir com o banco de dados, testar suas funcionalidades e ver a magia acontecer.

### Ferramentas do Ofício

*   **pgAdmin 4 (A Lupa do Alquimista):** Para executar queries, inspecionar a estrutura e testar a segurança.
    *   Acesso: `http://localhost:5050`
    *   Conexão: Use o host `postgres`, usuário `postgres` e senha `postgres`.
*   **Grafana (O Painel do Estrategista):** Para criar dashboards e visualizar dados.
    *   Acesso: `http://localhost:3000` (admin/admin)

---

### Explorando com pgAdmin

Abra o pgAdmin, conecte-se ao servidor e abra uma **Query Tool** (clicando com o botão direito no banco de dados `postgres` > `Query Tool...`).

#### Experimento 1: Testando a Auditoria

Vamos modificar um registro e ver nosso escriba automático (`audit.log_changes`) em ação.

1.  **A Modificação:** Vamos dar um aumento de nível para o nosso bruxo favorito.
    ```sql
    UPDATE core.bruxo
    SET nivel = 97
    WHERE nome = 'Geralt de Rívia';
    ```

2.  **A Verificação:** Agora, consulte a tabela de logs para ver o que foi registrado.
    ```sql
    SELECT
        tabela_nome,
        registro_id,
        acao,
        dados_antigos ->> 'nivel' AS nivel_antigo, -- Extrai o campo 'nivel' do JSON
        dados_novos ->> 'nivel' AS nivel_novo,
        usuario
    FROM audit.acao_log
    WHERE tabela_nome = 'bruxo'
    ORDER BY timestamp_acao DESC
    LIMIT 1;
    ```
    **Resultado Esperado:** Você verá uma linha mostrando a tabela `bruxo`, o `registro_id` do Geralt, a ação `UPDATE`, o nível antigo (`96`) e o novo (`97`), tudo registrado automaticamente.

#### Experimento 2: Provando o Particionamento

Como podemos ter certeza de que o `Partition Pruning` está funcionando? Usando o comando `EXPLAIN`.

1.  **A Query Ineficiente (Sem filtro de data):** Peça ao PostgreSQL para planejar uma busca por todos os contratos concluídos.
    ```sql
    EXPLAIN SELECT * FROM core.contrato WHERE status = 'concluido';
    ```
    No plano de execução, você verá que ele precisa fazer um "Append" e escanear **todas as partições** (`contrato_2025_05`, `contrato_2025_06`, etc.).

2.  **A Query Eficiente (Com filtro de data):** Agora, adicione a chave de partição na sua busca.
    ```sql
    EXPLAIN SELECT * FROM core.contrato
    WHERE status = 'concluido' AND data_postagem >= '2025-07-01' AND data_postagem < '2025-08-01';
    ```
    **Resultado Esperado:** No novo plano, você verá que o PostgreSQL irá escanear **apenas uma partição** (`contrato_2025_07`). Ele "podou" (pruned) as outras, provando que a otimização está funcionando.

#### Experimento 3: Testando a Segurança em Nível de Linha (RLS)

Este é o teste mais poderoso. Vamos provar que a mesma query `SELECT * FROM core.contrato` retorna resultados diferentes dependendo de quem a executa.

Para isso, vamos simular o login do Geralt.

1.  **A Visão do Administrador:** Como superusuário `postgres`, você vê tudo.
    ```sql
    -- Conte todos os contratos no banco de dados
    SELECT count(*) FROM core.contrato;
    ```
    Você verá a contagem total de contratos (mais de 100).

2.  **A Preparação do Feitiço:** Para nosso teste, precisamos criar uma role de banco de dados que corresponda exatamente ao nome do bruxo nos dados.
    ```sql
    -- 1. Cria a role. As aspas são necessárias por causa do espaço e das maiúsculas.
    CREATE ROLE "Geralt de Rívia" LOGIN;

    -- 2. Concede a essa role as permissões de um editor.
    GRANT role_editor TO "Geralt de Rívia";
    ```

3.  **A Visão do Bruxo:** Agora, vamos assumir a identidade de "Geralt de Rívia" para a sessão atual e executar a MESMA query de contagem.
    ```sql
    SET ROLE "Geralt de Rívia";

    -- Execute a mesma contagem
    SELECT count(*) FROM core.contrato;
    ```
    **Resultado Esperado:** A contagem será drasticamente menor! A política de RLS filtrou os resultados para mostrar apenas os contratos que estão atribuídos ao Geralt ou que não têm nenhum bruxo (`id_bruxo IS NULL`).

4.  **Limpando o Laboratório:** Após o teste, é crucial reverter a identidade e remover a role de teste para manter o ambiente limpo.
    ```sql
    -- Volta a ser o superusuário
    RESET ROLE;

    -- Remove a role de teste
    DROP ROLE "Geralt de Rívia";
    ```

---

### Visualizando com Grafana

O Grafana é perfeito para transformar dados brutos em insights visuais.

#### Criando um Painel de Bestiário

1.  No Grafana, vá em **Dashboards** e clique em **New > New Dashboard**.
2.  Clique em **Add visualization**.
3.  No painel de query, certifique-se de que a fonte de dados **"Witcher PostgreSQL"** está selecionada.
4.  Cole a seguinte query:
    ```sql
    SELECT especie, categoria, nivel_perigo, recompensa_base, fraquezas FROM core.monstro ORDER BY nivel_perigo DESC;
    ```
5.  No painel direito, em **Visualization**, mude o tipo para **Table**.

**Resultado Esperado:** Você terá uma tabela interativa e pesquisável de todos os monstros do seu bestiário, ordenada pelos mais perigosos.

#### Criando um Gráfico de Atividade de Contratos

1.  Adicione uma nova visualização no mesmo dashboard.
2.  Use a seguinte query para contar contratos por dia:
    ```sql
    SELECT
      data_postagem AS "time", -- Grafana espera uma coluna chamada "time" para séries temporais
      COUNT(id_contrato) AS "contratos"
    FROM core.contrato
    GROUP BY data_postagem
    ORDER BY data_postagem;
    ```
3.  No painel direito, em **Visualization**, mantenha o tipo **Time series**.

**Resultado Esperado:** Um gráfico de linhas mostrando a quantidade de novos contratos postados a cada dia, permitindo visualizar picos de atividade.

---

Com estes experimentos, você validou na prática todos os conceitos teóricos do grimório. Agora você não apenas sabe como construir a fortaleza, mas também como testar suas muralhas, patrulhar seus corredores e usar sua sala de guerra para tomar decisões.

***
## Conclusão: O Caminho à Frente
***
Você chegou ao final do grimório. Agora você entende não apenas a estrutura do **Witcher's Path DB**, mas as decisões de engenharia que o tornam uma base sólida e profissional.

Você aprendeu a:
* **Estruturar** um banco de dados com schemas.
* **Otimizar** com particionamento e índices inteligentes.
* **Proteger** com uma segurança robusta em camadas (**RBAC** e **RLS**).
* **Auditar** de forma genérica e eficiente.
* **Automatizar** todo o ambiente para uma configuração de um único comando.


Esta base de dados é agora sua lâmina de prata. Use-a para caçar bugs, derrotar consultas lentas e construir aplicações lendárias. O caminho do bruxo de dados está aberto para você.