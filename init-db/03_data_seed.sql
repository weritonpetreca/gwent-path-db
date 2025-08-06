-- =========================================================
-- The Witcher DB 2.0 - Dados de Exemplo (Seed Data)
-- DML - ESCOLA DO URSO: POVOANDO A FORTALEZA
-- =========================================================

-- Antes de inserir dados, configuramos o ambiente
SET search_path TO core, audit, admin, public;

-- =========================================================
-- PREPARAÇÃO: CRIANDO PARTIÇÕES NECESSÁRIAS
-- Antes de inserir contratos, garantimos que os "baús" mensais existem
-- =========================================================
DO $$
BEGIN
    -- Cria dinamicamente as partições para os últimos 4 meses, cobrindo
    -- o range de 90 dias dos dados históricos e garantindo que o mês atual esteja incluído.
    PERFORM admin.create_monthly_partition('contrato', (CURRENT_DATE - INTERVAL '3 months')::DATE);
    PERFORM admin.create_monthly_partition('contrato', (CURRENT_DATE - INTERVAL '2 months')::DATE);
    PERFORM admin.create_monthly_partition('contrato', (CURRENT_DATE - INTERVAL '1 month')::DATE);
    PERFORM admin.create_monthly_partition('contrato', CURRENT_DATE::DATE);
END
$$;

-- =========================================================
-- TÉCNICA DML #1: INSERÇÕES EM LOTE (BATCH INSERT)
-- Como recrutar vários bruxos de uma vez para Kaer Morhen
-- Performance: até 10x mais rápido que inserções individuais
-- =========================================================

-- Inserindo aldeias dos Reinos do Norte
INSERT INTO core.aldeia (nome, regiao, populacao, nivel_seguranca) VALUES
    ('Novigrad', 'Redania', 30000, 'alto'),
    ('Oxenfurt', 'Redania', 15000, 'medio'),
    ('Tretogor', 'Redania', 12000, 'medio'),
    ('Velen (Aldeia)', 'Velen', 500, 'baixo'),
    ('Mulbrydale', 'Velen', 300, 'baixo'),
    ('Lindenvale', 'Velen', 200, 'baixo'),
    ('Kaer Trolde', 'Skellige', 8000, 'alto'),
    ('Ard Skellig', 'Skellige', 5000, 'medio'),
    ('Spikeroog', 'Skellige', 2000, 'medio'),
    ('Beauclair', 'Toussaint', 25000, 'alto'),
    ('Dun Tynne', 'Toussaint', 3000, 'medio')
ON CONFLICT (nome) DO NOTHING; -- Evita erro se executar duas vezes

-- Inserindo monstros do bestiário com arrays de fraquezas e resistências
INSERT INTO core.monstro (especie, categoria, nivel_perigo, recompensa_base, descricao, fraquezas, resistencias, habitat) VALUES
    ('Nekker', 'Ogróide', 2, 50.00, 'Pequenas criaturas que atacam em grupos numerosos', 
     ARRAY['Óleo de Ogróide', 'Bomba Dimeritium'], ARRAY['Veneno'], 'Florestas e cavernas'),

    ('Drowner', 'Necrógio', 3, 80.00, 'Mortos-vivos aquáticos que habitam pântanos',
     ARRAY['Óleo de Necrógio', 'Sinal Igni'], ARRAY['Frio'], 'Pântanos e rios'),

    ('Grifo', 'Híbrido', 5, 300.00, 'Criatura alada poderosa com instintos territoriais',
     ARRAY['Óleo Híbrido', 'Besta'], ARRAY['Cortes superficiais'], 'Montanhas e penhascos'),

    ('Leshen', 'Relicário', 7, 500.00, 'Espírito ancestral protetor da floresta',
     ARRAY['Óleo de Relicário', 'Dimeritium'], ARRAY['Flechas normais', 'Magia elementar'], 'Florestas antigas'),

    ('Katakan', 'Vampiro', 8, 800.00, 'Vampiro superior com capacidades de transformação',
     ARRAY['Óleo Vampírico', 'Prata', 'Sol'], ARRAY['Magia mental', 'Veneno'], 'Cidades e cemitérios'),

    ('Dragão', 'Draconídeo', 10, 2000.00, 'A mais temida das criaturas, rara e extremamente perigosa',
     ARRAY['Besta draconídia', 'Dimeritium'], ARRAY['Fogo', 'Gelo', 'Magia'], 'Montanhas isoladas'),

    ('Basilisco', 'Draconídeo', 6, 400.00, 'Lagarto gigante com hálito venenoso',
     ARRAY['Óleo Draconídeo', 'Bomba Grapeshot'], ARRAY['Veneno'], 'Cavernas profundas'),

    ('Forktail', 'Draconídeo', 7, 450.00, 'Dragão menor mas igualmente letal',
     ARRAY['Óleo Draconídeo', 'Aard'], ARRAY['Fogo'], 'Pântanos e florestas'),

    ('Bruxa', 'Relicário', 4, 180.00, 'Espírito maligno de mulher que morreu tragicamente',
     ARRAY['Óleo de Relicário', 'Yrden'], ARRAY['Ataques físicos normais'], 'Casas abandonadas'),

    ('Arachas', 'Insectóide', 5, 250.00, 'Aranha gigante venenosa com carapaça resistente',
     ARRAY['Óleo Insectóide', 'Igni'], ARRAY['Cortes', 'Perfurações'], 'Cavernas e florestas')
