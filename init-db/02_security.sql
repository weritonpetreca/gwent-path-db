-- =========================================================
-- The Witcher DB 2.0 - Configurações de Segurança
-- DCL - ESCOLA DA VÍBORA: GUARDIÕES DOS SEGREDOS
-- =========================================================

-- Como os Víboras protegem conhecimentos mortais, este script 
-- implementa segurança em camadas para proteger dados sensíveis

-- =========================================================
-- HIERARQUIA DE ROLES - SISTEMA DE CASTAS VÍBORA
-- =========================================================

-- Role base: privilégios mínimos (como um iniciado Víbora)
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'role_base_bruxo') THEN
        CREATE ROLE role_base_bruxo;
    END IF;
END
$$;
GRANT CONNECT ON DATABASE postgres TO role_base_bruxo;
GRANT USAGE ON SCHEMA core TO role_base_bruxo;

-- Role leitor: acesso apenas para consulta (como um escriba)
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'role_leitor') THEN
        CREATE ROLE role_leitor;
    END IF;
END
$$;
GRANT role_base_bruxo TO role_leitor;
GRANT SELECT ON ALL TABLES IN SCHEMA core TO role_leitor;
GRANT SELECT ON ALL TABLES IN SCHEMA audit TO role_leitor;

-- Role editor: pode modificar dados mas não estrutura (como um bruxo ativo)
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'role_editor') THEN
        CREATE ROLE role_editor;
    END IF;
END
$$;
GRANT role_leitor TO role_editor;
GRANT INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA core TO role_editor;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA core TO role_editor;

-- Role administrador: controle total (como um Mestre Víbora)
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'role_admin') THEN
        CREATE ROLE role_admin;
    END IF;
END
$$;
GRANT role_editor TO role_admin;
GRANT ALL PRIVILEGES ON SCHEMA core TO role_admin;
GRANT ALL PRIVILEGES ON SCHEMA audit TO role_admin;
GRANT ALL PRIVILEGES ON SCHEMA admin TO role_admin;
GRANT CREATE ON DATABASE postgres TO role_admin;

-- =========================================================
-- USUÁRIOS ESPECÍFICOS DA APLICAÇÃO
-- =========================================================

-- Usuário para aplicação backend (API REST)
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'app_witcher_api') THEN
        CREATE ROLE app_witcher_api LOGIN PASSWORD 'WitcherAPI_2025!';
    END IF;
END
$$;

GRANT role_editor TO app_witcher_api;
-- Permissões específicas para API
GRANT SELECT ON admin.vw_estatisticas_performance TO app_witcher_api;
GRANT EXECUTE ON FUNCTION admin.refresh_dashboard() TO app_witcher_api;

-- Usuário para dashboard de BI/Analytics
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'app_dashboard') THEN
        CREATE ROLE app_dashboard LOGIN PASSWORD 'Dashboard_2025!';
    END IF;
END
$$;

GRANT role_leitor TO app_dashboard;
-- Acesso específico a views materializadas e estatísticas
GRANT SELECT ON core.mv_dashboard_contratos TO app_dashboard;
GRANT SELECT ON admin.vw_estatisticas_performance TO app_dashboard;

-- Usuário para desenvolvimento (acesso limitado)
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'dev_junior') THEN
        CREATE ROLE dev_junior LOGIN PASSWORD 'DevTemp_2025!' VALID UNTIL '2025-12-31';
    END IF;
END
$$;

GRANT role_leitor TO dev_junior;
-- Apenas acesso a dados de desenvolvimento/teste
GRANT SELECT ON audit.acao_log TO dev_junior;

-- Usuário para DBA/Administração
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'dba_witcher') THEN
        CREATE ROLE dba_witcher LOGIN PASSWORD 'DBA_Secure_2025!' CREATEROLE;
    END IF;
END
$$;

GRANT role_admin TO dba_witcher;

