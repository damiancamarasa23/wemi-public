import React, { useEffect, useState } from 'react';
import { Text, View } from 'react-native';
import { supabase } from '../supabase';
import { C } from '../theme';
import { Aviso, Boton } from '../ui';
import { abrirWhatsApp, compartirNativo, copiarTexto, linkInvitacion, puedeCompartirNativo, textoInvitacionEvento } from '../compartir';

export type DatosCompartir = { id: string; titulo: string; cuando?: string; lugar?: string | null };

/** Botones para mandar el link de un evento. Pide el código de invitación de antemano para que WhatsApp abra al instante. */
export default function CompartirEvento({ evento, nombre }: { evento: DatosCompartir; nombre?: string }) {
  const [codigo, setCodigo] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [copiado, setCopiado] = useState(false);

  useEffect(() => {
    supabase.rpc('obtener_codigo_invitacion').then(({ data, error: e }) => {
      if (e) setError('No pudimos preparar el link. Probá de nuevo en un momento.');
      else setCodigo(String(data));
    });
  }, []);

  const link = codigo ? linkInvitacion(codigo, evento.id) : '';
  const texto = codigo ? textoInvitacionEvento({ nombre, titulo: evento.titulo, cuando: evento.cuando, lugar: evento.lugar, link }) : '';

  async function copiar() {
    const ok = await copiarTexto(link);
    setCopiado(ok);
    if (!ok) setError('No se pudo copiar. Copiá el link a mano desde el mensaje de WhatsApp.');
    else setTimeout(() => setCopiado(false), 2500);
  }

  return (
    <View style={{ gap: 10 }}>
      <Boton texto="Compartir por WhatsApp" habilitado={!!codigo} onPress={() => abrirWhatsApp(texto)} />
      <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 10 }}>
        <View style={{ flex: 1, minWidth: 150 }}><Boton texto={copiado ? '¡Link copiado!' : 'Copiar link'} secundario habilitado={!!codigo} onPress={copiar} /></View>
        {puedeCompartirNativo() ? (
          <View style={{ flex: 1, minWidth: 150 }}><Boton texto="Más opciones" secundario habilitado={!!codigo} onPress={() => compartirNativo(texto, evento.titulo)} /></View>
        ) : null}
      </View>
      <Text style={{ fontSize: 14, lineHeight: 20, color: C.muted }}>
        En WhatsApp elegís a quién mandarlo. Quien abre el link crea su cuenta (si no la tiene) y después decide si se anota. Si la persona se registra con tu link, también te queda la invitación a tu círculo.
      </Text>
      {error ? <Aviso texto={error} /> : null}
    </View>
  );
}