ON CONFLICT (especie) DO UPDATE SET
    nivel_perigo = EXCLUDED.nivel_perigo,
    recompensa_base = EXCLUDED.recompensa_base,
    descricao = EXCLUDED.descricao,
    fraquezas = EXCLUDED.fraquezas,
    resistencias = EXCLUDED.resistencias;

-- Inserindo bruxos das diferentes escolas
INSERT INTO core.bruxo (nome, escola, nivel, especializacao, ativo) VALUES
    ('Geralt de Rívia', 'Lobo', 95, 'Combate corpo a corpo e sinais', true),
    ('Vesemir', 'Lobo', 88, 'Mestre de armas e alquimia', true),
    ('Eskel', 'Lobo', 85, 'Sinais defensivos e rastreamento', true),
    ('Lambert', 'Lobo', 82, 'Combate agressivo e bombas', true),
    ('Letho de Gulet', 'Víbora', 90, 'Assassinato e furtividade', true), -- Linha re-digitada para garantir UTF-8
    ('Gaetan', 'Gato', 78, 'Velocidade e reflexos', false), -- Inativo devido a trauma
    ('Coën', 'Grifo', 80, 'Magia e sinais avançados', false), -- Falecido
    ('Berengar', 'Lobo', 75, 'Sobrevivência e rastreamento', false), -- Aposentado
    ('Auberon Muircetach', 'Grifo', 92, 'Magia élfica antiga', true),
    ('Keldar', 'Víbora', 77, 'Venenos e alquimia', true)
ON CONFLICT DO NOTHING;

-- =========================================================
-- TÉCNICA DML #2: TRANSAÇÕES COMPLEXAS COM SAVEPOINTS
-- Como Geralt planeja uma sequência de ações com pontos de retorno
-- =========================================================

BEGIN;
    -- Savepoint antes de inserir contratos críticos
    SAVEPOINT antes_contratos_criticos;

    -- Inserindo contratos usando JOINs para obter IDs automaticamente
    INSERT INTO core.contrato (
        titulo, descricao, recompensa, status, data_postagem, 
        id_aldeia, id_monstro, id_bruxo, observacoes
    )
    SELECT 
        'Grifo das Montanhas de Oxenfurt',
        'Grifo territorial está atacando caravanas comerciais na rota principal',
        350.00,
        'aberto',
        '2025-07-15',
        a.id_aldeia,
        m.id_monstro,
        NULL, -- Ainda não atribuído a bruxo específico
        'Prioridade alta - rota comercial importante'
    FROM core.aldeia a, core.monstro m
    WHERE a.nome = 'Oxenfurt' AND m.especie = 'Grifo';

    -- Contrato para Leshen em Velen
    INSERT INTO core.contrato (
        titulo, descricao, recompensa, status, data_postagem,
        id_aldeia, id_monstro, id_bruxo, observacoes
    )
    SELECT 
        'Leshen Ancestral de Velen',
        'Espírito florestal está impedindo colheita e caça na região',
        600.00,
        'em_progresso',
        '2025-07-10',
        a.id_aldeia,
        m.id_monstro,
        b.id_bruxo,
        'Geralt já está investigando. Requer rituais especiais.'
    FROM core.aldeia a, core.monstro m, core.bruxo b
    WHERE a.nome = 'Velen (Aldeia)' AND m.especie = 'Leshen' AND b.nome = 'Geralt de Rívia';

    -- Salvando ponto antes de contratos menores
    SAVEPOINT antes_contratos_menores;

    -- Batch de contratos menores
    INSERT INTO core.contrato (
        titulo, descricao, recompensa, status, data_postagem,
        id_aldeia, id_monstro, observacoes
    )
    VALUES 
        ('Nekkers no Bosque', 'Grupo de nekkers atacando lenhadores', 120.00, 'aberto', '2025-07-20', 
         (SELECT id_aldeia FROM core.aldeia WHERE nome = 'Mulbrydale'),
         (SELECT id_monstro FROM core.monstro WHERE especie = 'Nekker'),
         'Contrato simples, ideal para bruxo júnior'),

        ('Drowners do Pântano', 'Criaturas aquáticas ameaçando pescadores', 180.00, 'aberto', '2025-07-18',
         (SELECT id_aldeia FROM core.aldeia WHERE nome = 'Lindenvale'),
         (SELECT id_monstro FROM core.monstro WHERE especie = 'Drowner'),
         'Cuidado com terreno pantanoso'),

        ('Bruxa da Casa Velha', 'Espírito assombra casa abandonada', 200.00, 'concluido', '2025-07-05',
         (SELECT id_aldeia FROM core.aldeia WHERE nome = 'Tretogor'),
         (SELECT id_monstro FROM core.monstro WHERE especie = 'Bruxa'),
         'Resolvido por bruxo local. Pago em moedas.');

