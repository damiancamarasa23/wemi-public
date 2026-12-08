import React, { useEffect, useState } from 'react';
import { Pressable, Text, View } from 'react-native';
import { supabase } from '../supabase';
import { Avatar } from '../avatar';
import { C, FUENTE } from '../theme';
import { Icono } from '../iconos';
import { Aviso, Boton, Cargando, textoError, useAncho } from '../ui';
import { abrirWhatsApp, linkInvitacion } from '../compartir';

type Persona = { usuario_id: string; nombre: string; apellido: string; en_comun: string[] };

const MAXIMO_VISIBLE = 3;

/** Una persona del círculo, con los intereses que tienen en común (3 a la vista, el resto con "Ver más"). */
function TarjetaPersona({ p, grande }: { p: Persona; grande: boolean }) {
  const [todos, setTodos] = useState(false);
  const comunes = p.en_comun ?? [];
  const visibles = todos ? comunes : comunes.slice(0, MAXIMO_VISIBLE);
  const resto = comunes.length - MAXIMO_VISIBLE;
  return (
    <View style={{ width: grande ? '49%' : '100%', flexDirection: 'row', alignItems: 'flex-start', gap: 14, backgroundColor: C.white, borderWidth: 1.5, borderColor: C.line, borderRadius: 16, padding: 14 }}>
      <Avatar url={null} nombre={p.nombre} apellido={p.apellido} tam={48} />
      <View style={{ flex: 1, gap: 6, minHeight: 48, justifyContent: 'center' }}>
        <Text numberOfLines={1} style={{ fontSize: 17, fontWeight: '600', color: C.ink }}>{`${p.nombre} ${p.apellido}`.trim()}</Text>
        {comunes.length > 0 ? (
          <View style={{ flexDirection: 'row', flexWrap: 'wrap', alignItems: 'center', gap: 6 }}>
            {visibles.map((n) => (
              <View key={n} style={{ backgroundColor: C.soft, borderRadius: 999, paddingVertical: 3, paddingHorizontal: 10 }}>
                <Text style={{ fontSize: 13, lineHeight: 18, color: C.accTxt, fontWeight: '600' }}>{n}</Text>
              </View>
            ))}
            {resto > 0 ? (
              <Pressable onPress={() => setTodos((v) => !v)} accessibilityRole="button" accessibilityState={{ expanded: todos }} style={{ minHeight: 28, justifyContent: 'center' }}>
                <Text style={{ fontSize: 13, fontWeight: '700', color: C.acc, textDecorationLine: 'underline' }}>{todos ? 'Ver menos' : `Ver ${resto} más`}</Text>
              </Pressable>
            ) : null}
          </View>
        ) : null}
      </View>
    </View>
  );
}

function invitarPorWhatsApp(codigo: string, nombre?: string) {
  const quien = nombre ? `Soy ${nombre}. ` : '';
  abrirWhatsApp(`${quien}Estoy usando Wemi para encontrar planes y reencontrarme con gente que comparte mis intereses. Sumate acá: ${linkInvitacion(codigo)}`);
}

export default function MiCirculo({ nombre, version }: { nombre?: string; version: number }) {
  const grande = useAncho();
  const [gente, setGente] = useState<Persona[] | null>(null);
  const [codigo, setCodigo] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    supabase.rpc('mi_circulo_con_intereses').then(({ data, error: e }) => {
      if (e) setError(textoError(e));
      else { setError(null); setGente((data ?? []) as Persona[]); }
    });
  }, [version]);

  // El código se pide de antemano: así el botón abre WhatsApp al instante, sin esperas (los navegadores bloquean ventanas abiertas tarde).
  useEffect(() => {
    supabase.rpc('obtener_codigo_invitacion').then(({ data, error: e }) => {
      if (e) setError(textoError(e));
      else setCodigo(String(data));
    });
  }, []);

  return (
    <View style={{ gap: 20, width: '100%', maxWidth: 820 }}>
      <View style={{ backgroundColor: C.white, borderWidth: 1, borderColor: C.line, borderRadius: 18, padding: 22, gap: 12, shadowColor: C.sombra, shadowOffset: { width: 0, height: 2 }, shadowOpacity: 0.06, shadowRadius: 10, elevation: 2 }}>
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12 }}>
          <View style={{ width: 48, height: 48, borderRadius: 24, backgroundColor: C.genteSoft, alignItems: 'center', justifyContent: 'center' }}>
            <Icono nombre="invitar" color={C.genteTxt} tam={26} />
          </View>
          <Text style={{ flex: 1, fontFamily: FUENTE.titulo, fontSize: 19, fontWeight: '700', color: C.ink }}>Invitá a tus amigos y conocidos</Text>
        </View>
        <Text style={{ fontSize: 16, lineHeight: 23, color: C.muted }}>
          Mandales un link por WhatsApp. Si se suman y aceptan, quedan en tu círculo y vos en el suyo. Así vas a poder ver a qué planes se anotan.
        </Text>
        <View style={{ maxWidth: 340 }}>
          <Boton texto="Invitar por WhatsApp" habilitado={!!codigo} onPress={() => codigo && invitarPorWhatsApp(codigo, nombre)} />
        </View>
      </View>

      {error ? <Aviso texto={error} /> : null}

      {gente === null ? (
        <Cargando filas={2} alto={72} />
      ) : gente.length === 0 ? (
        <View style={{ alignItems: 'center', gap: 10, paddingVertical: 28, borderWidth: 1.5, borderStyle: 'dashed', borderColor: C.line, borderRadius: 18 }}>
          <View style={{ width: 56, height: 56, borderRadius: 28, backgroundColor: C.genteSoft, alignItems: 'center', justifyContent: 'center' }}>
            <Icono nombre="gente" color={C.genteTxt} tam={28} />
          </View>
          <Text style={{ fontSize: 16, lineHeight: 23, color: C.muted, textAlign: 'center', maxWidth: 420, paddingHorizontal: 16 }}>Tu círculo está vacío. Invitá a alguien por WhatsApp y vean juntos qué planes hay.</Text>
        </View>
      ) : (
        <View style={{ gap: 12 }}>
          <Text accessibilityRole="header" style={{ fontFamily: FUENTE.titulo, fontSize: 20, fontWeight: '700', color: C.ink }}>
            {gente.length === 1 ? 'Tu círculo: 1 persona' : `Tu círculo: ${gente.length} personas`}
          </Text>
          <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 12, justifyContent: 'space-between', alignItems: 'flex-start' }}>
            {gente.map((p) => <TarjetaPersona key={p.usuario_id} p={p} grande={grande} />)}
          </View>
        </View>
      )}
    </View>
  );
}
