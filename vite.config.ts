import { defineConfig, loadEnv } from 'vite';
import react from '@vitejs/plugin-react';

/**
 * Tudo que começa com VITE_ vai para o JavaScript público do site, então a chave do Supabase
 * só pode ser a pública (publishable ou anon). Interrompe o build/servidor se for uma chave com
 * privilégios (service_role ou secret): ela ignora o RLS e dá acesso total aos dados.
 */
const assertPublicSupabaseKey = (mode: string): void => {
  const { VITE_SUPABASE_ANON_KEY: key = '' } = loadEnv(mode, process.cwd(), 'VITE_');
  const parts = key.split('.');
  let privileged = key.startsWith('sb_secret_');

  if (!privileged && parts.length === 3) {
    try {
      const payload = JSON.parse(Buffer.from(parts[1], 'base64url').toString('utf8'));
      privileged = payload?.role === 'service_role';
    } catch {
      // Não é um JWT legível: não há como saber se tem privilégios, segue
    }
  }

  if (privileged) {
    throw new Error(
      'VITE_SUPABASE_ANON_KEY contém uma chave com privilégios (service_role / secret) e iria para o ' +
      'JavaScript público do site. Use a chave publicável (sb_publishable_...): Supabase > Settings > API Keys. ' +
      'No Vercel, troque também a variável em Project Settings > Environment Variables.'
    );
  }
};

/**
 * Origem do Supabase local (Docker), p.ex. http://127.0.0.1:56421, ou '' se o front não aponta para ele.
 * "https:" não cobre http, então a CSP precisa liberá-la explicitamente.
 *
 * No modo docker o front só pode falar com o Supabase local: lança erro se VITE_SUPABASE_URL
 * apontar para outro lugar, para nunca tocar dados reais de produção por engano.
 */
const getLocalSupabaseOrigin = (mode: string): string => {
  const { VITE_SUPABASE_URL: url = '' } = loadEnv(mode, process.cwd(), 'VITE_');
  const isLocal = /^https?:\/\/(127\.0\.0\.1|localhost)(:\d+)?(\/|$)/.test(url);

  if (mode === 'docker' && !isLocal) {
    throw new Error(
      'Modo docker exige VITE_SUPABASE_URL apontando para o Supabase local (http://127.0.0.1:<porta>). ' +
      'Execute "npm run docker:env" para gerar o .env.docker.local.'
    );
  }

  return isLocal ? new URL(url).origin : '';
};

// https://vitejs.dev/config/
export default defineConfig(({ mode }) => {
  assertPublicSupabaseKey(mode);
  const supabaseLocal = getLocalSupabaseOrigin(mode);
  // Fontes extras da CSP (vazias quando o front não usa o Supabase local)
  const connectSrcLocal = supabaseLocal ? ` ${supabaseLocal} ${supabaseLocal.replace(/^http/, 'ws')}` : '';
  const imgSrcLocal = supabaseLocal ? ` ${supabaseLocal}` : '';

  return {
    plugins: [react()],
    optimizeDeps: {
      exclude: ['lucide-react'],
    },
    build: {
      // Source maps para desarrollo (false para producción)
      sourcemap: process.env.NODE_ENV === 'development',
      rollupOptions: {
        output: {
          manualChunks: {
            // React y dependencias core
            'react-vendor': ['react', 'react-dom', 'react-router-dom'],
            // Supabase y autenticación
            'supabase-vendor': ['@supabase/supabase-js'],
            // Iconos
            'icons-vendor': ['lucide-react'],
          },
        },
      },
      // Aumentar el límite de advertencia a 600 KB
      chunkSizeWarningLimit: 600,
    },
    server: {
      // Headers de seguridad para desarrollo
      headers: {
        // Protección XSS
        'X-XSS-Protection': '1; mode=block',
        // Prevenir MIME type sniffing
        'X-Content-Type-Options': 'nosniff',
        // Controlar como el sitio puede ser embedido en frames (SAMEORIGIN permite iframes en el mismo origen)
        'X-Frame-Options': 'SAMEORIGIN',
        // Política de referrer
        'Referrer-Policy': 'strict-origin-when-cross-origin',
        // Content Security Policy con soporte para Google Maps, YouTube y Workers (Vite HMR)
        'Content-Security-Policy': `default-src 'self'; script-src 'self' 'unsafe-inline' 'unsafe-eval' https://maps.googleapis.com https://maps.gstatic.com; worker-src 'self' blob:; style-src 'self' 'unsafe-inline' https://fonts.googleapis.com https://maps.googleapis.com; font-src 'self' https://fonts.gstatic.com; img-src 'self' data: https: https://maps.googleapis.com https://maps.gstatic.com *.googlemaps.com${imgSrcLocal}; connect-src 'self' https: https://maps.googleapis.com${connectSrcLocal}; frame-src 'self' https://www.google.com https://maps.google.com https://www.youtube.com https://youtube.com;`,
        // Permissions Policy (removiendo 'location' que causaba warning)
        'Permissions-Policy': 'camera=(), microphone=(), payment=()'
      }
    },
    preview: {
      // Headers de seguridad para preview/producción
      headers: {
        'X-XSS-Protection': '1; mode=block',
        'X-Content-Type-Options': 'nosniff', 
        'X-Frame-Options': 'SAMEORIGIN',
        'Referrer-Policy': 'strict-origin-when-cross-origin',
        'Content-Security-Policy': `default-src 'self'; script-src 'self' https://maps.googleapis.com https://maps.gstatic.com; worker-src 'self' blob:; style-src 'self' 'unsafe-inline' https://fonts.googleapis.com https://maps.googleapis.com; font-src 'self' https://fonts.gstatic.com; img-src 'self' data: https: https://maps.googleapis.com https://maps.gstatic.com *.googlemaps.com${imgSrcLocal}; connect-src 'self' https: https://maps.googleapis.com${connectSrcLocal}; frame-src https://www.google.com https://maps.google.com;`,
        'Permissions-Policy': 'camera=(), microphone=(), location=(), payment=()',
        // Strict Transport Security (HSTS) - solo para HTTPS
        'Strict-Transport-Security': 'max-age=31536000; includeSubDomains'
      }
    }
  };
});