-- Confirma toda a transação
COMMIT;

-- =========================================================
-- TÉCNICA DML #3: UPSERT AVANÇADO
-- Como atualizar estatísticas de bruxos após missões
-- =========================================================

-- Simulando atualização de nível de Geralt após concluir contratos
INSERT INTO core.bruxo (nome, escola, nivel, especializacao, ativo)
VALUES ('Geralt de Rívia', 'Lobo', 96, 'Combate corpo a corpo e sinais avançados', true)
ON CONFLICT (nome) DO UPDATE SET
    nivel = GREATEST(core.bruxo.nivel, EXCLUDED.nivel), -- Só aumenta, nunca diminui
    especializacao = EXCLUDED.especializacao,
    updated_at = CURRENT_TIMESTAMP;

-- =========================================================
-- TÉCNICA DML #4: UPDATE CONDICIONAL COM JOINS
-- Como atribuir contratos a bruxos baseado em especialização
-- =========================================================

-- Atribuir contratos de draconídeos a bruxos mais experientes (nível >= 80)
UPDATE core.contrato 
SET id_bruxo = subquery.id_bruxo,
    status = 'em_progresso',
    observacoes = COALESCE(observacoes, '') || ' - Atribuído automaticamente por nível de experiência'
FROM (
    SELECT DISTINCT ON (c.id_contrato)
        c.id_contrato,
        b.id_bruxo
    FROM core.contrato c
    JOIN core.monstro m ON c.id_monstro = m.id_monstro
    JOIN core.bruxo b ON b.ativo = true AND b.nivel >= 80
    WHERE c.status = 'aberto' 
      AND m.categoria = 'Draconídeo'
      AND c.id_bruxo IS NULL
    ORDER BY c.id_contrato, b.nivel DESC
) subquery
WHERE core.contrato.id_contrato = subquery.id_contrato;

-- =========================================================
-- DADOS DE TESTE PARA PERFORMANCE E MONITORAMENTO
-- =========================================================

DO $$
DECLARE
    i INTEGER;
    random_aldeia INTEGER;
    random_monstro INTEGER;
    random_bruxo INTEGER;
    data_aleatoria DATE;
BEGIN
    -- Inserir 100 contratos históricos para testes de performance
    FOR i IN 1..100 LOOP
        SELECT id_aldeia INTO random_aldeia 
        FROM core.aldeia ORDER BY RANDOM() LIMIT 1;

        SELECT id_monstro INTO random_monstro 
        FROM core.monstro ORDER BY RANDOM() LIMIT 1;

        -- 30% dos contratos históricos não têm bruxo atribuído
        IF RANDOM() > 0.3 THEN
            SELECT id_bruxo INTO random_bruxo 
            FROM core.bruxo WHERE ativo = true ORDER BY RANDOM() LIMIT 1;
        ELSE
            random_bruxo := NULL;
        END IF;

        -- Data aleatória nos últimos 3 meses
        data_aleatoria := CURRENT_DATE - (RANDOM() * 90)::INTEGER;

        INSERT INTO core.contrato (
            titulo, descricao, recompensa, status, data_postagem,
            id_aldeia, id_monstro, id_bruxo
        ) VALUES (
            'Contrato Histórico #' || i,
            'Descrição de contrato gerado para testes de performance',
            (RANDOM() * 800 + 50)::NUMERIC(12,2),
            CASE 
                WHEN RANDOM() < 0.7 THEN 'concluido'
                WHEN RANDOM() < 0.9 THEN 'aberto'
                ELSE 'cancelado'
            END,
            data_aleatoria,
            random_aldeia,
            random_monstro,
            random_bruxo
        );
    END LOOP;

    RAISE NOTICE 'Inseridos 100 contratos históricos para testes de performance';
END
$$;

-- =========================================================
-- REFRESH DA VIEW MATERIALIZADA
-- Como atualizar o mapa de situação após novas missões
-- =========================================================

SELECT admin.refresh_dashboard();

-- =========================================================
-- ESTATÍSTICAS FINAIS
-- =========================================================

-- Mostrar estatísticas dos dados inseridos
SELECT 'Aldeias cadastradas: ' || COUNT(*) FROM core.aldeia
UNION ALL
SELECT 'Monstros no bestiário: ' || COUNT(*) FROM core.monstro  
UNION ALL
SELECT 'Bruxos registrados: ' || COUNT(*) FROM core.bruxo
UNION ALL
SELECT 'Contratos totais: ' || COUNT(*) FROM core.contrato
UNION ALL
SELECT 'Contratos em aberto: ' || COUNT(*) FROM core.contrato WHERE status = 'aberto';

-- Verificar distribuição por partições
SELECT 
    schemaname,
    relname as tablename,
    n_tup_ins as linhas_inseridas
FROM pg_stat_user_tables 
WHERE relname LIKE 'contrato%'
ORDER BY relname;

DO $$
BEGIN
    RAISE NOTICE 'Seed data carregado com sucesso! 🐺⚔️';
    RAISE NOTICE 'O banco está populado e pronto para caçar bugs e consultas lentas!';
END;
$$