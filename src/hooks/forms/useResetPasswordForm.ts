/**
 * Hook para gestión del formulario de redefinición de contraseña
 * El usuario llega desde el enlace del email de recuperación, que crea una sesión temporal
 * con la que Supabase permite definir la nueva contraseña
 */

import { useState, useCallback } from 'react';
import { useNavigate } from 'react-router-dom';
import { useAuthLogin } from '../../components/auth/useAuthLogin';
import { VALIDATION_MESSAGES } from '../../config/messages';
import { ROUTES } from '../../config/routes';
import { Usuario } from '../../types/usuario';
import {
  getPasswordUpdateErrorMessage,
  isRecoverySessionInvalidError
} from '../../utils/authHelpers';

// Mínimo exigido por Supabase Auth (configurable en el proyecto; por defecto 6)
const PASSWORD_MIN_LENGTH = 6;

type ResetPasswordStatus = 'verifying' | 'ready' | 'invalid' | 'done';

interface UseResetPasswordFormReturn {
  // Estado de la pantalla
  status: ResetPasswordStatus;
  user: Usuario | null;

  // Estados del formulario
  password: string;
  confirmPassword: string;
  showPassword: boolean;
  error: string;
  isSubmitting: boolean;

  // Handlers
  setPassword: (password: string) => void;
  setConfirmPassword: (password: string) => void;
  toggleShowPassword: () => void;
  handleSubmit: (e: React.FormEvent) => Promise<void>;
}

/**
 * Hook personalizado para el formulario de redefinición de contraseña
 */
export const useResetPasswordForm = (): UseResetPasswordFormReturn => {
  const navigate = useNavigate();
  const { isAuthenticated, isLoading, user, updatePassword, logout } = useAuthLogin();

  const [password, setPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [error, setError] = useState('');
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [isDone, setIsDone] = useState(false);
  const [isLinkExpired, setIsLinkExpired] = useState(false);

  // El enlace del email crea la sesión de recuperación: sin ella el enlace es inválido o expiró
  let status: ResetPasswordStatus;
  if (isDone) {
    status = 'done';
  } else if (isLoading) {
    status = 'verifying';
  } else if (isAuthenticated && !isLinkExpired) {
    status = 'ready';
  } else {
    status = 'invalid';
  }

  /**
   * Toggle para mostrar/ocultar las contraseñas
   */
  const toggleShowPassword = useCallback(() => {
    setShowPassword(prev => !prev);
  }, []);

  /**
   * Valida y guarda la nueva contraseña; después cierra la sesión de recuperación
   * (en todos los dispositivos) para que el usuario entre con la nueva contraseña
   */
  const handleSubmit = useCallback(async (e: React.FormEvent) => {
    e.preventDefault();
    setError('');

    if (password.length < PASSWORD_MIN_LENGTH) {
      setError(VALIDATION_MESSAGES.PASSWORD_MIN_LENGTH);
      return;
    }
    if (password !== confirmPassword) {
      setError(VALIDATION_MESSAGES.PASSWORD_MISMATCH);
      return;
    }

    setIsSubmitting(true);

    try {
      const { error: updateError } = await updatePassword(password);
      if (updateError) throw updateError;
    } catch (err: unknown) {
      console.error('Password update error:', err);

      if (isRecoverySessionInvalidError(err)) {
        setIsLinkExpired(true);
      } else {
        setError(getPasswordUpdateErrorMessage(err));
      }
      setIsSubmitting(false);
      return;
    }

    setIsDone(true);
    await logout();
    navigate(ROUTES.LOGIN, { replace: true, state: { passwordReset: true } });
  }, [password, confirmPassword, updatePassword, logout, navigate]);

  return {
    // Estado de la pantalla
    status,
    user,

    // Estados del formulario
    password,
    confirmPassword,
    showPassword,
    error,
    isSubmitting,

    // Handlers
    setPassword,
    setConfirmPassword,
    toggleShowPassword,
    handleSubmit
  };
};
