-- Diagnóstico de Auth e usuários (SOMENTE LEITURA)
--
-- Complementa database/diagnostico-seguranca-publica.sql. As políticas RLS do projeto assumem
-- que toda conta autenticada ("authenticated") é da equipe do escritório. Por isso o cadastro
-- público (sign up) do Supabase Auth precisa estar DESLIGADO, e só deve existir em auth.users
-- quem realmente pertence à equipe.
--
-- Este script só devolve código de função/trigger e CONTAGENS agregadas: nenhum e-mail, nome
-- ou dado pessoal.
--
-- Como usar: Supabase Dashboard -> SQL Editor -> colar este arquivo inteiro -> Run.
-- O resultado é UMA célula JSON (coluna "diagnostico"): copie o conteúdo e envie.

SELECT jsonb_pretty(jsonb_build_object(

  -- Triggers em auth.users (ex.: sincronização automática com public.usuarios)
  'triggers_auth_users', (
    SELECT coalesce(jsonb_agg(jsonb_build_object(
      'trigger', t.tgname,
      'ativo', t.tgenabled <> 'D',
      'definicao', pg_get_triggerdef(t.oid)
    ) ORDER BY t.tgname), '[]'::jsonb)
    FROM pg_trigger t
    JOIN pg_class c ON c.oid = t.tgrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'auth' AND c.relname = 'users' AND NOT t.tgisinternal
  ),

  -- Código da função de sincronização que existe em public (só a definição)
  'funcao_sync_auth_user_to_usuarios', (
    SELECT pg_get_functiondef(p.oid)
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public' AND p.proname = 'sync_auth_user_to_usuarios'
    LIMIT 1
  ),

  -- Contagens de auth.users (sem e-mails)
  'auth_users', (
    SELECT jsonb_build_object(
      'total', count(*),
      'email_nao_confirmado', count(*) FILTER (WHERE u.email_confirmed_at IS NULL),
      'anonimos', count(*) FILTER (WHERE coalesce(to_jsonb(u) ->> 'is_anonymous', 'false') = 'true'),
      'com_role_nos_metadados', count(*) FILTER (WHERE u.raw_user_meta_data ? 'role'),
      'criados_ultimos_30_dias', count(*) FILTER (WHERE u.created_at > now() - interval '30 days'),
      'criados_ultimos_180_dias', count(*) FILTER (WHERE u.created_at > now() - interval '180 days'),
      'login_ultimos_30_dias', count(*) FILTER (WHERE u.last_sign_in_at > now() - interval '30 days'),
      'primeiro_cadastro', min(u.created_at),
      'ultimo_cadastro', max(u.created_at),
      'por_provedor', (
        SELECT coalesce(jsonb_object_agg(s.provedor, s.qtd), '{}'::jsonb)
        FROM (
          SELECT coalesce(a.raw_app_meta_data ->> 'provider', '?') AS provedor, count(*) AS qtd
          FROM auth.users a
          GROUP BY 1
        ) s
      )
    )
    FROM auth.users u
  ),

  -- Cadastro interno (public.usuarios): quantos por papel
  'usuarios_internos', (
    SELECT jsonb_build_object(
      'total', count(*),
      'ativos', count(*) FILTER (WHERE x.ativo),
      'por_role', (
        SELECT coalesce(jsonb_object_agg(s.papel, s.qtd), '{}'::jsonb)
        FROM (SELECT y.role AS papel, count(*) AS qtd FROM public.usuarios y GROUP BY y.role) s
      )
    )
    FROM public.usuarios x
  ),

  -- Divergências (só contagens): quem tem login mas não está no cadastro interno, e vice-versa
  'divergencias', jsonb_build_object(
    'auth_sem_cadastro_interno', (
      SELECT count(*) FROM auth.users a
      WHERE NOT EXISTS (SELECT 1 FROM public.usuarios u WHERE u.id = a.id)
    ),
    'cadastro_interno_sem_auth', (
      SELECT count(*) FROM public.usuarios u
      WHERE NOT EXISTS (SELECT 1 FROM auth.users a WHERE a.id = u.id)
    )
  )

)) AS diagnostico;
