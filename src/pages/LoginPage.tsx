import { motion } from 'framer-motion';
import { Link } from 'react-router-dom';
import { Lock, Mail, Eye, EyeOff, AlertCircle, CheckCircle2, Loader2 } from 'lucide-react';
import { useLoginForm } from '../hooks/forms/useLoginForm';
import AuthPageLayout from '../components/auth/AuthPageLayout';
import { AUTH_UI } from '../config/messages';
import { ROUTES } from '../config/routes';
import { AUTH_PAGE_CLASSES } from '../config/theme';

const LoginPage = () => {
  const {
    email,
    password,
    showPassword,
    error,
    isSubmitting,
    passwordResetSuccess,
    setEmail,
    setPassword,
    toggleShowPassword,
    handleSubmit,
    isLoading,
    navigate
  } = useLoginForm();

  if (isLoading) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-gradient-to-br from-primary-800 via-primary-700 to-primary-900 relative overflow-hidden">
        {/* Fondo decorativo */}
        <div className="absolute inset-0 opacity-10">
          <div className="absolute top-0 -left-4 w-72 h-72 bg-gold-400 rounded-full mix-blend-multiply filter blur-xl animate-pulse"></div>
          <div className="absolute bottom-0 -right-4 w-72 h-72 bg-primary-300 rounded-full mix-blend-multiply filter blur-xl animate-pulse delay-700"></div>
        </div>
        <Loader2 size={48} className="animate-spin text-white relative z-10" />
      </div>
    );
  }

  return (
    <AuthPageLayout
      title="Área Administrativa"
      subtitle="Acesse com suas credenciais"
      footer={
        <button
          onClick={() => navigate('/')}
          className={AUTH_PAGE_CLASSES.backLink}
        >
          ← Voltar para o site
        </button>
      }
    >
      {/* Confirmación tras redefinir la contraseña */}
      {passwordResetSuccess && (
        <motion.div
          initial={{ opacity: 0, y: -10 }}
          animate={{ opacity: 1, y: 0 }}
          role="status"
          className={`${AUTH_PAGE_CLASSES.successBox} mb-6`}
        >
          <CheckCircle2 size={18} className="flex-shrink-0 mt-0.5" />
          <span>{AUTH_UI.LOGIN.PASSWORD_RESET_SUCCESS}</span>
        </motion.div>
      )}

      {/* Form */}
      <form onSubmit={handleSubmit} className="space-y-6">
        {/* Email */}
        <div>
          <label htmlFor="email" className={AUTH_PAGE_CLASSES.label}>
            Email
          </label>
          <div className="relative">
            <Mail size={20} className={AUTH_PAGE_CLASSES.inputIcon} />
            <input
              id="email"
              type="email"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              required
              disabled={isSubmitting}
              className={AUTH_PAGE_CLASSES.input}
              placeholder="seu@email.com"
              autoComplete="email"
            />
          </div>
        </div>

        {/* Password */}
        <div>
          <label htmlFor="password" className={AUTH_PAGE_CLASSES.label}>
            Senha
          </label>
          <div className="relative">
            <Lock size={20} className={AUTH_PAGE_CLASSES.inputIcon} />
            <input
              id="password"
              type={showPassword ? 'text' : 'password'}
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              required
              disabled={isSubmitting}
              className={AUTH_PAGE_CLASSES.inputWithToggle}
              placeholder="senha"
              autoComplete="current-password"
            />
            <button
              type="button"
              onClick={toggleShowPassword}
              className={AUTH_PAGE_CLASSES.toggleButton}
              aria-label={showPassword ? 'Ocultar senha' : 'Mostrar senha'}
            >
              {showPassword ? <EyeOff size={20} /> : <Eye size={20} />}
            </button>
          </div>
        </div>

        {/* Error message */}
        {error && (
          <motion.div
            initial={{ opacity: 0, y: -10 }}
            animate={{ opacity: 1, y: 0 }}
            className={AUTH_PAGE_CLASSES.errorBox}
          >
            <AlertCircle size={18} className="flex-shrink-0 mt-0.5" />
            <span>{error}</span>
          </motion.div>
        )}

        {/* Submit button */}
        <button
          type="submit"
          disabled={isSubmitting || !email || !password}
          className={AUTH_PAGE_CLASSES.submitButton}
        >
          {isSubmitting ? (
            <>
              <Loader2 size={20} className="animate-spin" />
              Entrando...
            </>
          ) : (
            'Entrar'
          )}
        </button>
      </form>

      {/* Recuperar contraseña */}
      <div className="mt-6 text-center">
        <Link
          to={ROUTES.FORGOT_PASSWORD}
          state={{ email }}
          className={AUTH_PAGE_CLASSES.textLink}
        >
          {AUTH_UI.LOGIN.FORGOT_PASSWORD_LINK}
        </Link>
      </div>
    </AuthPageLayout>
  );
};

export default LoginPage;
