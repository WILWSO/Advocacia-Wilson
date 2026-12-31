-- =====================================================================
-- LINHA DE BASE LOCAL (APROXIMADA) DO SCHEMA DO PROJETO
-- =====================================================================
-- Reconstruída a partir de database/ (schema.sql, clientes-schema.sql, audiencias-schema.sql,
-- comentarios-social-schema.sql, rls-policies.sql e as migrations/fixes posteriores).
-- Esses scripts não podem ser aplicados em sequência tal como estão: schema.sql referencia
-- "clientes" antes de criá-la e ainda tem audiencias JSONB, e rls-policies.sql referencia tabelas
-- que foram removidas.
--
-- NÃO é um dump de produção. Para paridade exata, gere um dump apenas do esquema
-- (supabase db dump --linked) e substitua este arquivo.
--
-- Diferenças deliberadas em relação aos scripts do repositório:
--  * Sem views (view_processos_completos / view_comentarios_count): o front não as usa e uma view
--    criada por "postgres" ignoraria RLS.
--  * processos_juridicos: a política de UPDATE do repositório compara colunas com subconsultas
--    auto-referenciadas (falham com mais de uma linha). A mesma regra de negócio (só admin altera
--    título e advogado responsável; assistente não altera status) é aplicada por trigger.
--  * clientes: sem restrição de nome_completo no banco (os fixes do repositório a moveram para o front).
--  * Funções SECURITY DEFINER com search_path fixo.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Funções utilitárias e de auditoria
-- ---------------------------------------------------------------------
create or replace function public.update_data_atualizacao()
returns trigger
language plpgsql
as $$
begin
  new.data_atualizacao = now();
  return new;
end;
$$;

create or replace function public.audit_creado_por()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if exists (select 1 from public.usuarios where id = auth.uid()) then
    new.creado_por = auth.uid();
    new.atualizado_por = auth.uid();
  else
    raise warning 'Usuario % no encontrado en tabla usuarios. Registro creado sin creado_por.', auth.uid();
    new.creado_por = null;
    new.atualizado_por = null;
  end if;
  return new;
end;
$$;

create or replace function public.audit_atualizado_por()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if exists (select 1 from public.usuarios where id = auth.uid()) then
    new.atualizado_por = auth.uid();
  else
    raise warning 'Usuario % no encontrado en tabla usuarios. Update sin atualizado_por.', auth.uid();
    new.atualizado_por = null;
  end if;
  new.data_atualizacao = now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------
-- usuarios (id = auth.users.id)
-- ---------------------------------------------------------------------
create table public.usuarios (
  id uuid primary key default gen_random_uuid(),
  email varchar(255) not null unique,
  titulo text,
  nome varchar(255) not null,
  nome_completo text,
  foto_perfil_url text,
  data_nascimento date,
  role varchar(20) not null check (role in ('admin', 'advogado', 'assistente')),
  posicao varchar(20) not null check (posicao in ('Socio', 'Associado', 'Parceiro')),
  ativo boolean default true,
  tipo_documento text,
  numero_documento text,
  whatsapp text,
  redes_sociais jsonb,
  endereco text,
  numero text,
  cidade text,
  estado text,
  cep text,
  pais text default 'Brasil',
  equipe boolean default false,
  educacao text[],
  especialidades text[],
  bio text,
  data_criacao timestamptz default now(),
  data_atualizacao timestamptz default now(),
  creado_por uuid references public.usuarios (id) on delete set null,
  atualizado_por uuid references public.usuarios (id) on delete set null
);

create index idx_usuarios_creado_por on public.usuarios (creado_por);
create index idx_usuarios_atualizado_por on public.usuarios (atualizado_por);

create trigger usuarios_audit_insert
  before insert on public.usuarios
  for each row execute function public.audit_creado_por();

create trigger usuarios_audit_update
  before update on public.usuarios
  for each row execute function public.audit_atualizado_por();

alter table public.usuarios enable row level security;

create policy "usuarios_select_policy" on public.usuarios
  for select using (auth.role() = 'authenticated');

create policy "usuarios_insert_policy" on public.usuarios
  for insert with check (
    exists (select 1 from public.usuarios where usuarios.id = auth.uid() and usuarios.role = 'admin')
  );

