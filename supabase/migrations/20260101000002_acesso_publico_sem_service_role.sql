-- =====================================================================
-- Acesso público com privilégio mínimo
--
-- O site público (visitantes = role "anon") precisa de poucas coisas além de ler os
-- posts publicados: mostrar o nome do autor, listar a equipe, curtir posts e manter o
-- contador de comentários. Cada necessidade vira aqui um ponto de acesso mínimo, para que
-- o front funcione somente com a chave publicável e respeitando o RLS:
--
--   1) public.autor_nome(posts_sociais)  coluna calculada: só o NOME do autor
--   2) public.equipe_publica()           só os campos que a página Equipe já exibe
--   3) public.ajustar_likes_post()       +1 / -1 atômico em posts publicados
--   4) trigger de comentários            contador sempre igual ao nº de aprovados
--   5) "anon" sem acesso direto a public.usuarios
--   6) audit_log                         visitantes não podem mais inserir linhas
--
-- Este arquivo é ADITIVO e IDEMPOTENTE: não altera dados nem recria tabelas, então pode
-- rodar mais de uma vez e também no SQL Editor de produção, ANTES de publicar o front
-- que o utiliza (o front antigo continua funcionando com ele aplicado).
-- Só usa objetos que o front já consome: usuarios, posts_sociais e comentarios_sociais
-- (nome atual da tabela de comentários; antes de 29/01/2025 chamava-se comentarios_posts_social).
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1) Nome do autor do post (sem expor e-mail nem outros campos de usuarios)
--    Uso: supabase.from('posts_sociais').select('*, autor_nome')
-- ---------------------------------------------------------------------
create or replace function public.autor_nome(p public.posts_sociais)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select u.nome::text from public.usuarios u where u.id = p.autor
$$;

revoke all on function public.autor_nome(public.posts_sociais) from public;
grant execute on function public.autor_nome(public.posts_sociais) to anon, authenticated;

-- ---------------------------------------------------------------------
-- 2) Equipe pública: ativos que são da equipe ou sócios, só com os campos exibidos
--    na página Equipe / seção Especialistas (inclui e-mail e WhatsApp, que já são
--    links públicos de contato). Nada de documento, endereço, nascimento, role etc.
--    Uso: supabase.rpc('equipe_publica')  ->  array JSON
-- ---------------------------------------------------------------------
create or replace function public.equipe_publica()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(to_jsonb(m) order by m.nome), '[]'::jsonb)
  from (
    select u.id, u.email, u.titulo, u.nome, u.posicao, u.educacao,
           u.especialidades, u.bio, u.redes_sociais, u.whatsapp, u.ativo, u.equipe
    from public.usuarios u
    where u.ativo = true and (u.equipe = true or u.posicao = 'Socio')
  ) m
$$;

revoke all on function public.equipe_publica() from public;
grant execute on function public.equipe_publica() to anon, authenticated;

-- ---------------------------------------------------------------------
-- 3) Curtir / descurtir: +1 ou -1 atômico, nunca abaixo de 0, só em posts publicados.
--    Substitui o antigo UPDATE com o total calculado no navegador (que perdia curtidas
--    simultâneas e exigia permitir UPDATE em posts_sociais para visitantes).
--    Devolve o total atual, ou null se o post não existe / não está publicado.
-- ---------------------------------------------------------------------
create or replace function public.ajustar_likes_post(p_post_id uuid, p_delta integer)
returns integer
language sql
volatile
security definer
set search_path = ''
as $$
  update public.posts_sociais
     set likes = greatest(0, coalesce(likes, 0) + sign(p_delta)::integer)
   where id = p_post_id and publicado = true
  returning likes
$$;

revoke all on function public.ajustar_likes_post(uuid, integer) from public;
grant execute on function public.ajustar_likes_post(uuid, integer) to anon, authenticated;

-- ---------------------------------------------------------------------
-- 4) Contador de comentários mantido no banco (recalcula, não soma): um visitante pode
--    comentar, mas não pode editar posts_sociais, e o total vindo do navegador não é confiável.
--    Conta só os aprovados, que são os exibidos.
-- ---------------------------------------------------------------------
create or replace function public.sincronizar_contador_comentarios()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op in ('INSERT', 'UPDATE') then
    update public.posts_sociais p
       set comentarios = (
         select count(*) from public.comentarios_sociais c
          where c.post_id = new.post_id and c.aprovado
       )
     where p.id = new.post_id;
  end if;

  if tg_op = 'DELETE' or (tg_op = 'UPDATE' and old.post_id is distinct from new.post_id) then
    update public.posts_sociais p
       set comentarios = (
         select count(*) from public.comentarios_sociais c
          where c.post_id = old.post_id and c.aprovado
       )
     where p.id = old.post_id;
  end if;

  return null;
end;
$$;

drop trigger if exists comentarios_sociais_contador on public.comentarios_sociais;
create trigger comentarios_sociais_contador
  after insert or delete or update of aprovado, post_id on public.comentarios_sociais
  for each row execute function public.sincronizar_contador_comentarios();

-- Função de trigger: ninguém precisa (nem deve) chamá-la diretamente
revoke all on function public.sincronizar_contador_comentarios() from public, anon, authenticated;

-- ---------------------------------------------------------------------
-- 5) Visitantes não leem public.usuarios diretamente (só pelos pontos acima).
--    O front logado usa o JWT do usuário (role authenticated), não é afetado.
-- ---------------------------------------------------------------------
revoke all on table public.usuarios from anon;

-- ---------------------------------------------------------------------
-- 6) audit_log: a política "Sistema pode insertar en audit log" (WITH CHECK true, role public)
--    deixava QUALQUER visitante inserir linhas de auditoria falsas com a chave pública.
--    Nada no app nem no banco grava nessa tabela (as funções de auditoria só preenchem
--    colunas das próprias tabelas), e service_role/owner ignoram o RLS de qualquer forma.
--    A leitura segue restrita a admins.
-- ---------------------------------------------------------------------
drop policy if exists "Sistema pode insertar en audit log" on public.audit_log;

notify pgrst, 'reload schema';
