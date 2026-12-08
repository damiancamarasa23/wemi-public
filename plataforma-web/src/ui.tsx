import React, { useEffect, useRef, useState } from 'react';
import {
  ActivityIndicator, Animated, FlatList, KeyboardAvoidingView, Modal, Platform, Pressable, ScrollView,
  StyleSheet, Text, TextInput, TextInputProps, View, useWindowDimensions,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { C, FUENTE } from './theme';
import Svg, { Circle } from 'react-native-svg';
import { Icono } from './iconos';

/** true en pantallas de computadora (más de 900 px de ancho). */
export function useAncho() {
  const { width } = useWindowDimensions();
  return width >= 900;
}

const ANCHOS = { estrecho: 520, medio: 760, ancho: 1000 };

/** Pantalla con contenido que se desplaza y un pie fijo (el botón). En computadora: encabezado, tarjeta centrada y botones de ancho limitado. */
export function Pantalla({ children, pie, onSalir, textoSalir = 'Salir', ancho = 'estrecho' }: { children: React.ReactNode; pie?: React.ReactNode; onSalir?: () => void; textoSalir?: string; ancho?: keyof typeof ANCHOS }) {
  const grande = useAncho();
  const max = ANCHOS[ancho];
  const salir = onSalir ? (
    <Pressable onPress={onSalir} accessibilityRole="button" accessibilityLabel={textoSalir} style={s.salir} hitSlop={8}>
      <Text style={s.salirTxt}>{textoSalir}</Text>
    </Pressable>
  ) : null;
  return (
    <SafeAreaView style={s.safe} edges={['top', 'bottom']}>
      {grande ? (
        <View style={{ backgroundColor: C.white, borderBottomWidth: 1, borderBottomColor: C.line, paddingHorizontal: 32, minHeight: 64, flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between' }}>
          <Marca />
          {onSalir ? (
            <Pressable onPress={onSalir} accessibilityRole="button" accessibilityLabel={textoSalir} style={s.salirCab} hitSlop={8}>
              <Text style={s.salirTxt}>{textoSalir}</Text>
            </Pressable>
          ) : null}
        </View>
      ) : null}
      <KeyboardAvoidingView style={{ flex: 1 }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
        <ScrollView contentContainerStyle={[s.cont, grande && { padding: 32, alignItems: 'center' }]} keyboardShouldPersistTaps="handled">
          <View style={[{ width: '100%', maxWidth: max, gap: 16 }, grande && { backgroundColor: C.white, borderRadius: 24, borderWidth: 1, borderColor: C.line, padding: 40, gap: 20, shadowColor: C.sombra, shadowOffset: { width: 0, height: 4 }, shadowOpacity: 0.07, shadowRadius: 18, elevation: 3 }]}>
            {!grande ? (
              <View style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between' }}>
                <Marca tam={22} />
                {salir}
              </View>
            ) : null}
            {children}
            {grande && pie ? <View style={{ width: '100%', maxWidth: 380, alignSelf: 'center', gap: 4, marginTop: 8 }}>{pie}</View> : null}
          </View>
        </ScrollView>
        {!grande && pie ? <View style={s.pie}>{pie}</View> : null}
      </KeyboardAvoidingView>
    </SafeAreaView>
  );
}

/** Esqueleto de carga: bloques grises que laten suavemente mientras llegan los datos. */
export function Cargando({ filas = 3, alto = 120 }: { filas?: number; alto?: number }) {
  const a = useRef(new Animated.Value(0.55)).current;
  useEffect(() => {
    const anim = Animated.loop(Animated.sequence([
      Animated.timing(a, { toValue: 1, duration: 800, useNativeDriver: true }),
      Animated.timing(a, { toValue: 0.55, duration: 800, useNativeDriver: true }),
    ]));
    anim.start();
    return () => anim.stop();
  }, [a]);
  return (
    <Animated.View accessibilityRole="progressbar" accessibilityLabel="Cargando" style={{ opacity: a, gap: 14 }}>
      {Array.from({ length: filas }).map((_, i) => (
        <View key={i} style={{ height: alto, borderRadius: 18, backgroundColor: C.hueco }} />
      ))}
    </Animated.View>
  );
}

/** Logotipo: dos aros que se cruzan (vos y tu gente) y el nombre. */
export function Marca({ tam = 26 }: { tam?: number }) {
  const alto = Math.round(tam * 1.05);
  return (
    <View accessibilityRole="header" accessibilityLabel="Wemi" style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
      <Svg width={alto * 1.6} height={alto} viewBox="0 0 44 28" accessibilityElementsHidden>
        <Circle cx={14} cy={14} r={11} fill="none" stroke={C.acc} strokeWidth={4} />
        <Circle cx={30} cy={14} r={11} fill="none" stroke={C.gente} strokeWidth={4} />
      </Svg>
      <Text style={{ fontFamily: FUENTE.titulo, fontSize: Math.round(tam * 1.1), fontWeight: '700', letterSpacing: -0.5, color: C.ink }}>wemi</Text>
    </View>
  );
}

export function Progreso({ n, total = 6 }: { n: number; total?: number }) {
  return (
    <View style={{ gap: 8 }}>
      <View style={{ flexDirection: 'row', gap: 6 }}>
        {Array.from({ length: total }).map((_, i) => (
          <View key={i} style={{ flex: 1, height: 6, borderRadius: 3, backgroundColor: i < n ? C.acc : C.line }} />
        ))}
      </View>
      <Text style={s.chico}>Paso {n} de {total}</Text>
    </View>
  );
}

export const Titulo = ({ children }: { children: React.ReactNode }) => (
  <Text accessibilityRole="header" style={s.h1}>{children}</Text>
);
export const Subtitulo = ({ children }: { children: React.ReactNode }) => <Text style={s.sub}>{children}</Text>;

export function Aviso({ texto, tipo = 'error' }: { texto: string; tipo?: 'error' | 'ok' | 'info' }) {
  const fondo = tipo === 'error' ? C.errSoft : tipo === 'ok' ? C.okSoft : C.white;
  const color = tipo === 'error' ? C.err : tipo === 'ok' ? C.ok : C.ink;
  return (
    <View accessibilityLiveRegion="polite" style={{ backgroundColor: fondo, borderRadius: 12, padding: 12, borderWidth: tipo === 'info' ? 1.5 : 0, borderColor: C.border }}>
      <Text style={{ color, fontSize: 16, lineHeight: 22, fontWeight: '600' }}>{texto}</Text>
    </View>
  );
}

export function Boton({ texto, onPress, habilitado = true, cargando = false, secundario = false, contorno = false, compacto = false }: {
  texto: string; onPress: () => void; habilitado?: boolean; cargando?: boolean; secundario?: boolean;
  /** Botón de segundo nivel: borde fino, sin subrayado. */
  contorno?: boolean;
  /** Más bajo y con letra más chica, para acciones dentro de una tarjeta. */
  compacto?: boolean;
}) {
  const activo = habilitado && !cargando;
  const fondo = contorno ? C.white : secundario ? 'transparent' : activo ? C.acc : C.disabledBg;
  const color = contorno ? (activo ? C.ink : C.muted) : secundario ? C.muted : activo ? C.white : C.disabledTxt;
  return (
    <Pressable
      onPress={activo ? onPress : undefined}
      accessibilityRole="button"
      accessibilityState={{ disabled: !activo, busy: cargando }}
      style={({ pressed, hovered }: { pressed: boolean; hovered?: boolean }) => [
        s.boton,
        compacto && { minHeight: 46, borderRadius: 12, paddingHorizontal: 10 },
        { backgroundColor: fondo },
        contorno && { borderWidth: 1.5, borderColor: hovered ? C.border : C.line },
        !contorno && !secundario && activo && hovered ? { backgroundColor: C.accTxt } : null,
        pressed && activo ? { opacity: 0.85 } : null,
      ]}
    >
      {cargando ? <ActivityIndicator color={color} /> : (
        <Text style={{ color, textAlign: 'center', fontSize: compacto ? 16 : 18, fontWeight: '700', textDecorationLine: secundario && !contorno ? 'underline' : 'none' }}>{texto}</Text>
      )}
    </Pressable>
  );
}

/** Pie de los pasos del registro: "Continuar" y, si hay un paso anterior, "Volver". */
export function PieRegistro({ texto = 'Continuar', habilitado = true, cargando = false, onSeguir, onVolver }: { texto?: string; habilitado?: boolean; cargando?: boolean; onSeguir: () => void; onVolver?: () => void }) {
  return (
    <>
      <Boton texto={texto} habilitado={habilitado} cargando={cargando} onPress={onSeguir} />
      {onVolver ? <Boton texto="Volver" secundario onPress={onVolver} /> : null}
    </>
  );
}

export function Campo({ etiqueta, ayuda, prefijo, ...resto }: { etiqueta: string; ayuda?: string; prefijo?: string } & TextInputProps) {
  const [foco, setFoco] = useState(false);
  return (
    <View style={{ gap: 6, flex: 1, minWidth: 0 }}>
      <Text style={s.etiqueta}>{etiqueta}</Text>
      <View style={{ flexDirection: 'row', gap: 8, minWidth: 0 }}>
        {prefijo ? (
          <View style={s.prefijo}><Text style={{ fontSize: 17, fontWeight: '700', color: C.ink }}>{prefijo}</Text></View>
        ) : null}
        <TextInput
          accessibilityLabel={etiqueta}
          placeholderTextColor={C.placeholder}
          style={[s.input, { minWidth: 0, flexShrink: 1 }, foco && s.enFoco]}
          onFocus={() => setFoco(true)}
          onBlur={(e) => { setFoco(false); resto.onBlur?.(e); }}
          {...resto}
        />
      </View>
      {ayuda ? <Text style={s.chico}>{ayuda}</Text> : null}
    </View>
  );
}

export function Selector({ etiqueta, valor, opciones, onChange, placeholder, deshabilitado }: {
  etiqueta: string; valor: string | null; opciones: { clave: string; texto: string }[];
  onChange: (clave: string) => void; placeholder: string; deshabilitado?: boolean;
}) {
  const [abierto, setAbierto] = useState(false);
  const actual = opciones.find((o) => o.clave === valor);
  return (
    <View style={{ gap: 6 }}>
      <Text style={s.etiqueta}>{etiqueta}</Text>
      <Pressable
        onPress={() => !deshabilitado && setAbierto(true)}
        accessibilityRole="button"
        accessibilityLabel={`${etiqueta}: ${actual ? actual.texto : placeholder}`}
        accessibilityState={{ disabled: !!deshabilitado }}
        style={[s.input, { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between', opacity: deshabilitado ? 0.5 : 1 }]}
      >
        <Text style={{ fontSize: 17, color: actual ? C.ink : C.placeholder, flex: 1 }}>{actual ? actual.texto : placeholder}</Text>
        <Icono nombre="abajo" color={C.ink} tam={22} />
      </Pressable>
      <Modal visible={abierto} transparent animationType="fade" onRequestClose={() => setAbierto(false)}>
        <Pressable onPress={() => setAbierto(false)} accessibilityLabel="Cerrar" style={{ flex: 1, backgroundColor: 'rgba(31,27,22,0.45)', alignItems: 'center', justifyContent: 'center', padding: 16 }}>
          <Pressable onPress={() => {}} style={{ width: '100%', maxWidth: 480, maxHeight: '85%', backgroundColor: C.bg, borderRadius: 20, padding: 20, gap: 12 }}>
            <Text style={s.h1}>{etiqueta}</Text>
            <FlatList
              data={opciones}
              keyExtractor={(o) => o.clave}
              renderItem={({ item }) => (
                <Pressable
                  onPress={() => { onChange(item.clave); setAbierto(false); }}
                  accessibilityRole="button"
                  style={[s.fila, item.clave === valor && { backgroundColor: C.soft, borderColor: C.acc }]}
                >
                  <Text style={{ fontSize: 18, color: item.clave === valor ? C.accTxt : C.ink, fontWeight: item.clave === valor ? '700' : '500' }}>{item.texto}</Text>
                </Pressable>
              )}
            />
            <Boton texto="Cerrar" secundario onPress={() => setAbierto(false)} />
          </Pressable>
        </Pressable>
      </Modal>
    </View>
  );
}

export function Casilla({ marcada, onCambio, texto, compacta }: { marcada: boolean; onCambio: (v: boolean) => void; texto: string; compacta?: boolean }) {
  const lado = compacta ? 20 : 28;
  return (
    <Pressable onPress={() => onCambio(!marcada)} accessibilityRole="checkbox" accessibilityState={{ checked: marcada }} style={{ flexDirection: 'row', gap: compacta ? 8 : 12, alignItems: 'flex-start' }}>
      <View style={{ width: lado, height: lado, borderRadius: compacta ? 5 : 7, borderWidth: 2, borderColor: marcada ? C.acc : C.border, backgroundColor: marcada ? C.acc : C.white, alignItems: 'center', justifyContent: 'center' }}>
        {marcada ? <Icono nombre="check" color={C.white} tam={compacta ? 13 : 18} grosor={3} /> : null}
      </View>
      <Text style={{ flex: 1, fontSize: compacta ? 13 : 15, lineHeight: compacta ? 18 : 21, color: C.ink }}>{texto}</Text>
    </Pressable>
  );
}

/** Mensaje legible a partir de un error de Supabase. */
export function textoError(e: { message?: string } | null | undefined): string {
  const m = e?.message ?? 'Algo salió mal';
  if (/Failed to fetch|Network request failed/i.test(m)) return 'No pudimos conectarnos. Revisá tu internet y probá de nuevo.';
  return m;
}

export const s = StyleSheet.create({
  safe: { flex: 1, backgroundColor: C.bg },
  cont: { padding: 22, gap: 16, flexGrow: 1 },
  pie: { paddingHorizontal: 22, paddingTop: 10, paddingBottom: 14, gap: 4, backgroundColor: C.bg, borderTopWidth: 1, borderTopColor: C.line },
  h1: { fontFamily: FUENTE.titulo, fontSize: 28, lineHeight: 34, fontWeight: '700', color: C.ink },
  sub: { fontSize: 17, lineHeight: 25, color: C.muted },
  chico: { fontSize: 14, lineHeight: 20, color: C.muted },
  etiqueta: { fontSize: 15, fontWeight: '600', color: C.ink },
  enFoco: { borderColor: C.acc, borderWidth: 2 },
  input: { flex: 1, minHeight: 52, borderWidth: 1.5, borderColor: C.border, borderRadius: 12, backgroundColor: C.white, paddingHorizontal: 14, fontSize: 17, color: C.ink },
  prefijo: { minHeight: 52, borderWidth: 1.5, borderColor: C.border, borderRadius: 12, backgroundColor: C.hundido, paddingHorizontal: 12, alignItems: 'center', justifyContent: 'center' },
  boton: { minHeight: 56, borderRadius: 14, alignItems: 'center', justifyContent: 'center', paddingHorizontal: 16 },
  fila: { minHeight: 56, justifyContent: 'center', paddingHorizontal: 16, borderRadius: 12, borderWidth: 1.5, borderColor: C.line, marginBottom: 8, backgroundColor: C.white },
  salir: { alignSelf: 'flex-end', minHeight: 44, justifyContent: 'center' },
  salirCab: { minHeight: 44, justifyContent: 'center' },
  salirTxt: { fontSize: 16, color: C.muted, textDecorationLine: 'underline' },
});

export function CampoTexto({ etiqueta, ayuda, obligatorio, multilinea, ...resto }: {
  etiqueta: string; ayuda?: string; obligatorio?: boolean; multilinea?: boolean;
  value: string; onChangeText: (t: string) => void; placeholder?: string; maxLength?: number; keyboardType?: 'numeric' | 'decimal-pad';
}) {
  const [foco, setFoco] = useState(false);
  return (
    <View style={{ gap: 6, minWidth: 0 }}>
      <Text style={s.etiqueta}>{etiqueta}{obligatorio ? ' *' : ''}</Text>
      <TextInput
        accessibilityLabel={etiqueta}
        placeholderTextColor={C.placeholder}
        multiline={multilinea}
        numberOfLines={multilinea ? 4 : 1}
        style={[s.input, { minWidth: 0, flex: 0 }, multilinea ? { minHeight: 110, paddingTop: 14, textAlignVertical: 'top' } : null, foco && s.enFoco]}
        onFocus={() => setFoco(true)}
        onBlur={() => setFoco(false)}
        {...resto}
      />
      {ayuda ? <Text style={s.chico}>{ayuda}</Text> : null}
    </View>
  );
}

export function Seccion({ titulo, ayuda, children, elevada }: { titulo: string; ayuda?: string; children: React.ReactNode; elevada?: boolean }) {
  return (
    <View style={{ zIndex: elevada ? 10 : 0, backgroundColor: C.white, borderWidth: 1, borderColor: C.line, borderRadius: 18, padding: 22, gap: 16, shadowColor: C.sombra, shadowOffset: { width: 0, height: 2 }, shadowOpacity: 0.06, shadowRadius: 10, elevation: 2 }}>
      <View style={{ gap: 2 }}>
        <Text accessibilityRole="header" style={{ fontFamily: FUENTE.titulo, fontSize: 19, fontWeight: '700', color: C.ink }}>{titulo}</Text>
        {ayuda ? <Text style={{ fontSize: 15, lineHeight: 21, color: C.muted }}>{ayuda}</Text> : null}
      </View>
      {children}
    </View>
  );
}