-- Admin edita qualquer usuário; os demais só o próprio perfil, sem mudar role nem ativo
create policy "usuarios_update_policy" on public.usuarios
  for update
  using (
    exists (select 1 from public.usuarios u where u.id = auth.uid() and u.role = 'admin' and u.ativo = true)
    or id = auth.uid()
  )
  with check (
    exists (select 1 from public.usuarios u where u.id = auth.uid() and u.role = 'admin' and u.ativo = true)
    or (
      id = auth.uid()
      and role = (select role from public.usuarios where id = auth.uid())
      and ativo = (select ativo from public.usuarios where id = auth.uid())
    )
  );

create policy "usuarios_delete_policy" on public.usuarios
  for delete using (
    exists (select 1 from public.usuarios where usuarios.id = auth.uid() and usuarios.role = 'admin')
  );

-- ---------------------------------------------------------------------
-- clientes
-- ---------------------------------------------------------------------
create table public.clientes (
  id uuid primary key default gen_random_uuid(),
  tipo_cliente varchar(2) default 'PF' check (tipo_cliente in ('PF', 'PJ')),
  nome_completo varchar(255) not null,
  cpf_cnpj varchar(18) unique,
  rg varchar(20),
  data_nascimento date,
  nacionalidade varchar(100),
  estado_civil varchar(20) check (estado_civil in ('solteiro', 'casado', 'divorciado', 'viuvo', 'uniao_estavel')),
  profissao varchar(100),
  email varchar(255),
  telefone varchar(20),
  celular varchar(20) not null,
  telefone_alternativo varchar(20),
  cep varchar(10),
  endereco_completo text,
  cidade varchar(100),
  estado varchar(50),
  pais varchar(100) default 'Brasil',
  observacoes text,
  como_conheceu varchar(100),
  indicado_por varchar(255),
  status varchar(20) default 'ativo' check (status in ('ativo', 'inativo', 'potencial')),
  categoria varchar(50),
  documentos_cliente jsonb default '[]'::jsonb,
  data_criacao timestamptz default now(),
  data_atualizacao timestamptz default now(),
  ultimo_contato timestamptz,
  creado_por uuid references public.usuarios (id) on delete set null,
  atualizado_por uuid references public.usuarios (id) on delete set null,
  search_vector tsvector
);

create index idx_clientes_cpf_cnpj on public.clientes (cpf_cnpj);
create index idx_clientes_email on public.clientes (email);
create index idx_clientes_nome on public.clientes (nome_completo);
create index idx_clientes_status on public.clientes (status);
create index idx_clientes_tipo on public.clientes (tipo_cliente);
create index idx_clientes_search on public.clientes using gin (search_vector);
create index idx_clientes_creado_por on public.clientes (creado_por);
create index idx_clientes_atualizado_por on public.clientes (atualizado_por);

create or replace function public.update_clientes_search_vector()
returns trigger
language plpgsql
as $$
begin
  new.search_vector =
    setweight(to_tsvector('portuguese', coalesce(new.nome_completo, '')), 'A') ||
    setweight(to_tsvector('portuguese', coalesce(new.email, '')), 'B') ||
    setweight(to_tsvector('portuguese', coalesce(new.cpf_cnpj, '')), 'B') ||
    setweight(to_tsvector('portuguese', coalesce(new.telefone, '')), 'C') ||
    setweight(to_tsvector('portuguese', coalesce(new.celular, '')), 'C') ||
    setweight(to_tsvector('portuguese', coalesce(new.cidade, '')), 'D');
  return new;
end;
$$;

create trigger clientes_audit_insert
  before insert on public.clientes
  for each row execute function public.audit_creado_por();

create trigger clientes_audit_update
  before update on public.clientes
  for each row execute function public.audit_atualizado_por();

create trigger trigger_update_clientes_search_vector
  before insert or update on public.clientes
  for each row execute function public.update_clientes_search_vector();

alter table public.clientes enable row level security;

create policy "clientes_select_policy" on public.clientes
  for select using (auth.role() = 'authenticated');

