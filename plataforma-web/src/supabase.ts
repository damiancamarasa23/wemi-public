import 'react-native-url-polyfill/auto';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { createClient } from '@supabase/supabase-js';

// Se leen del archivo .env (ver README). Solo va la clave PÚBLICA (anon o publishable).
const URL_SUPABASE = process.env.EXPO_PUBLIC_SUPABASE_URL ?? '';
const CLAVE = process.env.EXPO_PUBLIC_SUPABASE_KEY ?? '';

export const claveSecreta = /service_role|sb_secret_/.test(CLAVE);
export const configurado = URL_SUPABASE.startsWith('https://') && CLAVE.length > 20 && !claveSecreta;

export const supabase = createClient(
  configurado ? URL_SUPABASE : 'https://sin-configurar.supabase.co',
  configurado ? CLAVE : 'sin-configurar',
  {
    auth: {
      storage: AsyncStorage,
      autoRefreshToken: true,
      persistSession: true,
      detectSessionInUrl: false,
    },
  },
);
