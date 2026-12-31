/**
 * Auth Helpers - Utilidades centralizadas para autenticación
 * 
 * NOTA: Para verificaciones de roles, usa las funciones de config/roles.ts o utils/roleHelpers.ts
 * Este archivo solo contiene utilidades auxiliares de autenticación.
 */

import { Usuario } from '../types/usuario';
import { ERROR_MESSAGES } from '../config/messages';

/**
 * Obtiene el nombre de display del usuario
 * Concatena título + nome para login, con fallback a email
 */
export const getUserDisplayName = (user: Pick<Usuario, 'titulo' | 'nome' | 'email'> | null): string => {
  if (!user) return '';
  
  // Concatenar título con nome si ambos existen
  if (user.titulo && user.nome) {
    return `${user.titulo} ${user.nome}`;
  }
  
  // Fallback: nome solo, o email si no hay nome
  return user.nome || user.email || '';
};

/**
 * Verifica si el usuario tiene un rol específico
 */
export const hasRole = (user: Usuario | null, role: string): boolean => {
  return user?.role === role;
};

/**
 * Forma mínima de los errores de Supabase Auth (AuthError y subclases)
 */
interface AuthErrorLike {
  name?: string;
  code?: string;
  status?: number;
  message?: string;
}

const toAuthErrorLike = (error: unknown): AuthErrorLike => {
  return typeof error === 'object' && error !== null ? (error as AuthErrorLike) : {};
};

const isNetworkError = (error: AuthErrorLike): boolean => {
  return error.name === 'AuthRetryableFetchError';
};

const isRateLimitError = (error: AuthErrorLike): boolean => {
  return (
    error.status === 429 ||
    error.code === 'over_email_send_rate_limit' ||
    error.code === 'over_request_rate_limit'
  );
};

/**
 * Mensaje amigable para errores al solicitar el email de recuperación de contraseña
 */
export const getPasswordResetRequestErrorMessage = (error: unknown): string => {
  const authError = toAuthErrorLike(error);

  if (isRateLimitError(authError)) return ERROR_MESSAGES.auth.RESET_RATE_LIMIT;
  if (isNetworkError(authError)) return ERROR_MESSAGES.auth.CONNECTION_ERROR;

  return ERROR_MESSAGES.auth.RESET_REQUEST_ERROR;
};

/**
 * Indica si el error de actualización de contraseña se debe a que la sesión
 * de recuperación (enlace del email) ya no es válida
 */
export const isRecoverySessionInvalidError = (error: unknown): boolean => {
  const authError = toAuthErrorLike(error);

  return (
    authError.name === 'AuthSessionMissingError' ||
    authError.code === 'session_not_found' ||
    authError.code === 'session_expired' ||
    authError.code === 'bad_jwt' ||
    authError.status === 401
  );
};

/**
 * Mensaje amigable para errores al definir la nueva contraseña
 */
export const getPasswordUpdateErrorMessage = (error: unknown): string => {
  const authError = toAuthErrorLike(error);

  if (
    authError.code === 'same_password' ||
    authError.message?.includes('different from the old password')
  ) {
    return ERROR_MESSAGES.auth.PASSWORD_SAME_AS_OLD;
  }
  if (authError.code === 'weak_password') return ERROR_MESSAGES.auth.PASSWORD_WEAK;
  if (isRateLimitError(authError)) return ERROR_MESSAGES.auth.RESET_RATE_LIMIT;
  if (isNetworkError(authError)) return ERROR_MESSAGES.auth.CONNECTION_ERROR;

  return ERROR_MESSAGES.auth.PASSWORD_UPDATE_ERROR;
};
