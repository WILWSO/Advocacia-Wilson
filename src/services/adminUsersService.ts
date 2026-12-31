import { FunctionsHttpError } from '@supabase/supabase-js';
import { supabase } from '../lib/supabase';

/**
 * AdminUsersService - Contas de login (Supabase Auth) administradas pelo painel
 *
 * Criar contas, trocar a senha de outra pessoa e excluir contas exigem privilégios que o
 * navegador NÃO tem (nem deve ter). Tudo passa pela Edge Function `admin-users`, que confere
 * que quem chama é um admin ativo e usa a chave secret apenas no servidor.
 */

const FUNCTION_NAME = 'admin-users';

export class AdminUsersError extends Error {
  status?: number;
  code?: string;

  constructor(message: string, status?: number, code?: string) {
    super(message);
    this.name = 'AdminUsersError';
    this.status = status;
    this.code = code;
  }
}

async function invoke<T extends object>(body: Record<string, unknown>): Promise<T> {
  const { data, error } = await supabase.functions.invoke(FUNCTION_NAME, { body });

  if (error) {
    // Nas respostas não-2xx a mensagem útil vem no corpo JSON da função
    if (error instanceof FunctionsHttpError) {
      const payload = await error.context.json().catch(() => null);
      throw new AdminUsersError(
        payload?.error ?? error.message,
        error.context.status,
        payload?.code
      );
    }
    throw new AdminUsersError(error.message);
  }

  return data as T;
}

export class AdminUsersService {
  /**
   * Cria a conta de login já confirmada e devolve o id (que também é o id em `usuarios`)
   */
  static async createAuthUser(email: string, password: string): Promise<string> {
    const { id } = await invoke<{ id: string }>({ action: 'create', email, password });
    return id;
  }

  /**
   * Define uma nova senha para outra conta
   */
  static async updatePassword(userId: string, password: string): Promise<void> {
    await invoke({ action: 'update-password', userId, password });
  }

  /**
   * Exclui a conta de login. `notFound` indica que ela já não existia no Auth,
   * caso em que ainda é seguro limpar o registro em `usuarios`.
   */
  static async deleteAuthUser(userId: string): Promise<{ notFound: boolean }> {
    const { notFound } = await invoke<{ notFound?: boolean }>({ action: 'delete', userId });
    return { notFound: notFound === true };
  }
}
