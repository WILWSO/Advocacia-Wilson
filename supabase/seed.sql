-- =====================================================================
-- DADOS FICTÍCIOS PARA O AMBIENTE LOCAL (nunca coloque dados reais aqui)
-- Senha de todos os usuários de teste: Senha@Local123
-- Emails em @advocacia.test (domínio reservado, não entrega mensagens reais);
-- os emails enviados pelo Supabase local ficam no Mailpit (porta definida em config.toml).
-- =====================================================================

-- O trigger de auditoria avisa (WARNING) quando não há usuário autenticado; no seed isso é esperado
set client_min_messages = error;

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
  confirmation_token, recovery_token, email_change_token_new, email_change,
  email_change_token_current, phone_change, phone_change_token, reauthentication_token
)
select
  '00000000-0000-0000-0000-000000000000', u.id, 'authenticated', 'authenticated', u.email,
  extensions.crypt('Senha@Local123', extensions.gen_salt('bf')), now(),
  '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now(),
  '', '', '', '', '', '', '', ''
from (values
  ('a0000000-0000-4000-8000-000000000001'::uuid, 'admin@advocacia.test'),
  ('a0000000-0000-4000-8000-000000000002'::uuid, 'advogado@advocacia.test'),
  ('a0000000-0000-4000-8000-000000000003'::uuid, 'assistente@advocacia.test')
) as u (id, email);

insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
select
  gen_random_uuid(), u.id, u.id::text,
  jsonb_build_object('sub', u.id::text, 'email', u.email, 'email_verified', true, 'phone_verified', false),
  'email', now(), now(), now()
from auth.users u
where u.email like '%@advocacia.test';

insert into public.usuarios (id, email, titulo, nome, nome_completo, role, posicao, ativo, equipe, pais) values
  ('a0000000-0000-4000-8000-000000000001', 'admin@advocacia.test', 'Dr.', 'Admin Local', 'Administrador Local (fictício)', 'admin', 'Socio', true, true, 'Brasil'),
  ('a0000000-0000-4000-8000-000000000002', 'advogado@advocacia.test', 'Dra.', 'Advogada Local', 'Advogada Local (fictícia)', 'advogado', 'Associado', true, true, 'Brasil'),
  ('a0000000-0000-4000-8000-000000000003', 'assistente@advocacia.test', null, 'Assistente Local', 'Assistente Local (fictício)', 'assistente', 'Parceiro', true, false, 'Brasil');

insert into public.clientes (id, tipo_cliente, nome_completo, cpf_cnpj, email, celular, cidade, estado, status, categoria) values
  ('c0000000-0000-4000-8000-000000000001', 'PF', 'Cliente Exemplo Um (fictício)', '000.000.000-01', 'cliente1@exemplo.test', '(11) 90000-0001', 'São Paulo', 'SP', 'ativo', 'Regular'),
  ('c0000000-0000-4000-8000-000000000002', 'PJ', 'Empresa Exemplo Ltda (fictícia)', '00.000.000/0001-00', 'contato@exemplo.test', '(21) 90000-0002', 'Rio de Janeiro', 'RJ', 'ativo', 'VIP');

insert into public.processos_juridicos (id, titulo, descricao, status, advogado_responsavel, cliente_id, polo, numero_processo, prioridade, area_direito) values
  ('b0000000-0000-4000-8000-000000000001', 'Processo Exemplo Um (fictício)', 'Descrição fictícia para testes locais.', 'em_andamento', 'a0000000-0000-4000-8000-000000000002', 'c0000000-0000-4000-8000-000000000001', 'ativo', '0000001-00.2026.8.26.0100', 'media', 'Civil'),
  ('b0000000-0000-4000-8000-000000000002', 'Processo Exemplo Dois (fictício)', 'Outra descrição fictícia.', 'em_aberto', 'a0000000-0000-4000-8000-000000000001', 'c0000000-0000-4000-8000-000000000002', 'passivo', null, 'alta', 'Trabalhista');

insert into public.audiencias (id, proceso_id, fecha, hora, tipo, forma, local) values
  ('d0000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000001', current_date + 7, '14:00', 'Audiência de Conciliação', 'presencial', '1ª Vara Cível (fictícia)');

insert into public.posts_sociais (id, titulo, conteudo, tipo, tags, autor, publicado, destaque) values
  ('e0000000-0000-4000-8000-000000000001', 'Post de exemplo publicado (fictício)', 'Conteúdo fictício para testar a página social.', 'article', array['exemplo', 'teste'], 'a0000000-0000-4000-8000-000000000001', true, true),
  ('e0000000-0000-4000-8000-000000000002', 'Rascunho de exemplo (fictício)', 'Este post não está publicado.', 'announcement', array['rascunho'], 'a0000000-0000-4000-8000-000000000002', false, false);

reset client_min_messages;
