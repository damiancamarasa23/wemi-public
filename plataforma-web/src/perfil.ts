import { useCallback, useEffect, useState } from 'react';
import { supabase } from './supabase';

export type MiUsuario = {
  nombre: string; apellido: string; celular: string; pais: string; provincia: string; localidad: string;
  rango_etario: string; foto_path: string | null;
};

/** Datos de la persona logueada y la dirección temporal de su foto (el espacio de fotos es privado). */
export function useMiUsuario() {
  const [usuario, setUsuario] = useState<MiUsuario | null>(null);
  const [fotoUrl, setFotoUrl] = useState<string | null>(null);
  const [cargando, setCargando] = useState(true);

  const recargar = useCallback(async () => {
    const { data } = await supabase
      .from('usuarios')
      .select('nombre,apellido,celular,pais,provincia,localidad,rango_etario,foto_path')
      .maybeSingle();
    const u = (data as MiUsuario | null) ?? null;
    setUsuario(u);
    if (u?.foto_path) {
      const { data: firmada } = await supabase.storage.from('fotos').createSignedUrl(u.foto_path, 3600);
      setFotoUrl(firmada?.signedUrl ?? null);
    } else {
      setFotoUrl(null);
    }
    setCargando(false);
  }, []);

  useEffect(() => { recargar(); }, [recargar]);
  return { usuario, fotoUrl, cargando, recargar };
}

/** Base64 a bytes (sin depender de librerías extra). */
export function base64ABytes(b64: string): Uint8Array {
  const tabla = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  const limpio = b64.replace(/[^A-Za-z0-9+/]/g, '');
  const salida = new Uint8Array(Math.floor((limpio.length * 3) / 4));
  let o = 0;
  for (let i = 0; i < limpio.length; i += 4) {
    const a = tabla.indexOf(limpio[i]);
    const b = tabla.indexOf(limpio[i + 1]);
    const c = i + 2 < limpio.length ? tabla.indexOf(limpio[i + 2]) : -1;
    const d = i + 3 < limpio.length ? tabla.indexOf(limpio[i + 3]) : -1;
    salida[o++] = (a << 2) | (b >> 4);
    if (c >= 0) salida[o++] = ((b & 15) << 4) | (c >> 2);
    if (d >= 0) salida[o++] = ((c & 3) << 6) | d;
  }
  return salida.slice(0, o);
}

export type PerfilGuardado = {
  motivacion: string[];
  intereses: { interes: string; nivel: string | null }[];
  respuestas: Record<string, unknown>;
};

/** Lo que la persona ya contestó en el registro (para mostrarlo marcado al volver a un paso). `null` mientras carga. */
export function usePerfilGuardado(): PerfilGuardado | null {
  const [perfil, setPerfil] = useState<PerfilGuardado | null>(null);
  useEffect(() => {
    let vivo = true;
    supabase.from('mi_perfil').select('motivacion,intereses,respuestas').maybeSingle().then(({ data }) => {
      if (!vivo) return;
      const d = data as Partial<PerfilGuardado> | null;
      setPerfil({ motivacion: d?.motivacion ?? [], intereses: d?.intereses ?? [], respuestas: d?.respuestas ?? {} });
    });
    return () => { vivo = false; };
  }, []);
  return perfil;
}
