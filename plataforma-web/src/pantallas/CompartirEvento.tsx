import React, { useEffect, useState } from 'react';
import { Modal, Pressable, ScrollView, Text, View } from 'react-native';
import { Avatar } from '../avatar';
import { supabase } from '../supabase';
import { C } from '../theme';
import { Aviso, Boton, Cargando } from '../ui';
import { abrirWhatsApp, copiarTexto, linkInvitacion, textoInvitacionEvento } from '../compartir';

type Wemigo = { usuario_id: string; nombre: string; apellido: string; celular: string };

export type DatosCompartir = { id: string; titulo: string; cuando?: string; lugar?: string | null };

/** Botones para mandar el link de un evento. Pide el código de invitación de antemano para que WhatsApp abra al instante. */
export default function CompartirEvento({ evento, nombre }: { evento: DatosCompartir; nombre?: string }) {
  const [codigo, setCodigo] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [copiado, setCopiado] = useState(false);
  const [verWemigos, setVerWemigos] = useState(false);
  const [wemigos, setWemigos] = useState<Wemigo[] | null>(null);
  const [invitados, setInvitados] = useState<string[]>([]);

  useEffect(() => {
    supabase.rpc('obtener_codigo_invitacion').then(({ data, error: e }) => {
      if (e) setError('No pudimos preparar el link. Probá de nuevo en un momento.');
      else setCodigo(String(data));
    });
  }, []);

  const link = codigo ? linkInvitacion(codigo, evento.id) : '';
  const texto = codigo ? textoInvitacionEvento({ nombre, titulo: evento.titulo, cuando: evento.cuando, lugar: evento.lugar, link }) : '';

  // La lista del círculo se pide recién al abrir "Invitar a Wemigos".
  function alternarWemigos() {
    const abrir = !verWemigos;
    setVerWemigos(abrir);
    if (abrir && wemigos === null) {
      supabase.rpc('circulo_para_invitar').then(({ data, error: e }) => {
        if (e) { setError('No pudimos cargar a tus wemigos. Probá de nuevo en un momento.'); setWemigos([]); }
        else setWemigos((data ?? []) as Wemigo[]);
      });
    }
  }

  function invitar(w: Wemigo) {
    if (!codigo) return;
    abrirWhatsApp(texto, w.celular);
    setInvitados((x) => (x.includes(w.usuario_id) ? x : [...x, w.usuario_id]));
  }

  async function copiar() {
    const ok = await copiarTexto(link);
    setCopiado(ok);
    if (!ok) setError('No se pudo copiar. Copiá el link a mano desde el mensaje de WhatsApp.');
    else setTimeout(() => setCopiado(false), 2500);
  }

  return (
    <View style={{ gap: 10 }}>
      <View style={{ flexDirection: 'row', flexWrap: 'nowrap', alignItems: 'center', gap: 8 }}>
        <View style={{ flexGrow: 1, flexBasis: 150 }}><Boton texto="Invitar a Wemigos" compacto habilitado={!!codigo} onPress={alternarWemigos} /></View>
        <View style={{ flexGrow: 1, flexBasis: 150 }}><Boton texto="Invitar por WhatsApp" compacto contorno habilitado={!!codigo} onPress={() => abrirWhatsApp(texto)} /></View>
        <View style={{ flexGrow: 0, flexShrink: 0, minWidth: 96 }}><Boton texto={copiado ? '¡Link copiado!' : 'Copiar link'} compacto secundario habilitado={!!codigo} onPress={copiar} /></View>
      </View>
      <Modal visible={verWemigos} transparent animationType="fade" onRequestClose={() => setVerWemigos(false)}>
        <Pressable onPress={() => setVerWemigos(false)} accessibilityLabel="Cerrar" style={{ flex: 1, backgroundColor: 'rgba(31,27,22,0.45)', alignItems: 'center', justifyContent: 'center', padding: 16 }}>
          <Pressable onPress={() => {}} style={{ width: '100%', maxWidth: 480, maxHeight: '85%', backgroundColor: C.bg, borderRadius: 20, padding: 20, gap: 12 }}>
            <Text accessibilityRole="header" style={{ fontSize: 22, fontWeight: '700', color: C.ink }}>Invitar a Wemigos</Text>
            <Text style={{ fontSize: 15, lineHeight: 21, color: C.muted }}>{`Se abre WhatsApp con la invitación a "${evento.titulo}" lista para enviar.`}</Text>
            {wemigos === null ? <Cargando filas={3} alto={52} /> : wemigos.length === 0 ? (
              <Aviso tipo="info" texto="Todavía no tenés wemigos en tu círculo. Compartí el link por WhatsApp y, si se registran con él, quedan en tu círculo." />
            ) : (
              <ScrollView style={{ flexGrow: 0 }} contentContainerStyle={{ gap: 8 }}>
                {wemigos.map((w) => (
                  <View key={w.usuario_id} style={{ flexDirection: 'row', alignItems: 'center', gap: 10, backgroundColor: C.white, borderWidth: 1, borderColor: C.line, borderRadius: 14, paddingVertical: 8, paddingHorizontal: 12 }}>
                    <Avatar url={null} nombre={w.nombre} apellido={w.apellido} tam={36} />
                    <Text numberOfLines={1} style={{ flex: 1, fontSize: 16, fontWeight: '600', color: C.ink }}>{`${w.nombre} ${w.apellido}`.trim()}</Text>
                    <View style={{ minWidth: 110 }}><Boton texto={invitados.includes(w.usuario_id) ? 'Invitado/a' : 'Invitar'} compacto contorno={invitados.includes(w.usuario_id)} onPress={() => invitar(w)} /></View>
                  </View>
                ))}
              </ScrollView>
            )}
            <Boton texto="Cerrar" secundario onPress={() => setVerWemigos(false)} />
          </Pressable>
        </Pressable>
      </Modal>
      {error ? <Aviso texto={error} /> : null}
    </View>
  );
}
