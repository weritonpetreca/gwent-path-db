-- =========================================================
-- The Witcher DB 2.0 - Schema Principal
-- Implementação das 5 Escolas de Bruxos-SQL
-- =========================================================

-- Como Vesemir organizou Kaer Morhen em alas específicas,
-- organizamos nosso banco em schemas para separar responsabilidades
CREATE SCHEMA IF NOT EXISTS core;      -- Tabelas principais (arsenal de guerra)
CREATE SCHEMA IF NOT EXISTS audit;     -- Trilhas de auditoria (pergaminhos históricos)
CREATE SCHEMA IF NOT EXISTS admin;     -- Rotinas administrativas (grimórios secretos)

-- Configurar search_path para facilitar comandos
SET search_path TO core, audit, admin, public;

-- =========================================================
-- DDL - ESCOLA DA MANTÍCORA: CONSTRUINDO A FORTALEZA
-- =========================================================

-- Tabela ALDEIA - Reinos e cidades que solicitam contratos
CREATE TABLE IF NOT EXISTS core.aldeia (
    id_aldeia       BIGSERIAL PRIMARY KEY,
    nome            VARCHAR(80) NOT NULL UNIQUE,
    regiao          VARCHAR(80) NOT NULL,
    populacao       INTEGER CHECK (populacao >= 0),
    nivel_seguranca VARCHAR(20) DEFAULT 'baixo' CHECK (nivel_seguranca IN ('baixo', 'medio', 'alto')),
    created_at      TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at      TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Índice para buscas por região (como mapas organizados por reino)
CREATE INDEX IF NOT EXISTS idx_aldeia_regiao ON core.aldeia (regiao);
CREATE INDEX IF NOT EXISTS idx_aldeia_seguranca ON core.aldeia (nivel_seguranca) WHERE nivel_seguranca != 'baixo';

-- Tabela MONSTRO - Bestiário completo com características
CREATE TABLE IF NOT EXISTS core.monstro (
    id_monstro      BIGSERIAL PRIMARY KEY,
    especie         VARCHAR(80) NOT NULL UNIQUE,
    categoria       VARCHAR(50) NOT NULL DEFAULT 'comum',
    nivel_perigo    SMALLINT NOT NULL CHECK (nivel_perigo BETWEEN 1 AND 10),
    recompensa_base NUMERIC(12,2) NOT NULL CHECK (recompensa_base > 0),
    descricao       TEXT,
    fraquezas       TEXT[], -- Array de fraquezas (como óleo de necrógio)
    resistencias    TEXT[], -- Array de resistências 
    habitat         VARCHAR(100),
    created_at      TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at      TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Índice composto otimizado (perigo DESC para priorizar ameaças maiores)
CREATE INDEX IF NOT EXISTS idx_monstro_perigo_recompensa 
    ON core.monstro (nivel_perigo DESC, recompensa_base);

-- Índice parcial para monstros perigosos (nível >= 7)
CREATE INDEX IF NOT EXISTS idx_monstro_perigoso 
    ON core.monstro (especie, categoria) WHERE nivel_perigo >= 7;

-- Tabela BRUXO - Registros dos caçadores profissionais
CREATE TABLE IF NOT EXISTS core.bruxo (
    id_bruxo        BIGSERIAL PRIMARY KEY,
    nome            VARCHAR(100) NOT NULL UNIQUE,
    escola          VARCHAR(50) NOT NULL CHECK (escola IN ('Lobo', 'Gato', 'Grifo', 'Urso', 'Mantícora', 'Víbora')),
    nivel           INTEGER NOT NULL DEFAULT 1 CHECK (nivel BETWEEN 1 AND 100),
    especializacao  VARCHAR(100),
    ativo           BOOLEAN DEFAULT true,
    created_at      TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at      TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Índice para buscas por escola e status ativo
CREATE INDEX IF NOT EXISTS idx_bruxo_escola_ativo ON core.bruxo (escola, ativo) WHERE ativo = true;

-- Tabela CONTRATO - Particionada por data (como arquivos organizados por ano)
CREATE TABLE IF NOT EXISTS core.contrato (
    id_contrato     BIGSERIAL NOT NULL,
    titulo          VARCHAR(200) NOT NULL,
    descricao       TEXT NOT NULL,
    recompensa      NUMERIC(12,2) NOT NULL CHECK (recompensa > 0),
    status          VARCHAR(20) DEFAULT 'aberto' CHECK (status IN ('aberto', 'em_progresso', 'concluido', 'cancelado')),
    data_postagem   DATE NOT NULL DEFAULT CURRENT_DATE,
    data_conclusao  DATE,
    id_aldeia       BIGINT NOT NULL,
    id_monstro      BIGINT NOT NULL,
    id_bruxo        BIGINT,
    observacoes     TEXT,
    created_at      TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at      TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,

    -- Constraints de integridade referencial
    CONSTRAINT fk_contrato_aldeia FOREIGN KEY (id_aldeia) 
        REFERENCES core.aldeia(id_aldeia) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_contrato_monstro FOREIGN KEY (id_monstro) 
        REFERENCES core.monstro(id_monstro) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_contrato_bruxo FOREIGN KEY (id_bruxo) 
        REFERENCES core.bruxo(id_bruxo) ON DELETE SET NULL ON UPDATE CASCADE,

    -- Constraint lógica: data de conclusão deve ser >= data de postagem
    CONSTRAINT chk_datas_logicas CHECK (data_conclusao IS NULL OR data_conclusao >= data_postagem),

    -- Primary key composta para particionamento
    PRIMARY KEY (id_contrato, data_postagem)
) PARTITION BY RANGE (data_postagem);

-- Índices nas partições
-- Estes índices são criados na tabela mãe e propagados para todas as partições.
CREATE INDEX IF NOT EXISTS idx_contrato_status_data ON core.contrato (status, data_postagem DESC);
CREATE INDEX IF NOT EXISTS idx_contrato_bruxo ON core.contrato (id_bruxo) WHERE id_bruxo IS NOT NULL;

-- =========================================================
-- AUDIT SCHEMA - Trilhas de auditoria (pergaminhos históricos)
-- =========================================================

-- Tabela de auditoria genérica
CREATE TABLE IF NOT EXISTS audit.acao_log (
    id_log          BIGSERIAL PRIMARY KEY,
    tabela_nome     VARCHAR(50) NOT NULL,
    registro_id     JSONB, -- Alterado para JSONB para suportar chaves compostas
    acao            VARCHAR(20) NOT NULL CHECK (acao IN ('INSERT', 'UPDATE', 'DELETE', 'REFRESH')), -- REFRESH é usado por MVs
    dados_antigos   JSONB,
    dados_novos     JSONB,
    usuario         VARCHAR(100) NOT NULL DEFAULT CURRENT_USER,
    timestamp_acao  TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    sessao_id       TEXT DEFAULT inet_client_addr()::TEXT
);

-- Índice para consultas por tabela e período
CREATE INDEX IF NOT EXISTS idx_audit_tabela_timestamp 
    ON audit.acao_log (tabela_nome, timestamp_acao DESC);

-- =========================================================
-- ADMIN SCHEMA - Rotinas administrativas
-- =========================================================

-- View para estatísticas de performance
CREATE OR REPLACE VIEW admin.vw_estatisticas_performance AS
SELECT 
    schemaname,
    relname as tablename,
    n_tup_ins as inserts,
    n_tup_upd as updates,
    n_tup_del as deletes,
    n_live_tup as linhas_ativas,
    n_dead_tup as linhas_mortas,
    last_vacuum,
    last_autovacuum,
    last_analyze
FROM pg_stat_user_tables
WHERE schemaname IN ('core', 'audit');

-- Função para criar partições mensais dinamicamente
CREATE OR REPLACE FUNCTION admin.create_monthly_partition(target_table TEXT, target_date DATE)
RETURNS TEXT AS $$
DECLARE
    partition_name TEXT;
    partition_start DATE;
    partition_end DATE;
BEGIN
    partition_start := date_trunc('month', target_date);
    partition_end := partition_start + INTERVAL '1 month';
    partition_name := target_table || '_' || to_char(partition_start, 'YYYY_MM');

    IF NOT EXISTS (SELECT FROM pg_class WHERE relname = partition_name AND relkind = 'r') THEN
        RAISE NOTICE 'Criando partição: %', partition_name;
        EXECUTE format(
            'CREATE TABLE core.%I PARTITION OF core.%I FOR VALUES FROM (%L) TO (%L)',
            partition_name, target_table, partition_start, partition_end
        );
        RETURN 'Partição ' || partition_name || ' criada.';
    ELSE
        RETURN 'Partição ' || partition_name || ' já existe.';
    END IF;
END;
$$ LANGUAGE plpgsql;

-- =========================================================
-- TRIGGERS - Automatizações (como feitiços automáticos)
-- =========================================================

-- Função para atualizar timestamp de updated_at
CREATE OR REPLACE FUNCTION core.trigger_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Aplicar trigger em todas as tabelas principais
DROP TRIGGER IF EXISTS tr_aldeia_updated_at ON core.aldeia;
CREATE TRIGGER tr_aldeia_updated_at
    BEFORE UPDATE ON core.aldeia
    FOR EACH ROW EXECUTE FUNCTION core.trigger_updated_at();

DROP TRIGGER IF EXISTS tr_monstro_updated_at ON core.monstro;
CREATE TRIGGER tr_monstro_updated_at
    BEFORE UPDATE ON core.monstro
    FOR EACH ROW EXECUTE FUNCTION core.trigger_updated_at();

DROP TRIGGER IF EXISTS tr_bruxo_updated_at ON core.bruxo;
CREATE TRIGGER tr_bruxo_updated_at
    BEFORE UPDATE ON core.bruxo
    FOR EACH ROW EXECUTE FUNCTION core.trigger_updated_at();

DROP TRIGGER IF EXISTS tr_contrato_updated_at ON core.contrato;
CREATE TRIGGER tr_contrato_updated_at
    BEFORE UPDATE ON core.contrato
    FOR EACH ROW EXECUTE FUNCTION core.trigger_updated_at();

-- Função de auditoria automática
CREATE OR REPLACE FUNCTION audit.log_changes()
RETURNS TRIGGER AS $$
DECLARE
    pk_columns TEXT[];
    pk_values_jsonb JSONB := '{}'::jsonb;
    pk_col TEXT;
BEGIN
    -- Os nomes das colunas da chave primária são passados como argumentos para o trigger
    pk_columns := TG_ARGV;

    -- Constrói um objeto JSONB com os valores da chave primária
    FOREACH pk_col IN ARRAY pk_columns
    LOOP
        IF TG_OP IN ('UPDATE', 'INSERT') THEN
            pk_values_jsonb := pk_values_jsonb || jsonb_build_object(pk_col, row_to_json(NEW)->pk_col);
        ELSE -- DELETE
            pk_values_jsonb := pk_values_jsonb || jsonb_build_object(pk_col, row_to_json(OLD)->pk_col);
        END IF;
    END LOOP;
    IF (TG_OP = 'INSERT') THEN
        INSERT INTO audit.acao_log(tabela_nome, registro_id, acao, dados_novos)
        VALUES(TG_TABLE_NAME, pk_values_jsonb, TG_OP, row_to_json(NEW));
        RETURN NEW;
    ELSIF (TG_OP = 'UPDATE') THEN
        INSERT INTO audit.acao_log(tabela_nome, registro_id, acao, dados_antigos, dados_novos)
        VALUES(TG_TABLE_NAME, pk_values_jsonb, TG_OP, row_to_json(OLD), row_to_json(NEW));
        RETURN NEW;
    ELSIF (TG_OP = 'DELETE') THEN
        INSERT INTO audit.acao_log(tabela_nome, registro_id, acao, dados_antigos)
        VALUES(TG_TABLE_NAME, pk_values_jsonb, TG_OP, row_to_json(OLD));
        RETURN OLD;
    END IF;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

-- Aplicar o trigger de auditoria genérico em todas as tabelas principais
-- Passamos os nomes das colunas da chave primária como argumentos
CREATE OR REPLACE TRIGGER tr_aldeia_audit AFTER INSERT OR UPDATE OR DELETE ON core.aldeia FOR EACH ROW EXECUTE FUNCTION audit.log_changes('id_aldeia');
CREATE OR REPLACE TRIGGER tr_monstro_audit AFTER INSERT OR UPDATE OR DELETE ON core.monstro FOR EACH ROW EXECUTE FUNCTION audit.log_changes('id_monstro');
CREATE OR REPLACE TRIGGER tr_bruxo_audit AFTER INSERT OR UPDATE OR DELETE ON core.bruxo FOR EACH ROW EXECUTE FUNCTION audit.log_changes('id_bruxo');
CREATE OR REPLACE TRIGGER tr_contrato_audit AFTER INSERT OR UPDATE OR DELETE ON core.contrato FOR EACH ROW EXECUTE FUNCTION audit.log_changes('id_contrato', 'data_postagem');

-- =========================================================
-- VIEWS MATERIALIZADAS - Dashboards otimizados
-- =========================================================

-- View materializada para dashboard de contratos
CREATE MATERIALIZED VIEW IF NOT EXISTS core.mv_dashboard_contratos AS
SELECT
    a.regiao,
    a.nome as aldeia,
    m.categoria as categoria_monstro,
    COUNT(*) as total_contratos,
    COUNT(*) FILTER (WHERE c.status = 'aberto') as contratos_abertos,
    COUNT(*) FILTER (WHERE c.status = 'concluido') as contratos_concluidos,
    AVG(c.recompensa) as recompensa_media,
    MAX(c.data_postagem) as ultimo_contrato
FROM core.contrato c
JOIN core.aldeia a ON c.id_aldeia = a.id_aldeia
JOIN core.monstro m ON c.id_monstro = m.id_monstro
GROUP BY a.regiao, a.nome, m.categoria;

-- Índice na view materializada para garantir refresh concorrente e otimizar buscas
CREATE UNIQUE INDEX IF NOT EXISTS idx_mv_dashboard_unique
    ON core.mv_dashboard_contratos (regiao, aldeia, categoria_monstro);

-- Procedura para refresh da view materializada
CREATE OR REPLACE FUNCTION admin.refresh_dashboard()
RETURNS void AS $$
BEGIN
    REFRESH MATERIALIZED VIEW CONCURRENTLY core.mv_dashboard_contratos;
    INSERT INTO audit.acao_log (tabela_nome, registro_id, acao, dados_novos)
    VALUES ('mv_dashboard_contratos', to_jsonb(0), 'REFRESH',
            json_build_object('timestamp', CURRENT_TIMESTAMP, 'status', 'success'));
END;
$$ LANGUAGE plpgsql;