-- =========================================================
-- ROW LEVEL SECURITY (RLS) - PROTEÇÃO POR LINHA
-- Como cada bruxo só vê contratos de sua região ou atribuídos a ele
-- =========================================================

-- Habilitando RLS na tabela de contratos
ALTER TABLE core.contrato ENABLE ROW LEVEL SECURITY;

-- Helper function to get the current user's bruxo ID
-- This is more efficient than a subquery inside the policy
CREATE OR REPLACE FUNCTION core.get_current_bruxo_id()
RETURNS BIGINT AS $$
    SELECT id_bruxo FROM core.bruxo WHERE nome = current_user LIMIT 1;
$$ LANGUAGE sql STABLE;

-- Política 1: Usuários normais só veem contratos de aldeias com nível de segurança 'baixo' ou 'medio'
DROP POLICY IF EXISTS pol_contrato_seguranca ON core.contrato;
CREATE POLICY pol_contrato_seguranca ON core.contrato
    FOR SELECT TO role_leitor
    USING (
        id_aldeia IN (
            SELECT id_aldeia FROM core.aldeia 
            WHERE nivel_seguranca IN ('baixo', 'medio')
        )
    );

-- Política 2: Bruxos só veem contratos atribuídos a eles ou não atribuídos
DROP POLICY IF EXISTS pol_contrato_bruxo ON core.contrato;
CREATE POLICY pol_contrato_bruxo ON core.contrato
    FOR ALL TO role_editor
    USING (
        id_bruxo IS NULL OR id_bruxo = core.get_current_bruxo_id()
    );

-- Política 3: Administradores veem tudo (bypass RLS)
DROP POLICY IF EXISTS pol_contrato_admin ON core.contrato;
CREATE POLICY pol_contrato_admin ON core.contrato
    FOR ALL TO role_admin
    USING (true);

-- Habilitando RLS na tabela de auditoria (dados sensíveis)
ALTER TABLE audit.acao_log ENABLE ROW LEVEL SECURITY;

-- Política: Apenas administradores e DBA podem ver logs completos
DROP POLICY IF EXISTS pol_audit_admin ON audit.acao_log;
CREATE POLICY pol_audit_admin ON audit.acao_log
    FOR SELECT TO role_admin, dba_witcher
    USING (true);

-- Usuários normais só veem suas próprias ações
DROP POLICY IF EXISTS pol_audit_proprio_usuario ON audit.acao_log;
CREATE POLICY pol_audit_proprio_usuario ON audit.acao_log
    FOR SELECT TO role_editor, role_leitor
    USING (usuario = CURRENT_USER);

-- =========================================================
-- CONFIGURAÇÕES DE SEGURANÇA DO BANCO
-- =========================================================

-- =========================================================
-- PERMISSÕES FUTURAS AUTOMÁTICAS
-- Como garantir que novos objetos herdem permissões corretas
-- =========================================================

-- Para objetos futuros no schema core
ALTER DEFAULT PRIVILEGES IN SCHEMA core
    GRANT SELECT ON TABLES TO role_leitor;

ALTER DEFAULT PRIVILEGES IN SCHEMA core
    GRANT INSERT, UPDATE, DELETE ON TABLES TO role_editor;

ALTER DEFAULT PRIVILEGES IN SCHEMA core
    GRANT USAGE, SELECT ON SEQUENCES TO role_editor;

-- Para objetos futuros no schema audit
ALTER DEFAULT PRIVILEGES IN SCHEMA audit
    GRANT SELECT ON TABLES TO role_admin;

-- =========================================================
-- FUNÇÕES DE SEGURANÇA E MONITORAMENTO
-- =========================================================

