import React, { useEffect, useState } from 'react';
import { Pressable, Text, View } from 'react-native';
import { supabase } from '../supabase';
import { Avatar } from '../avatar';
import { C, FUENTE } from '../theme';
import { Icono } from '../iconos';
import { Aviso, Boton, Cargando, textoError, useAncho } from '../ui';
import { abrirWhatsApp, linkInvitacion } from '../compartir';
import { DelCirculo, EventoMio } from '../eventos';
import { DetalleEvento, Tarjeta, TarjetaCompleta, useDetalleEvento } from './TarjetaEvento';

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
  const [eventos, setEventos] = useState<EventoMio[]>([]);
  const [delCirculo, setDelCirculo] = useState<DelCirculo[]>([]);
  const [trabajando, setTrabajando] = useState<string | null>(null);
  const { abiertoId, abrir, volver, raiz } = useDetalleEvento();

  // Eventos futuros a los que se anotó alguien de mi círculo (los que yo puedo ver y cuya participación me dejan ver).
  const cargarEventos = React.useCallback(async () => {
    const [{ data: ev }, { data: c }] = await Promise.all([supabase.rpc('mis_eventos', { p_incluir_circulo: true }), supabase.rpc('circulo_en_eventos')]);
    const quienes = (c ?? []) as DelCirculo[];
    const ids = new Set(quienes.map((x) => x.evento_id));
    setDelCirculo(quienes);
    setEventos(((ev ?? []) as EventoMio[]).filter((e) => ids.has(e.id) && !e.es_mio && !e.cancelado)
      .sort((a, b) => (a.fecha_inicio ?? '9999').localeCompare(b.fecha_inicio ?? '9999')));
  }, []);
  useEffect(() => { cargarEventos(); }, [cargarEventos, version]);

  async function responder(ev: EventoMio, respuesta: 'me_anoto' | 'no_me_interesa' | 'pendiente', participacion?: string) {
    setTrabajando(ev.id); setError(null);
    const { error: e } = await supabase.rpc('responder_evento', { p_evento: ev.id, p_respuesta: respuesta, p_participacion: participacion ?? null });
    setTrabajando(null);
    if (e) return setError(textoError(e));
    await cargarEventos();
  }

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

  const abierto = abiertoId ? eventos.find((e) => e.id === abiertoId) : undefined;
  if (abierto) {
    return (
      <View ref={raiz}>
        <DetalleEvento onVolver={volver}>
          {error ? <Aviso texto={error} /> : null}
          <TarjetaCompleta
            ev={abierto} nombre={nombre} ancho="100%" ocupado={trabajando === abierto.id}
            onResponder={(r, p) => responder(abierto, r, p)} onEditar={() => {}} onCancelar={async () => false} onFinalizar={async () => false} onFeedback={() => {}}
            circulo={delCirculo.filter((c) => c.evento_id === abierto.id)}
          />
        </DetalleEvento>
      </View>
    );
  }

  return (
    <View ref={raiz} style={{ gap: 20, width: '100%', maxWidth: 820 }}>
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

      {eventos.length > 0 ? (
        <View style={{ gap: 12 }}>
          <View style={{ gap: 2 }}>
            <Text accessibilityRole="header" style={{ fontFamily: FUENTE.titulo, fontSize: 20, fontWeight: '700', color: C.ink }}>A dónde van tus wemigos</Text>
            <Text style={{ fontSize: 15, color: C.muted }}>Planes próximos a los que se anotaron personas de tu círculo.</Text>
          </View>
          <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 16, alignItems: 'stretch', justifyContent: 'space-between' }}>
            {eventos.map((ev) => (
              <Tarjeta key={ev.id} ev={ev} ancho={grande ? '48.5%' : '100%'} circulo={delCirculo.filter((c) => c.evento_id === ev.id)} onAbrir={() => abrir(ev.id)} />
            ))}
          </View>
        </View>
      ) : null}
    </View>
  );
}
