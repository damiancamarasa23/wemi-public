import React, { useEffect, useRef, useState } from 'react';
import { Pressable, ScrollView, Text, View } from 'react-native';
import { C } from './theme';
import { Icono } from './iconos';
import { s } from './ui';

const DIAS = ['dom', 'lun', 'mar', 'mié', 'jue', 'vie', 'sáb'];
const DIAS_INICIAL = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
const MESES = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];
const dos = (n: number) => String(n).padStart(2, '0');

export const aISO = (y: number, m: number, d: number) => `${y}-${dos(m + 1)}-${dos(d)}`;
export function hoyISO() {
  const d = new Date();
  return aISO(d.getFullYear(), d.getMonth(), d.getDate());
}
function partesISO(iso: string) {
  const [y, m, d] = iso.split('-').map(Number);
  return { y, m: m - 1, d };
}
function textoFechaLarga(iso: string) {
  const { y, m, d } = partesISO(iso);
  const dia = DIAS[new Date(Date.UTC(y, m, d)).getUTCDay()];
  return `${dia} ${d} ${MESES[m].slice(0, 3)} ${y}`;
}

/** Fondo invisible que cierra el menú al tocar afuera. */
function Fondo({ onCerrar }: { onCerrar: () => void }) {
  return <Pressable onPress={onCerrar} accessibilityLabel="Cerrar" style={{ position: 'fixed', top: 0, left: 0, right: 0, bottom: 0, zIndex: 20 } as never} />;
}

function Boton({ etiqueta, texto, vacio, abierto, onPress, icono, obligatorio, deshabilitado }: {
  etiqueta: string; texto: string; vacio: boolean; abierto: boolean; onPress: () => void; icono: string; obligatorio?: boolean; deshabilitado?: boolean;
}) {
  return (
    <View style={{ gap: 6 }}>
      <Text style={s.etiqueta}>{etiqueta}{obligatorio ? ' *' : ''}</Text>
      <Pressable
        onPress={deshabilitado ? undefined : onPress}
        accessibilityRole="button"
        accessibilityLabel={`${etiqueta}: ${vacio ? 'sin elegir' : texto}`}
        accessibilityState={{ expanded: abierto, disabled: !!deshabilitado }}
        style={{ minHeight: 52, flexDirection: 'row', alignItems: 'center', gap: 10, paddingHorizontal: 14, borderRadius: 12, borderWidth: abierto ? 2 : 1.5, borderColor: abierto ? C.acc : C.border, backgroundColor: deshabilitado ? C.hundido : C.white }}
      >
        <Icono nombre={icono} tam={20} color={C.muted} />
        <Text numberOfLines={1} style={{ flex: 1, fontSize: 17, color: vacio ? C.placeholder : C.ink }}>{texto}</Text>
      </Pressable>
    </View>
  );
}