-- Função para verificar tentativas de login falhadas
CREATE OR REPLACE FUNCTION admin.verificar_tentativas_login()
RETURNS TABLE(
    usuario TEXT,
    tentativas_falhadas BIGINT,
    ultima_tentativa TIMESTAMP WITH TIME ZONE
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        a.usuario,
        COUNT(*) as tentativas_falhadas,
        MAX(a.timestamp_acao) as ultima_tentativa
    FROM audit.acao_log a
    WHERE a.acao = 'LOGIN_FAILED'
      AND a.timestamp_acao > CURRENT_TIMESTAMP - INTERVAL '1 hour'
    GROUP BY a.usuario
    HAVING COUNT(*) >= 3
    ORDER BY tentativas_falhadas DESC;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Apenas administradores podem executar esta função
REVOKE ALL ON FUNCTION admin.verificar_tentativas_login() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION admin.verificar_tentativas_login() TO role_admin;

-- Função para listar permissões de um usuário
CREATE OR REPLACE FUNCTION admin.listar_permissoes(nome_usuario TEXT)
RETURNS TABLE(
    objeto TEXT,
    tipo_objeto TEXT,
    privilegios TEXT[]
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        tp.table_name::TEXT as objeto,
        'TABLE'::TEXT as tipo_objeto,
        array_agg(tp.privilege_type) as privilegios
    FROM information_schema.table_privileges tp
    WHERE tp.grantee = nome_usuario
    GROUP BY tp.table_name

    UNION ALL

    SELECT 
        r.routine_name::TEXT as objeto,
        'FUNCTION'::TEXT as tipo_objeto,
        array_agg(r.privilege_type) as privilegios
    FROM information_schema.routine_privileges r
    WHERE r.grantee = nome_usuario
    GROUP BY r.routine_name;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

GRANT EXECUTE ON FUNCTION admin.listar_permissoes(TEXT) TO role_admin;

-- =========================================================
-- TRIGGERS DE SEGURANÇA
-- =========================================================

-- Função para detectar tentativas de SQL Injection
CREATE OR REPLACE FUNCTION audit.detectar_sql_injection()
RETURNS TRIGGER AS $$
BEGIN
    -- Detecta padrões suspeitos em campos de texto
    IF NEW.descricao ~* '(drop|delete|truncate|alter|exec|script|union|select.*from)' OR
       NEW.titulo ~* '(drop|delete|truncate|alter|exec|script|union|select.*from)' THEN

        INSERT INTO audit.acao_log (
            tabela_nome, registro_id, acao, dados_novos, observacoes
        ) VALUES (
            'SECURITY_ALERT', 
            COALESCE(NEW.id_contrato, 0), 
            'SQL_INJECTION_ATTEMPT',
            row_to_json(NEW),
            'Possível tentativa de SQL Injection detectada em: ' || TG_TABLE_NAME
        );

        -- Opcional: Bloquear a operação (descomente se necessário)
        -- RAISE EXCEPTION 'Conteúdo não permitido detectado. Operação bloqueada.';
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Aplicar trigger de segurança na tabela de contratos
DROP TRIGGER IF EXISTS tr_contrato_security ON core.contrato;
CREATE TRIGGER tr_contrato_security
    BEFORE INSERT OR UPDATE ON core.contrato
    FOR EACH ROW EXECUTE FUNCTION audit.detectar_sql_injection();

-- =========================================================
-- VIEW DE MONITORAMENTO DE SEGURANÇA
-- =========================================================

CREATE OR REPLACE VIEW admin.vw_security_dashboard AS
SELECT 
    'Conexões ativas' as metrica,
    COUNT(*)::TEXT as valor
FROM pg_stat_activity 
WHERE state = 'active'

UNION ALL

SELECT 
    'Usuários únicos conectados' as metrica,
    COUNT(DISTINCT usename)::TEXT as valor
FROM pg_stat_activity

UNION ALL

SELECT 
    'Transações longas (>30s)' as metrica,
    COUNT(*)::TEXT as valor
FROM pg_stat_activity 
WHERE state IN ('active', 'idle in transaction')
  AND query_start < CURRENT_TIMESTAMP - INTERVAL '30 seconds'

UNION ALL

SELECT 
    'Alertas de segurança (última hora)' as metrica,
    COUNT(*)::TEXT as valor
FROM audit.acao_log 
WHERE acao = 'SQL_INJECTION_ATTEMPT'
  AND timestamp_acao > CURRENT_TIMESTAMP - INTERVAL '1 hour';

-- Permissões na view de segurança
GRANT SELECT ON admin.vw_security_dashboard TO role_admin, dba_witcher;

-- =========================================================
-- SCRIPT DE ROTAÇÃO DE SENHAS
-- =========================================================

-- Função para gerar senhas seguras automaticamente
CREATE OR REPLACE FUNCTION admin.gerar_senha_segura()
RETURNS TEXT AS $$
DECLARE
    caracteres TEXT := 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789!@#$%^&*';
    senha TEXT := '';
    i INTEGER;
BEGIN
    FOR i IN 1..16 LOOP
        senha := senha || substr(caracteres, (random() * length(caracteres) + 1)::INTEGER, 1);
    END LOOP;
    RETURN senha;
END;
$$ LANGUAGE plpgsql;

-- Apenas DBA pode executar geração de senhas
GRANT EXECUTE ON FUNCTION admin.gerar_senha_segura() TO dba_witcher;

-- =========================================================
-- BACKUP DE CONFIGURAÇÕES DE SEGURANÇA
-- =========================================================

-- View para fazer backup das configurações de roles e permissões
CREATE OR REPLACE VIEW admin.vw_backup_security AS
SELECT 
    'ROLE' as tipo_objeto,
    rolname as nome,
    CASE 
        WHEN rolsuper THEN 'SUPERUSER'
        WHEN rolcreaterole THEN 'CREATEROLE'
        WHEN rolcreatedb THEN 'CREATEDB'
        ELSE 'NORMAL'
    END as privilegios,
    rolvaliduntil as validade
FROM pg_roles
WHERE rolname NOT LIKE 'pg_%'
  AND rolname NOT IN ('postgres', 'rds_%')

UNION ALL

SELECT 
    'GRANT' as tipo_objeto,
    grantee as nome,
    privilege_type as privilegios,
    NULL as validade
FROM information_schema.table_privileges
WHERE table_schema IN ('core', 'audit', 'admin');

GRANT SELECT ON admin.vw_backup_security TO dba_witcher;

-- =========================================================
-- COMENTÁRIOS EDUCATIVOS
-- =========================================================

COMMENT ON ROLE role_base_bruxo IS 'Role base com privilégios mínimos - Como um iniciado Víbora';
COMMENT ON ROLE role_leitor IS 'Acesso somente leitura - Como um escriba da biblioteca';
COMMENT ON ROLE role_editor IS 'Pode modificar dados - Como um bruxo ativo em campo';
COMMENT ON ROLE role_admin IS 'Controle total - Como um Mestre da Escola da Víbora';

COMMENT ON POLICY pol_contrato_seguranca ON core.contrato IS 'RLS: Filtra contratos por nível de segurança da aldeia';
COMMENT ON POLICY pol_contrato_bruxo ON core.contrato IS 'RLS: Bruxos só veem contratos próprios ou disponíveis';

COMMENT ON FUNCTION admin.verificar_tentativas_login() IS 'Detecta tentativas de força bruta - Primeira linha de defesa';
COMMENT ON FUNCTION audit.detectar_sql_injection() IS 'Trigger que identifica padrões suspeitos de SQL Injection';

-- =========================================================
-- MENSAGEM FINAL
-- =========================================================

DO $$
BEGIN
    RAISE NOTICE '🐍 Segurança da Escola da Víbora implementada com sucesso!';
    RAISE NOTICE '🔐 RLS ativo, usuários criados, monitoramento configurado';
    RAISE NOTICE '⚠️  IMPORTANTE: Altere as senhas padrão em produção!';
END;
$$;
