import React, { useEffect, useState } from 'react';
import { Text, View } from 'react-native';
import { supabase } from '../supabase';
import { Avatar } from '../avatar';
import { C, FUENTE } from '../theme';
import { Icono } from '../iconos';
import { Aviso, Boton, Cargando, textoError, useAncho } from '../ui';
import { abrirWhatsApp, linkInvitacion } from '../compartir';

type Persona = { usuario_id: string; nombre: string; apellido: string };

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
    supabase.rpc('mi_circulo').then(({ data, error: e }) => {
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
          <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 12, justifyContent: 'space-between' }}>
            {gente.map((p) => (
              <View key={p.usuario_id} style={{ width: grande ? '49%' : '100%', flexDirection: 'row', alignItems: 'center', gap: 14, backgroundColor: C.white, borderWidth: 1.5, borderColor: C.line, borderRadius: 16, padding: 14 }}>
                <Avatar url={null} nombre={p.nombre} apellido={p.apellido} tam={48} />
                <Text numberOfLines={1} style={{ flex: 1, fontSize: 17, fontWeight: '600', color: C.ink }}>{`${p.nombre} ${p.apellido}`.trim()}</Text>
              </View>
            ))}
          </View>
        </View>
      )}
    </View>
  );
}
