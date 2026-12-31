-- Diagnóstico de seguridad do acesso público (SOMENTE LEITURA)
--
-- Mostra, sem tocar em nada e sem devolver nenhum dado de clientes/usuários, o que o papel
-- "anon" (visitante com a chave pública) consegue ler ou executar hoje no projeto:
--   * tabelas/views do schema public: RLS ligado? o que anon e authenticated podem fazer?
--   * políticas RLS (public e storage), triggers, funções, buckets de storage
--
-- Como usar: Supabase Dashboard -> SQL Editor -> colar este arquivo inteiro -> Run.
-- O resultado é UMA célula JSON (coluna "diagnostico"): copie o conteúdo e envie.
-- Antes de compartilhar, olhe rapidamente se alguma política cita e-mails ou IDs pessoais
-- fixos no texto e, se citar, troque por ***.

SELECT jsonb_pretty(jsonb_build_object(

  -- Tabelas e views do schema public, com RLS e privilégios de anon / authenticated
  'tabelas', (
    SELECT coalesce(jsonb_agg(jsonb_build_object(
      'nome', c.relname,
      'tipo', CASE c.relkind WHEN 'r' THEN 'tabela' WHEN 'p' THEN 'tabela_particionada'
                             WHEN 'v' THEN 'view' WHEN 'm' THEN 'view_materializada' END,
      'rls_ativo', c.relrowsecurity,
      'rls_forcado', c.relforcerowsecurity,
      'security_invoker', CASE WHEN c.relkind IN ('v', 'm')
                               THEN coalesce('security_invoker=true' = ANY (c.reloptions), false) END,
      'anon', jsonb_build_object(
        'select', has_table_privilege('anon', c.oid, 'SELECT'),
        'insert', has_table_privilege('anon', c.oid, 'INSERT'),
        'update', has_table_privilege('anon', c.oid, 'UPDATE'),
        'delete', has_table_privilege('anon', c.oid, 'DELETE')),
      'authenticated', jsonb_build_object(
        'select', has_table_privilege('authenticated', c.oid, 'SELECT'),
        'insert', has_table_privilege('authenticated', c.oid, 'INSERT'),
        'update', has_table_privilege('authenticated', c.oid, 'UPDATE'),
        'delete', has_table_privilege('authenticated', c.oid, 'DELETE'))
    ) ORDER BY c.relname), '[]'::jsonb)
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public' AND c.relkind IN ('r', 'p', 'v', 'm')
  ),

  -- Políticas RLS das tabelas do app e do storage
  'politicas', (
    SELECT coalesce(jsonb_agg(jsonb_build_object(
      'schema', schemaname,
      'tabela', tablename,
      'politica', policyname,
      'comando', cmd,
      'papeis', roles,
      'permissiva', permissive,
      'using', qual,
      'with_check', with_check
    ) ORDER BY schemaname, tablename, policyname), '[]'::jsonb)
    FROM pg_policies
    WHERE schemaname IN ('public', 'storage')
  ),

  -- Triggers do schema public (que não sejam internos do Postgres)
  'triggers', (
    SELECT coalesce(jsonb_agg(jsonb_build_object(
      'tabela', c.relname,
      'trigger', t.tgname,
      'ativo', t.tgenabled <> 'D',
      'definicao', pg_get_triggerdef(t.oid)
    ) ORDER BY c.relname, t.tgname), '[]'::jsonb)
    FROM pg_trigger t
    JOIN pg_class c ON c.oid = t.tgrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public' AND NOT t.tgisinternal
  ),

  -- Funções do schema public (fora as de extensões): quem pode executar e com que privilégios
  'funcoes', (
    SELECT coalesce(jsonb_agg(jsonb_build_object(
      'nome', p.proname,
      'argumentos', pg_get_function_identity_arguments(p.oid),
      'security_definer', p.prosecdef,
      'anon_executa', has_function_privilege('anon', p.oid, 'EXECUTE'),
      'authenticated_executa', has_function_privilege('authenticated', p.oid, 'EXECUTE')
    ) ORDER BY p.proname), '[]'::jsonb)
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.prokind = 'f'
      AND NOT EXISTS (SELECT 1 FROM pg_depend d WHERE d.objid = p.oid AND d.deptype = 'e')
  ),

  -- Buckets de storage (públicos ou privados, limites)
  'buckets', (
    SELECT coalesce(jsonb_agg(jsonb_build_object(
      'id', b.id,
      'publico', b.public,
      'limite_bytes', b.file_size_limit,
      'mime_permitidos', b.allowed_mime_types
    ) ORDER BY b.id), '[]'::jsonb)
    FROM storage.buckets b
  )

)) AS diagnostico;
