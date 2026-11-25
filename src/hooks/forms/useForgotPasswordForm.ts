/**
 * Hook para gestión del formulario de recuperación de contraseña
 * Solicita a Supabase el email con el enlace para definir una nueva contraseña
 */

import { useState, useEffect, useCallback } from 'react';
import { useLocation } from 'react-router-dom';
import { useAuthLogin } from '../../components/auth/useAuthLogin';
import { getPasswordResetRequestErrorMessage } from '../../utils/authHelpers';

// Supabase solo permite un nuevo email de recuperación por usuario cada 60 segundos
const RESEND_COOLDOWN_SECONDS = 60;

interface UseForgotPasswordFormReturn {
  // Estados del formulario
  email: string;
  error: string;
  isSubmitting: boolean;
  isSent: boolean;
  resendSeconds: number;

  // Handlers
  setEmail: (email: string) => void;
  handleSubmit: (e: React.FormEvent) => Promise<void>;
  handleResend: () => Promise<void>;
  handleChangeEmail: () => void;
}

/**
 * Hook personalizado para el formulario de recuperación de contraseña
 */
export const useForgotPasswordForm = (): UseForgotPasswordFormReturn => {
  const location = useLocation();
  const resetPassword = useAuthLogin((state) => state.resetPassword);

  // Email escrito en el login (si lo hay) para no tener que volver a escribirlo
  const initialEmail = (location.state as { email?: string } | null)?.email ?? '';

  const [email, setEmail] = useState(initialEmail);
  const [error, setError] = useState('');
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [isSent, setIsSent] = useState(false);
  const [resendSeconds, setResendSeconds] = useState(0);

  // Cuenta regresiva para habilitar el reenvío
  useEffect(() => {
    if (resendSeconds <= 0) return;

    const timer = window.setTimeout(() => setResendSeconds((seconds) => seconds - 1), 1000);
    return () => window.clearTimeout(timer);
  }, [resendSeconds]);

  /**
   * Solicita el email de recuperación
   * Supabase responde igual exista o no la cuenta, por lo que no se revela qué emails están registrados
   */
  const requestReset = useCallback(async () => {
    setError('');
    setIsSubmitting(true);

    try {
      const { error: resetError } = await resetPassword(email.trim());
      if (resetError) throw resetError;

      setIsSent(true);
      setResendSeconds(RESEND_COOLDOWN_SECONDS);
    } catch (err: unknown) {
      console.error('Password reset request error:', err);
      setError(getPasswordResetRequestErrorMessage(err));
    } finally {
      setIsSubmitting(false);
    }
  }, [email, resetPassword]);

  const handleSubmit = useCallback(async (e: React.FormEvent) => {
    e.preventDefault();
    await requestReset();
  }, [requestReset]);

  const handleResend = useCallback(async () => {
    if (isSubmitting || resendSeconds > 0) return;
    await requestReset();
  }, [isSubmitting, resendSeconds, requestReset]);

  /**
   * Vuelve al formulario para corregir o cambiar el email
   */
  const handleChangeEmail = useCallback(() => {
    setError('');
    setIsSent(false);
  }, []);

  return {
    // Estados
    email,
    error,
    isSubmitting,
    isSent,
    resendSeconds,

    // Handlers
    setEmail,
    handleSubmit,
    handleResend,
    handleChangeEmail
  };
};