create policy "clientes_insert_policy" on public.clientes
  for insert with check (
    exists (
      select 1 from public.usuarios
      where usuarios.id = auth.uid() and usuarios.role in ('admin', 'advogado', 'assistente')
    )
  );

create policy "clientes_update_policy" on public.clientes
  for update using (
    exists (
      select 1 from public.usuarios
      where usuarios.id = auth.uid() and usuarios.role in ('admin', 'advogado', 'assistente')
    )
  );

create policy "clientes_delete_policy" on public.clientes
  for delete using (
    exists (select 1 from public.usuarios where usuarios.id = auth.uid() and usuarios.role = 'admin')
  );

-- ---------------------------------------------------------------------
-- processos_juridicos
-- ---------------------------------------------------------------------
create table public.processos_juridicos (
  id uuid primary key default gen_random_uuid(),
  titulo varchar(500) not null,
  descricao text not null,
  status varchar(20) not null default 'em_aberto' check (status in ('em_aberto', 'em_andamento', 'fechado')),
  advogado_responsavel uuid not null references public.usuarios (id) on delete set null,
  data_criacao timestamptz default now(),
  data_atualizacao timestamptz default now(),
  cliente_id uuid references public.clientes (id) on delete set null,
  polo varchar(20) not null check (polo in ('ativo', 'passivo')),
  cliente_email varchar(255),
  cliente_telefone varchar(20),
  numero_processo varchar(100) unique,
  jurisdicao jsonb default '{}'::jsonb,
  competencia varchar(100),
  atividade_pendente text,
  prioridade varchar(10) default 'media' check (prioridade in ('baixa', 'media', 'alta', 'urgente')),
  area_direito varchar(100),
  valor_causa decimal(15, 2),
  documentos_processo jsonb default '[]'::jsonb,
  links_processo jsonb default '[]'::jsonb,
  jurisprudencia jsonb default '[]'::jsonb,
  honorarios jsonb default '{}'::jsonb,
  creado_por uuid references public.usuarios (id) on delete set null,
  atualizado_por uuid references public.usuarios (id) on delete set null
);

create index idx_processos_status on public.processos_juridicos (status);
create index idx_processos_advogado on public.processos_juridicos (advogado_responsavel);
create index idx_processos_cliente on public.processos_juridicos (cliente_id);
create index idx_processos_data_criacao on public.processos_juridicos (data_criacao);
create index idx_processos_competencia on public.processos_juridicos (competencia);
create index idx_processos_polo on public.processos_juridicos (polo);
create index idx_processos_jurisdicao on public.processos_juridicos using gin (jurisdicao);
create index idx_processos_honorarios on public.processos_juridicos using gin (honorarios);
create index idx_processos_links on public.processos_juridicos using gin (links_processo);
create index idx_processos_jurisprudencia on public.processos_juridicos using gin (jurisprudencia);
create index idx_processos_creado_por on public.processos_juridicos (creado_por);
create index idx_processos_atualizado_por on public.processos_juridicos (atualizado_por);

create trigger processos_audit_insert
  before insert on public.processos_juridicos
  for each row execute function public.audit_creado_por();

create trigger processos_audit_update
  before update on public.processos_juridicos
  for each row execute function public.audit_atualizado_por();

-- Campos protegidos: só admin altera titulo e advogado_responsavel; assistente também não altera status
create or replace function public.guard_processos_campos_protegidos()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_role text;
begin
  select role into v_role from public.usuarios where id = auth.uid();

  -- Sem usuário autenticado (service_role, SQL direto) ou admin: sem restrições
  if auth.uid() is null or v_role is null or v_role = 'admin' then
    return new;
  end if;

  if new.titulo is distinct from old.titulo then
    raise exception 'Apenas admin pode alterar o título do processo';
  end if;

  if new.advogado_responsavel is distinct from old.advogado_responsavel then
    raise exception 'Apenas admin pode alterar o advogado responsável';
  end if;

  if v_role = 'assistente' and new.status is distinct from old.status then
    raise exception 'Assistente não pode alterar o status do processo';
  end if;

  return new;
end;
$$;

create trigger processos_guard_campos_protegidos
  before update on public.processos_juridicos
  for each row execute function public.guard_processos_campos_protegidos();

alter table public.processos_juridicos enable row level security;

