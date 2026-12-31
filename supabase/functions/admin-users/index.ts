// Administração das contas de login (Supabase Auth) usada pela página Usuários.
//
// Criar uma conta, trocar a senha de outra pessoa e excluir contas exigem a chave "secret"
// (privilegiada). Ela existe SÓ aqui, no servidor: o navegador usa apenas a chave publicável
// e o JWT de quem está logado. Cada chamada confere que esse JWT é de um administrador ativo.
//
// Corpo (POST, JSON):
//   { "action": "create",          "email": "...", "password": "..." }  -> { "id": "<uuid>" }
//   { "action": "update-password", "userId": "<uuid>", "password": "..." } -> { "ok": true }
//   { "action": "delete",          "userId": "<uuid>" }  -> { "ok": true, "notFound": boolean }

import { createClient } from 'npm:@supabase/supabase-js@2'

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS'
}

const respond = (body: Record<string, unknown>, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' }
  })

// Chave privilegiada, por ordem de preferência: secret própria da função (opcional), chaves
// novas da plataforma (JSON com a chave "default") e, por último, a service_role legada,
// que deixa de funcionar quando as chaves legadas forem desativadas.
const readSecretKey = (): { key: string; legacy: boolean } => {
  const explicit = Deno.env.get('ADMIN_USERS_SECRET_KEY')
  if (explicit) return { key: explicit, legacy: false }

  try {
    const keys = JSON.parse(Deno.env.get('SUPABASE_SECRET_KEYS') ?? '{}') as Record<string, string>
    const key = keys.default ?? Object.values(keys)[0]
    if (key) return { key, legacy: false }
  } catch {
    // formato inesperado: usa a variável legada
  }
  return { key: Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '', legacy: true }
}

const UUID_PATTERN = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i

// Erros do GoTrue (já traduzíveis pelo front) mantêm o status 4xx; o resto vira 500
const authFailure = (error: { message: string; status?: number; code?: string }) =>
  respond(
    { error: error.message, code: error.code },
    error.status && error.status >= 400 && error.status < 500 ? error.status : 500
  )

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders })
  if (req.method !== 'POST') return respond({ error: 'Método não permitido' }, 405)

  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? ''
  const { key: secretKey, legacy } = readSecretKey()
  if (!supabaseUrl || !secretKey) {
    console.error('admin-users: SUPABASE_URL ou chave secret ausentes no ambiente')
    return respond({ error: 'Função mal configurada' }, 500)
  }
  if (legacy) {
    console.warn('admin-users: usando a service_role legada; configure a chave secret antes de desativar as chaves legadas')
  }

  const admin = createClient(supabaseUrl, secretKey, {
    auth: { persistSession: false, autoRefreshToken: false }
  })

  // 1) Quem chama: precisa ser um usuário logado. A chave publicável sozinha (pública por
  //    definição) passa pela verificação da plataforma, mas não identifica ninguém.
  const token = (req.headers.get('Authorization') ?? '').replace(/^Bearer\s+/i, '')
  const { data: session, error: sessionError } = await admin.auth.getUser(token)
  const caller = session?.user
  if (sessionError || !caller) return respond({ error: 'Não autenticado' }, 401)

  // 2) E precisa ser administrador ativo
  const { data: perfil, error: perfilError } = await admin
    .from('usuarios')
    .select('role, ativo')
    .eq('id', caller.id)
    .maybeSingle()

  if (perfilError) {
    console.error('admin-users: falha ao consultar o perfil do solicitante:', perfilError.message)
    return respond({ error: 'Falha ao verificar permissões' }, 500)
  }
  if (perfil?.role !== 'admin' || perfil.ativo !== true) {
    return respond({ error: 'Apenas administradores podem executar esta ação' }, 403)
  }

  let payload: Record<string, unknown>
  try {
    payload = await req.json()
  } catch {
    return respond({ error: 'Corpo da requisição inválido' }, 400)
  }
  if (typeof payload !== 'object' || payload === null) {
    return respond({ error: 'Corpo da requisição inválido' }, 400)
  }

  const { action, email, password, userId } = payload
  const log = (target: string | null) =>
    console.log(JSON.stringify({ evento: 'admin-users', acao: action, por: caller.id, alvo: target }))

  switch (action) {
    case 'create': {
      if (typeof email !== 'string' || typeof password !== 'string' || !email || !password) {
        return respond({ error: 'E-mail e senha são obrigatórios' }, 400)
      }
      const { data, error } = await admin.auth.admin.createUser({ email, password, email_confirm: true })
      if (error || !data.user) return authFailure(error ?? { message: 'Falha ao criar o usuário' })
      log(data.user.id)
      return respond({ id: data.user.id })
    }

    case 'update-password': {
      if (typeof userId !== 'string' || !UUID_PATTERN.test(userId)) {
        return respond({ error: 'Identificador de usuário inválido' }, 400)
      }
      if (typeof password !== 'string' || !password) {
        return respond({ error: 'A nova senha é obrigatória' }, 400)
      }
      const { error } = await admin.auth.admin.updateUserById(userId, { password })
      if (error) return authFailure(error)
      log(userId)
      return respond({ ok: true })
    }

    case 'delete': {
      if (typeof userId !== 'string' || !UUID_PATTERN.test(userId)) {
        return respond({ error: 'Identificador de usuário inválido' }, 400)
      }
      if (userId === caller.id) {
        return respond({ error: 'Não é possível excluir a própria conta' }, 400)
      }
      const { error } = await admin.auth.admin.deleteUser(userId)
      // Já não existir no Auth não impede limpar o registro em "usuarios"
      if (error && error.status !== 404) return authFailure(error)
      log(userId)
      return respond({ ok: true, notFound: Boolean(error) })
    }

    default:
      return respond({ error: 'Ação inválida' }, 400)
  }
})