/** Calendario desplegable, como el de Google Calendar: mes con flechas y días para tocar. */
export function SelectorFecha({ etiqueta = 'Fecha', valor, onChange, obligatorio }: { etiqueta?: string; valor: string; onChange: (iso: string) => void; obligatorio?: boolean }) {
  const hoy = hoyISO();
  const base = partesISO(valor || hoy);
  const [abierto, setAbierto] = useState(false);
  const [mes, setMes] = useState({ y: base.y, m: base.m });

  function abrir() {
    const b = partesISO(valor || hoy);
    setMes({ y: b.y, m: b.m });
    setAbierto(true);
  }
  function mover(delta: number) {
    setMes((x) => {
      const n = new Date(x.y, x.m + delta, 1);
      return { y: n.getFullYear(), m: n.getMonth() };
    });
  }

  const primero = new Date(mes.y, mes.m, 1);
  const lugarInicial = (primero.getDay() + 6) % 7; // semana desde el lunes
  const diasMes = new Date(mes.y, mes.m + 1, 0).getDate();
  const celdas: (number | null)[] = [...Array(lugarInicial).fill(null), ...Array.from({ length: diasMes }, (_, i) => i + 1)];
  while (celdas.length % 7 !== 0) celdas.push(null);
  const hp = partesISO(hoy);
  const esMesActual = mes.y === hp.y && mes.m === hp.m;

  return (
    <View style={{ flex: 1, minWidth: 200, zIndex: abierto ? 40 : 0 }}>
      <Boton etiqueta={etiqueta} obligatorio={obligatorio} icono="calendario" abierto={abierto} vacio={!valor} texto={valor ? textoFechaLarga(valor) : 'Elegir fecha'} onPress={abrir} />
      {abierto ? (
        <>
          <Fondo onCerrar={() => setAbierto(false)} />
          <View style={{ position: 'absolute', top: 84, left: 0, width: 310, maxWidth: '100%', zIndex: 30, backgroundColor: C.white, borderRadius: 16, borderWidth: 1.5, borderColor: C.line, padding: 14, gap: 8, shadowColor: '#000', shadowOpacity: 0.15, shadowRadius: 18, shadowOffset: { width: 0, height: 8 } }}>
            <View style={{ flexDirection: 'row', alignItems: 'center' }}>
              <Text accessibilityRole="header" style={{ flex: 1, fontSize: 17, fontWeight: '700', color: C.ink, textTransform: 'capitalize' }}>{MESES[mes.m]} {mes.y}</Text>
              <Pressable onPress={() => mover(-1)} disabled={esMesActual} accessibilityRole="button" accessibilityLabel="Mes anterior" style={{ width: 40, height: 40, alignItems: 'center', justifyContent: 'center', opacity: esMesActual ? 0.3 : 1 }}>
                <Icono nombre="volver" tam={20} color={C.ink} />
              </Pressable>
              <Pressable onPress={() => mover(1)} accessibilityRole="button" accessibilityLabel="Mes siguiente" style={{ width: 40, height: 40, alignItems: 'center', justifyContent: 'center', transform: [{ rotate: '180deg' }] }}>
                <Icono nombre="volver" tam={20} color={C.ink} />
              </Pressable>
            </View>
            <View style={{ flexDirection: 'row' }}>
              {DIAS_INICIAL.map((d, i) => (
                <Text key={i} style={{ width: `${100 / 7}%`, textAlign: 'center', fontSize: 13, fontWeight: '600', color: C.muted }}>{d}</Text>
              ))}
            </View>
            <View style={{ flexDirection: 'row', flexWrap: 'wrap' }}>
              {celdas.map((d, i) => {
                if (d === null) return <View key={i} style={{ width: `${100 / 7}%`, height: 42 }} />;
                const iso = aISO(mes.y, mes.m, d);
                const pasado = iso < hoy;
                const elegido = iso === valor;
                const esHoy = iso === hoy;
                return (
                  <View key={i} style={{ width: `${100 / 7}%`, height: 42, alignItems: 'center', justifyContent: 'center' }}>
                    <Pressable
                      onPress={pasado ? undefined : () => { onChange(iso); setAbierto(false); }}
                      accessibilityRole="button"
                      accessibilityLabel={textoFechaLarga(iso)}
                      accessibilityState={{ selected: elegido, disabled: pasado }}
                      style={{ width: 38, height: 38, borderRadius: 19, alignItems: 'center', justifyContent: 'center', backgroundColor: elegido ? C.acc : 'transparent', borderWidth: esHoy && !elegido ? 1.5 : 0, borderColor: C.acc }}
                    >
                      <Text style={{ fontSize: 16, fontWeight: elegido || esHoy ? '700' : '500', color: elegido ? C.white : pasado ? C.iconoOff : esHoy ? C.acc : C.ink }}>{d}</Text>
                    </Pressable>
                  </View>
                );
              })}
            </View>
            <Pressable onPress={() => { onChange(hoy); setAbierto(false); }} accessibilityRole="button" style={{ minHeight: 40, alignItems: 'center', justifyContent: 'center' }}>
              <Text style={{ fontSize: 15, fontWeight: '700', color: C.acc, textDecorationLine: 'underline' }}>Hoy</Text>
            </Pressable>
          </View>
        </>
      ) : null}
    </View>
  );
}

