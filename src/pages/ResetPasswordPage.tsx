import { motion } from 'framer-motion';
import { Link } from 'react-router-dom';
import { AlertCircle, Eye, EyeOff, Link2Off, Loader2, Lock } from 'lucide-react';
import AuthPageLayout from '../components/auth/AuthPageLayout';
import { useResetPasswordForm } from '../hooks/forms/useResetPasswordForm';
import { AUTH_UI } from '../config/messages';
import { ROUTES } from '../config/routes';
import { AUTH_PAGE_CLASSES } from '../config/theme';

const TEXTS = AUTH_UI.RESET_PASSWORD;

const ResetPasswordPage = () => {
  const {
    status,
    user,
    password,
    confirmPassword,
    showPassword,
    error,
    isSubmitting,
    setPassword,
    setConfirmPassword,
    toggleShowPassword,
    handleSubmit
  } = useResetPasswordForm();

  const getTitle = () => {
    if (status === 'invalid') return TEXTS.INVALID_TITLE;
    if (status === 'done') return TEXTS.SUCCESS_TITLE;
    return TEXTS.TITLE;
  };

  return (
    <AuthPageLayout
      title={getTitle()}
      subtitle={status === 'ready' ? TEXTS.SUBTITLE : undefined}
      footer={
        <Link to={ROUTES.LOGIN} className={AUTH_PAGE_CLASSES.backLink}>
          {TEXTS.BACK_TO_LOGIN}
        </Link>
      }
    >
      {/* Validando el enlace del email */}
      {status === 'verifying' && (
        <div role="status" className="flex flex-col items-center gap-4 py-4">
          <Loader2 size={40} className="animate-spin text-primary-800" />
          <p className="text-sm text-neutral-600">{TEXTS.VERIFYING}</p>
        </div>
      )}

      {/* Enlace inválido o expirado */}
      {status === 'invalid' && (
        <div className="space-y-6 text-center">
          <div className="flex justify-center">
            <div className="w-16 h-16 rounded-full bg-red-100 flex items-center justify-center">
              <Link2Off size={32} className="text-red-600" />
            </div>
          </div>
          <p role="alert" className="text-sm text-neutral-600">{TEXTS.INVALID_MESSAGE}</p>
          <Link to={ROUTES.FORGOT_PASSWORD} className={AUTH_PAGE_CLASSES.submitButton}>
            {TEXTS.REQUEST_NEW_LINK}
          </Link>
        </div>
      )}

      {/* Contraseña actualizada: cerrando sesión y redirigiendo al login */}
      {status === 'done' && (
        <div role="status" className="flex flex-col items-center gap-4 py-4">
          <Loader2 size={40} className="animate-spin text-primary-800" />
          <p className="text-sm text-neutral-600">{TEXTS.SUCCESS_MESSAGE}</p>
        </div>
      )}

      {/* Formulario de nueva contraseña */}
      {status === 'ready' && (
        <form onSubmit={handleSubmit} className="space-y-6">
          {user?.email && (
            <p className="text-sm text-neutral-600 text-center">
              {TEXTS.ACCOUNT_LABEL}{' '}
              <strong className="text-primary-900 break-all">{user.email}</strong>
            </p>
          )}

          {/* Nueva contraseña */}
          <div>
            <label htmlFor="new-password" className={AUTH_PAGE_CLASSES.label}>
              {TEXTS.NEW_PASSWORD_LABEL}
            </label>
            <div className="relative">
              <Lock size={20} className={AUTH_PAGE_CLASSES.inputIcon} />
              <input
                id="new-password"
                type={showPassword ? 'text' : 'password'}
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                required
                disabled={isSubmitting}
                className={AUTH_PAGE_CLASSES.inputWithToggle}
                placeholder={TEXTS.NEW_PASSWORD_PLACEHOLDER}
                autoComplete="new-password"
              />
              <button
                type="button"
                onClick={toggleShowPassword}
                className={AUTH_PAGE_CLASSES.toggleButton}
                aria-label={showPassword ? TEXTS.HIDE_PASSWORD : TEXTS.SHOW_PASSWORD}
              >
                {showPassword ? <EyeOff size={20} /> : <Eye size={20} />}
              </button>
            </div>
          </div>

          {/* Confirmar contraseña */}
          <div>
            <label htmlFor="confirm-password" className={AUTH_PAGE_CLASSES.label}>
              {TEXTS.CONFIRM_PASSWORD_LABEL}
            </label>
            <div className="relative">
              <Lock size={20} className={AUTH_PAGE_CLASSES.inputIcon} />
              <input
                id="confirm-password"
                type={showPassword ? 'text' : 'password'}
                value={confirmPassword}
                onChange={(e) => setConfirmPassword(e.target.value)}
                required
                disabled={isSubmitting}
                className={AUTH_PAGE_CLASSES.input}
                placeholder={TEXTS.CONFIRM_PASSWORD_PLACEHOLDER}
                autoComplete="new-password"
              />
            </div>
          </div>

          {/* Error message */}
          {error && (
            <motion.div
              initial={{ opacity: 0, y: -10 }}
              animate={{ opacity: 1, y: 0 }}
              role="alert"
              className={AUTH_PAGE_CLASSES.errorBox}
            >
              <AlertCircle size={18} className="flex-shrink-0 mt-0.5" />
              <span>{error}</span>
            </motion.div>
          )}

          {/* Submit button */}
          <button
            type="submit"
            disabled={isSubmitting || !password || !confirmPassword}
            className={AUTH_PAGE_CLASSES.submitButton}
          >
            {isSubmitting ? (
              <>
                <Loader2 size={20} className="animate-spin" />
                {TEXTS.LOADING_TEXT}
              </>
            ) : (
              TEXTS.SUBMIT_BUTTON
            )}
          </button>
        </form>
      )}
    </AuthPageLayout>
  );
};

export default ResetPasswordPage;
