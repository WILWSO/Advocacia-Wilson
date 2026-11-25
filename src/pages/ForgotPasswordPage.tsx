import { motion } from 'framer-motion';
import { Link } from 'react-router-dom';
import { AlertCircle, Loader2, Mail, MailCheck } from 'lucide-react';
import AuthPageLayout from '../components/auth/AuthPageLayout';
import { useForgotPasswordForm } from '../hooks/forms/useForgotPasswordForm';
import { AUTH_UI } from '../config/messages';
import { ROUTES } from '../config/routes';
import { AUTH_PAGE_CLASSES } from '../config/theme';

const TEXTS = AUTH_UI.FORGOT_PASSWORD;

const ForgotPasswordPage = () => {
  const {
    email,
    error,
    isSubmitting,
    isSent,
    resendSeconds,
    setEmail,
    handleSubmit,
    handleResend,
    handleChangeEmail
  } = useForgotPasswordForm();

  const errorMessage = error && (
    <motion.div
      initial={{ opacity: 0, y: -10 }}
      animate={{ opacity: 1, y: 0 }}
      role="alert"
      className={AUTH_PAGE_CLASSES.errorBox}
    >
      <AlertCircle size={18} className="flex-shrink-0 mt-0.5" />
      <span>{error}</span>
    </motion.div>
  );

  return (
    <AuthPageLayout
      title={isSent ? TEXTS.SENT_TITLE : TEXTS.TITLE}
      subtitle={isSent ? undefined : TEXTS.SUBTITLE}
      footer={
        <Link to={ROUTES.LOGIN} className={AUTH_PAGE_CLASSES.backLink}>
          {TEXTS.BACK_TO_LOGIN}
        </Link>
      }
    >
      {isSent ? (
        <div className="space-y-6 text-center">
          <div className="flex justify-center">
            <div className="w-16 h-16 rounded-full bg-green-100 flex items-center justify-center">
              <MailCheck size={32} className="text-green-600" />
            </div>
          </div>

          <div role="status" className="space-y-2">
            <p className="text-sm text-neutral-600">{TEXTS.SENT_MESSAGE}</p>
            <p className="font-semibold text-primary-900 break-all">{email.trim()}</p>
            <p className="text-xs text-neutral-500">{TEXTS.SENT_HINT}</p>
          </div>

          {errorMessage}

          <div className="space-y-3">
            <button
              type="button"
              onClick={handleResend}
              disabled={isSubmitting || resendSeconds > 0}
              className={AUTH_PAGE_CLASSES.secondaryButton}
            >
              {isSubmitting ? (
                <>
                  <Loader2 size={20} className="animate-spin" />
                  {TEXTS.LOADING_TEXT}
                </>
              ) : resendSeconds > 0 ? (
                `${TEXTS.RESEND_WAIT} ${resendSeconds}s`
              ) : (
                TEXTS.RESEND_BUTTON
              )}
            </button>

            <button
              type="button"
              onClick={handleChangeEmail}
              className={AUTH_PAGE_CLASSES.textLink}
            >
              {TEXTS.CHANGE_EMAIL}
            </button>
          </div>
        </div>
      ) : (
        <form onSubmit={handleSubmit} className="space-y-6">
          {/* Email */}
          <div>
            <label htmlFor="email" className={AUTH_PAGE_CLASSES.label}>
              {TEXTS.EMAIL_LABEL}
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
                placeholder={TEXTS.EMAIL_PLACEHOLDER}
                autoComplete="email"
              />
            </div>
          </div>

          {/* Error message */}
          {errorMessage}

          {/* Submit button */}
          <button
            type="submit"
            disabled={isSubmitting || !email.trim()}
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

export default ForgotPasswordPage;
