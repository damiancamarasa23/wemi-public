import React, { useState } from 'react';
import { Text, View } from 'react-native';
import * as ImagePicker from 'expo-image-picker';
import { manipulateAsync, SaveFormat } from 'expo-image-manipulator';
import { supabase } from '../supabase';
import { Avatar } from '../avatar';
import { base64ABytes, MiUsuario } from '../perfil';
import { C, FUENTE } from '../theme';
import { Aviso, Boton, Pantalla, Titulo, textoError } from '../ui';

const PAISES: Record<string, string> = { AR: 'Argentina', ES: 'España' };

function Dato({ etiqueta, valor, ultimo }: { etiqueta: string; valor: string; ultimo?: boolean }) {
  return (
    <View style={{ flexDirection: 'row', justifyContent: 'space-between', gap: 12, paddingVertical: 14, borderBottomWidth: ultimo ? 0 : 1, borderBottomColor: C.line }}>
      <Text style={{ fontSize: 16, color: C.muted }}>{etiqueta}</Text>
      <Text style={{ fontSize: 16, fontWeight: '600', color: C.ink, flexShrink: 1, textAlign: 'right' }}>{valor}</Text>
    </View>
  );
}

export default function Perfil({ usuario, fotoUrl, onCambio, onVolver, onSalir }: {
  usuario: MiUsuario; fotoUrl: string | null; onCambio: () => Promise<void>; onVolver: () => void; onSalir: () => void;
}) {
  const [subiendo, setSubiendo] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function cambiarFoto() {
    setError(null);
    try {
      const r = await ImagePicker.launchImageLibraryAsync({ mediaTypes: ['images'], allowsEditing: true, aspect: [1, 1], quality: 1 });
      if (r.canceled || !r.assets?.[0]) return;
      setSubiendo(true);
      // Se achica y comprime en el teléfono antes de subir (queda muy por debajo del límite de 2 MB).
      const m = await manipulateAsync(r.assets[0].uri, [{ resize: { width: 512 } }], { compress: 0.7, format: SaveFormat.JPEG, base64: true });
      if (!m.base64) throw new Error('No se pudo preparar la imagen');
      const { data: ses } = await supabase.auth.getSession();
      const uid = ses.session?.user.id;
      if (!uid) throw new Error('Tu sesión venció. Volvé a ingresar.');
      const ruta = `${uid}/foto-${Date.now()}.jpg`;
      const { error: eSubir } = await supabase.storage.from('fotos').upload(ruta, base64ABytes(m.base64), { contentType: 'image/jpeg' });
      if (eSubir) throw eSubir;
      const { error: eGuardar } = await supabase.rpc('guardar_foto', { p_path: ruta });
      if (eGuardar) throw eGuardar;
      if (usuario.foto_path) await supabase.storage.from('fotos').remove([usuario.foto_path]);
      await onCambio();
    } catch (e) {
      setError(textoError(e as { message?: string }));
    } finally {
      setSubiendo(false);
    }
  }

  const ubicacion = [usuario.localidad, usuario.provincia, PAISES[usuario.pais] ?? usuario.pais].filter(Boolean).join(', ');
  return (
    <Pantalla ancho="medio" textoSalir="Volver" onSalir={onVolver} pie={<Boton texto="Cerrar sesión" secundario onPress={onSalir} />}>
      <Titulo>Mi perfil</Titulo>
      <View style={{ alignItems: 'center', gap: 14 }}>
        <Avatar url={fotoUrl} nombre={usuario.nombre} apellido={usuario.apellido} tam={112} />
        <Text style={{ fontFamily: FUENTE.titulo, fontSize: 22, fontWeight: '700', color: C.ink }}>{`${usuario.nombre} ${usuario.apellido}`}</Text>
        <View style={{ width: '100%', maxWidth: 280 }}>
          <Boton texto={fotoUrl ? 'Cambiar foto' : 'Agregar foto'} contorno compacto cargando={subiendo} onPress={cambiarFoto} />
        </View>
      </View>
      {error ? <Aviso texto={error} /> : null}
      <View style={{ backgroundColor: C.white, borderWidth: 1, borderColor: C.line, borderRadius: 16, paddingHorizontal: 16 }}>
        <Dato etiqueta="Celular" valor={usuario.celular} />
        <Dato etiqueta="Ubicación" valor={ubicacion} />
        <Dato etiqueta="Rango de edad" valor={usuario.rango_etario} ultimo />
      </View>
      <Text style={{ fontSize: 14, color: C.muted }}>Tus datos se podrán editar más adelante. Por ahora, solo la foto.</Text>
    </Pantalla>
  );
}
