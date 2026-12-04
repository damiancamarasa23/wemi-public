import React from 'react';
import { Text, View } from 'react-native';
import { C } from '../theme';
import { Icono } from '../iconos';
import { Boton, Marca, Pantalla, Titulo, useAncho } from '../ui';

const PUNTOS = [
  { icono: 'estrella', texto: 'Contanos qué te gusta hacer.' },
  { icono: 'gente', texto: 'Te avisamos cuando alguien de tu círculo comparte tu interés.' },
  { icono: 'calendario', texto: 'Se arma el plan: sumate con un toque.' },
];

/** Primera pantalla de quien llega por un link de invitación sin sesión: ¿ya tenés cuenta o no? */
export default function Bienvenida({ quienInvita, eventoInvitado, onTengoCuenta, onCrearCuenta }: {
  quienInvita?: string | null; eventoInvitado?: string | null; onTengoCuenta: () => void; onCrearCuenta: () => void;
}) {
  const grande = useAncho();
  const quien = quienInvita ? `${quienInvita} te invitó` : 'Te invitaron';
  return (
    <Pantalla pie={<View style={{ gap: 6 }}><Boton texto="Ya tengo cuenta, ingresar" onPress={onTengoCuenta} /><Boton texto="Crear cuenta" secundario onPress={onCrearCuenta} /></View>}>
      {grande ? null : <View style={{ alignItems: 'center', paddingTop: 4 }}><Marca tam={30} /></View>}
      <Titulo>Bienvenido a Wemi</Titulo>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12, backgroundColor: C.genteSoft, borderRadius: 16, padding: 16 }}>
        <View style={{ width: 44, height: 44, borderRadius: 22, backgroundColor: C.white, alignItems: 'center', justifyContent: 'center' }}>
          <Icono nombre="invitar" tam={24} color={C.genteTxt} grosor={2} />
        </View>
        <Text style={{ flex: 1, fontSize: 17, lineHeight: 24, fontWeight: '600', color: C.genteTxt }}>
          {eventoInvitado ? `${quien} a "${eventoInvitado}".` : `${quien} a Wemi.`}
        </Text>
      </View>
      <View style={{ gap: 14 }}>
        {PUNTOS.map((p) => (
          <View key={p.icono} style={{ flexDirection: 'row', alignItems: 'center', gap: 12 }}>
            <View style={{ width: 36, height: 36, borderRadius: 18, backgroundColor: C.bg, borderWidth: 1, borderColor: C.line, alignItems: 'center', justifyContent: 'center' }}>
              <Icono nombre={p.icono} tam={19} color={C.muted} grosor={2} />
            </View>
            <Text style={{ flex: 1, fontSize: 16, lineHeight: 23, color: C.ink }}>{p.texto}</Text>
          </View>
        ))}
      </View>
      <Text style={{ fontSize: 15, lineHeight: 22, color: C.muted }}>Si ya tenés cuenta, ingresá y la invitación se suma sola. Si es tu primera vez, creá tu cuenta: es rápido.</Text>
    </Pantalla>
  );
}