create policy "processos_select_policy" on public.processos_juridicos
  for select using (auth.role() = 'authenticated');

create policy "processos_insert_policy" on public.processos_juridicos
  for insert with check (
    exists (
      select 1 from public.usuarios
      where usuarios.id = auth.uid() and usuarios.role in ('admin', 'advogado', 'assistente')
    )
  );

create policy "processos_update_policy" on public.processos_juridicos
  for update using (
    exists (
      select 1 from public.usuarios
      where usuarios.id = auth.uid() and usuarios.role in ('admin', 'advogado', 'assistente')
    )
  );

create policy "processos_delete_policy" on public.processos_juridicos
  for delete using (
    exists (select 1 from public.usuarios where usuarios.id = auth.uid() and usuarios.role = 'admin')
  );

-- ---------------------------------------------------------------------
-- audiencias (nomes de coluna em espanhol, como no front: src/types/audiencia.ts)
-- ---------------------------------------------------------------------
create table public.audiencias (
  id uuid primary key default gen_random_uuid(),
  proceso_id uuid not null references public.processos_juridicos (id) on delete cascade,
  fecha date not null,
  hora time not null,
  tipo varchar(100) not null,
  forma varchar(20) not null default 'presencial',
  local text,
  observaciones text,
  link_meet text,
  sincronizado_google boolean default false,
  google_event_id varchar(255),
  notificado boolean default false,
  fecha_notificacion timestamp,
  created_at timestamp default current_timestamp,
  updated_at timestamp default current_timestamp,
  created_by uuid references auth.users (id),
  updated_by uuid references auth.users (id)
);

create index idx_audiencias_proceso_id on public.audiencias (proceso_id);
create index idx_audiencias_fecha on public.audiencias (fecha);
create index idx_audiencias_sincronizado on public.audiencias (sincronizado_google);
create index idx_audiencias_google_event on public.audiencias (google_event_id);

create or replace function public.update_audiencias_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = current_timestamp;
  return new;
end;
$$;

create trigger audiencias_updated_at
  before update on public.audiencias
  for each row execute function public.update_audiencias_updated_at();

alter table public.audiencias enable row level security;

create policy "Usuarios autenticados pueden ver audiencias" on public.audiencias
  for select to authenticated using (true);

create policy "Usuarios autenticados pueden crear audiencias" on public.audiencias
  for insert to authenticated with check (true);

create policy "Usuarios autenticados pueden actualizar audiencias" on public.audiencias
  for update to authenticated using (true);

create policy "Solo admin puede eliminar audiencias" on public.audiencias
  for delete to authenticated using (
    exists (select 1 from public.usuarios where id = auth.uid() and role = 'admin')
  );

-- ---------------------------------------------------------------------
-- posts_sociais (permissões por autoria: admin tudo; advogado cria e edita/exclui os próprios)
-- ---------------------------------------------------------------------
create table public.posts_sociais (
  id uuid primary key default gen_random_uuid(),
  titulo varchar(500) not null,
  conteudo text not null,
  tipo varchar(20) not null check (tipo in ('article', 'video', 'image', 'announcement')),
  image_url varchar(1000),
  video_url varchar(1000),
  youtube_id varchar(20),
  tags text[],
  autor uuid not null references public.usuarios (id) on delete cascade,
  publicado boolean default false,
  destaque boolean default false,
  likes integer default 0,
  comentarios integer default 0,
  data_criacao timestamptz default now(),
  data_atualizacao timestamptz default now()
);

create index idx_posts_sociais_publicado on public.posts_sociais (publicado);
create index idx_posts_sociais_destaque on public.posts_sociais (destaque);
create index idx_posts_sociais_tipo on public.posts_sociais (tipo);
create index idx_posts_sociais_autor on public.posts_sociais (autor);
create index idx_posts_sociais_data_criacao on public.posts_sociais (data_criacao);

create trigger update_posts_sociais_data_atualizacao
  before update on public.posts_sociais
  for each row execute function public.update_data_atualizacao();

alter table public.posts_sociais enable row level security;

create policy "posts_select_policy" on public.posts_sociais
  for select using (publicado = true or auth.role() = 'authenticated');