function textoDuracion(min: number) {
  if (min < 60) return `${min} min`;
  const h = min / 60;
  return Number.isInteger(h) ? `${h} h` : `${Math.floor(h)} h ${min % 60} min`;
}
const aMin = (hhmm: string) => Number(hhmm.slice(0, 2)) * 60 + Number(hhmm.slice(3, 5));

/** Lista de horas cada 30 minutos, como la de Google Calendar. La de fin muestra la duración. */
export function SelectorHora({ etiqueta, valor, onChange, desde, deshabilitado, ayudaVacio }: {
  etiqueta: string; valor: string; onChange: (hhmm: string) => void; desde?: string; deshabilitado?: boolean; ayudaVacio?: string;
}) {
  const [abierto, setAbierto] = useState(false);
  const lista = useRef<{ scrollTo: (o: { y: number; animated?: boolean }) => void } | null>(null);
  const ini = desde ? aMin(desde) : null;
  const opciones: string[] = [];
  for (let m = ini === null ? 0 : ini + 30; m < 24 * 60; m += 30) opciones.push(`${dos(Math.floor(m / 60))}:${dos(m % 60)}`);

  useEffect(() => {
    if (!abierto) return;
    const i = Math.max(0, valor ? opciones.indexOf(valor) : ini === null ? 16 : 0); // sin hora elegida, arranca en 8:00
    const t = setTimeout(() => lista.current?.scrollTo({ y: Math.max(0, (i - 2) * 44), animated: false }), 0);
    return () => clearTimeout(t);
  }, [abierto]); // eslint-disable-line react-hooks/exhaustive-deps

  return (
    <View style={{ flex: 1, minWidth: 150, zIndex: abierto ? 40 : 0 }}>
      <Boton etiqueta={etiqueta} icono="reloj" abierto={abierto} vacio={!valor} deshabilitado={deshabilitado} texto={valor ? `${valor} hs` : deshabilitado && ayudaVacio ? ayudaVacio : 'Sin hora'} onPress={() => setAbierto(true)} />
      {abierto ? (
        <>
          <Fondo onCerrar={() => setAbierto(false)} />
          <View style={{ position: 'absolute', top: 84, left: 0, width: 220, maxWidth: '100%', zIndex: 30, backgroundColor: C.white, borderRadius: 16, borderWidth: 1.5, borderColor: C.line, paddingVertical: 6, shadowColor: '#000', shadowOpacity: 0.15, shadowRadius: 18, shadowOffset: { width: 0, height: 8 } }}>
            <ScrollView ref={lista as never} style={{ maxHeight: 264 }}>
              <Pressable onPress={() => { onChange(''); setAbierto(false); }} accessibilityRole="button" style={{ height: 44, justifyContent: 'center', paddingHorizontal: 16 }}>
                <Text style={{ fontSize: 16, color: C.muted, fontStyle: 'italic' }}>Sin hora</Text>
              </Pressable>
              {opciones.map((h) => {
                const on = h === valor;
                return (
                  <Pressable key={h} onPress={() => { onChange(h); setAbierto(false); }} accessibilityRole="button" accessibilityState={{ selected: on }}
                    style={{ height: 44, flexDirection: 'row', alignItems: 'center', paddingHorizontal: 16, backgroundColor: on ? C.soft : 'transparent' }}>
                    <Text style={{ fontSize: 17, fontWeight: on ? '700' : '500', color: on ? C.accTxt : C.ink }}>{h}</Text>
                    {ini !== null ? <Text style={{ marginLeft: 8, fontSize: 14, color: C.muted }}>({textoDuracion(aMin(h) - ini)})</Text> : null}
                  </Pressable>
                );
              })}
            </ScrollView>
          </View>
        </>
      ) : null}
    </View>
  );
}
