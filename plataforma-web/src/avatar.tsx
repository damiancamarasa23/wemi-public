import React from 'react';
import { Image, Text, View } from 'react-native';
import { C } from './theme';

export function Avatar({ url, nombre, apellido, tam = 48 }: { url: string | null; nombre?: string; apellido?: string; tam?: number }) {
  const iniciales = `${(nombre ?? '').trim().charAt(0)}${(apellido ?? '').trim().charAt(0)}`.toUpperCase() || '?';
  if (url) {
    return <Image source={{ uri: url }} accessibilityLabel="Tu foto" style={{ width: tam, height: tam, borderRadius: tam / 2, borderWidth: 2, borderColor: C.gente, backgroundColor: C.genteSoft }} />;
  }
  return (
    <View accessibilityLabel={`Iniciales ${iniciales}`} style={{ width: tam, height: tam, borderRadius: tam / 2, backgroundColor: C.gente, alignItems: 'center', justifyContent: 'center' }}>
      <Text style={{ fontSize: tam / 2 - 2, fontWeight: '700', color: C.ink }}>{iniciales}</Text>
    </View>
  );
}