create policy "posts_insert_policy" on public.posts_sociais
  for insert with check (
    exists (
      select 1 from public.usuarios
      where usuarios.id = auth.uid() and usuarios.role in ('admin', 'advogado')
    )
  );

create policy "posts_update_policy" on public.posts_sociais
  for update
  using (
    exists (
      select 1 from public.usuarios
      where usuarios.id = auth.uid()
        and (usuarios.role = 'admin' or (usuarios.role = 'advogado' and posts_sociais.autor = auth.uid()))
    )
  )
  with check (
    exists (
      select 1 from public.usuarios
      where usuarios.id = auth.uid()
        and (usuarios.role = 'admin' or (usuarios.role = 'advogado' and posts_sociais.autor = auth.uid()))
    )
  );

create policy "posts_delete_policy" on public.posts_sociais
  for delete using (
    exists (
      select 1 from public.usuarios
      where usuarios.id = auth.uid()
        and (usuarios.role = 'admin' or (usuarios.role = 'advogado' and posts_sociais.autor = auth.uid()))
    )
  );

-- ---------------------------------------------------------------------
-- comentarios_sociais (leitura pública dos aprovados, criação pública, gestão por admin)
-- Em produção a tabela chama-se comentarios_sociais (migration-2025-01-29-complete.sql a renomeou)
-- ---------------------------------------------------------------------
create table public.comentarios_sociais (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts_sociais (id) on delete cascade,
  autor_nome varchar(255) not null,
  autor_email varchar(255),
  comentario text not null,
  data_criacao timestamptz default now(),
  aprovado boolean default true,
  constraint comentarios_sociais_comentario_check
    check (char_length(comentario) >= 1 and char_length(comentario) <= 1000)
);

create index idx_comentarios_sociais_post_id on public.comentarios_sociais (post_id);
create index idx_comentarios_sociais_data_criacao on public.comentarios_sociais (data_criacao desc);
create index idx_comentarios_sociais_aprovado on public.comentarios_sociais (aprovado);

alter table public.comentarios_sociais enable row level security;

create policy "Comentários aprovados são visíveis para todos" on public.comentarios_sociais
  for select using (aprovado = true);

create policy "Qualquer pessoa pode criar comentários" on public.comentarios_sociais
  for insert with check (true);

create policy "Apenas admins podem atualizar comentários" on public.comentarios_sociais
  for update using (
    exists (
      select 1 from public.usuarios
      where usuarios.email = auth.jwt() ->> 'email' and usuarios.role = 'admin'
    )
  );

create policy "Apenas admins podem deletar comentários" on public.comentarios_sociais
  for delete using (
    exists (
      select 1 from public.usuarios
      where usuarios.email = auth.jwt() ->> 'email' and usuarios.role = 'admin'
    )
  );

-- ---------------------------------------------------------------------
-- audit_log
-- ---------------------------------------------------------------------
create table public.audit_log (
  id uuid primary key default gen_random_uuid(),
  table_name varchar(100) not null,
  record_id uuid not null,
  operation varchar(20) not null check (operation in ('INSERT', 'UPDATE', 'DELETE')),
  usuario_id uuid references public.usuarios (id) on delete set null,
  usuario_email varchar(255),
  usuario_nome varchar(255),
  old_data jsonb,
  new_data jsonb,
  changed_fields text[],
  ip_address inet,
  user_agent text,
  timestamp timestamptz default now(),
  notes text
);

create index idx_audit_log_table_name on public.audit_log (table_name);
create index idx_audit_log_record_id on public.audit_log (record_id);
create index idx_audit_log_operation on public.audit_log (operation);
create index idx_audit_log_usuario_id on public.audit_log (usuario_id);
create index idx_audit_log_timestamp on public.audit_log (timestamp desc);
create index idx_audit_log_table_record on public.audit_log (table_name, record_id, timestamp desc);

alter table public.audit_log enable row level security;

create policy "Apenas admins podem ver audit log" on public.audit_log
  for select using (
    exists (select 1 from public.usuarios where usuarios.id = auth.uid() and usuarios.role = 'admin')
  );

create policy "Sistema pode insertar en audit log" on public.audit_log
  for insert with check (true);
