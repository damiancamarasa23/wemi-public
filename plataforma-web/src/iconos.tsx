import React from 'react';
import Svg, { Circle, Path, Rect } from 'react-native-svg';

type Forma =
  | { t: 'c'; cx: number; cy: number; r: number }
  | { t: 'p'; d: string }
  | { t: 'r'; x: number; y: number; w: number; h: number; rx: number };

const c = (cx: number, cy: number, r: number): Forma => ({ t: 'c', cx, cy, r });
const p = (d: string): Forma => ({ t: 'p', d });

const FORMAS: Record<string, Forma[]> = {
  multitudinario: [c(6, 9, 2.2), c(12, 7, 2.2), c(18, 9, 2.2), p('M2.5 19c0-2.5 1.5-4 3.5-4s3.5 1.5 3.5 4M8.5 18c0-2.8 1.5-4.5 3.5-4.5s3.5 1.7 3.5 4.5M14.5 19c0-2.5 1.5-4 3.5-4s3.5 1.5 3.5 4')],
  intimo: [c(8.5, 8, 2.8), c(15.5, 8, 2.8), p('M3.5 20c0-3.5 2.2-5.5 5-5.5s5 2 5 5.5M11 20c0-3.5 2.2-5.5 4.5-5.5s5 2 5 5.5')],
  animado: [p('M13 3L5 13.5h6L10 21l8-10.5h-6z')],
  tranquilo: [p('M5 19c0-8 5-13 14-14 0 9-5 14-13 14z'), p('M5 19l8-8')],
  formal: [{ t: 'r', x: 4, y: 8, w: 16, h: 11, rx: 2 }, p('M9 8V6h6v2')],
  informal: [c(12, 12, 8.5), p('M8.5 14c1 1.6 2.2 2.3 3.5 2.3s2.5-.7 3.5-2.3'), p('M9 10v.5M15 10v.5')],
  aire_libre: [p('M12 3l6 8h-3.5l4 6H5.5l4-6H6z'), p('M12 17v4')],
  bajo_techo: [p('M4 11l8-7 8 7'), p('M6 10v10h12V10')],
  de_dia: [c(12, 12, 4), p('M12 2.5v2.5M12 19v2.5M2.5 12H5M19 12h2.5M5.3 5.3l1.8 1.8M16.9 16.9l1.8 1.8M5.3 18.7l1.8-1.8M16.9 7.1l1.8-1.8')],
  de_noche: [p('M20 14.5A8 8 0 1 1 9.5 4a6.5 6.5 0 0 0 10.5 10.5z')],
  sentado: [p('M7 4v9h9M7 13v7M16 13v7M7 17h9')],
  en_movimiento: [p('M4 12h13'), p('M12 6l6 6-6 6')],
  check: [p('M5 12.5l4.5 4.5L19 7.5')],
  abajo: [p('M6 9l6 6 6-6')],
  arriba: [p('M6 15l6-6 6 6')],
  basura: [p('M4 7h16M10 3h4M6 7l1 13h10l1-13M10 11v6M14 11v6')],
  mas: [p('M12 5v14M5 12h14')],
  lupa: [c(11, 11, 6.5), p('M16 16l4.5 4.5')],
  gente: [c(9, 8.5, 3), p('M3.5 19c0-3.3 2.4-5.2 5.5-5.2s5.5 1.9 5.5 5.2'), c(17, 9.5, 2.4), p('M16.5 14.2c2.7 0 4.5 1.6 4.5 4.3')],
  invitar: [c(10, 8.5, 3.5), p('M3.5 19.5c0-3.6 2.8-5.5 6.5-5.5s6.5 1.9 6.5 5.5'), p('M19 5v6M16 8h6')],
  calendario: [{ t: 'r', x: 4, y: 5.5, w: 16, h: 14, rx: 2 }, p('M4 10h16M9 3.5v4M15 3.5v4')],
  volver: [p('M15 5l-7 7 7 7')],
  // Categorías (misma clave que el catálogo de intereses)
  gastronomia: [p('M6 3v6a2 2 0 0 0 4 0V3M8 3v18'), p('M17 21V3c-2.5 1.5-3.5 4-3.5 7.5H17')],
  vino_cata: [p('M8 3h8l-.6 6.5a3.4 3.4 0 0 1-6.8 0z'), p('M12 13v8M8.5 21h7')],
  cafe_charla: [p('M5 9h11v5a4 4 0 0 1-4 4H9a4 4 0 0 1-4-4z'), p('M16 10h1.5a2.5 2.5 0 0 1 0 5H16'), p('M8 3.5v2M12 3.5v2')],
  musica_vivo: [c(7.5, 18, 2.5), c(17, 16, 2.5), p('M10 18V6l9.5-2v12')],
  bailar: [c(12, 13, 7), p('M12 3v3M5 13h14'), p('M7.5 8.5c3 2.5 6 2.5 9 0M7.5 17.5c3-2.5 6-2.5 9 0'), p('M12 6c-2 2.5-2 10.5 0 14M12 6c2 2.5 2 10.5 0 14')],
  cine: [{ t: 'r', x: 3.5, y: 6, w: 17, h: 13, rx: 2 }, p('M3.5 10.5h17M8 6v4.5M12.5 6v4.5M17 6v4.5')],
  teatro: [p('M4.5 5h15v7a7.5 7.5 0 0 1-15 0z'), p('M8.5 10v.5M15.5 10v.5'), p('M8.5 14.5c1 1.4 2.2 2 3.5 2s2.5-.6 3.5-2')],
  lectura: [p('M12 6.5C10 5 7 4.5 3.5 5v13c3.5-.5 6.5 0 8.5 1.5 2-1.5 5-2 8.5-1.5V5C17 4.5 14 5 12 6.5z'), p('M12 6.5v13')],
  museos_arte: [p('M3.5 9L12 4l8.5 5z'), p('M6 10.5v7M10 10.5v7M14 10.5v7M18 10.5v7M3.5 20h17')],
  fotografia: [{ t: 'r', x: 3, y: 7.5, w: 18, h: 12, rx: 2.5 }, c(12, 13.5, 3.5), p('M8.5 7.5l1.2-2.5h4.6l1.2 2.5')],
  senderismo: [p('M2.5 19l6.5-11 4 6.5 2.5-3.5 6 8z')],
  caminatas: [p('M12 21s-6.5-5.8-6.5-11a6.5 6.5 0 0 1 13 0c0 5.2-6.5 11-6.5 11z'), c(12, 10, 2.3)],
  viajes: [{ t: 'r', x: 4, y: 8, w: 16, h: 12, rx: 2 }, p('M9 8V5.5h6V8M4 13h16')],
  actividad_suave: [p('M3 12h4l2.5-6 4 12 2.5-6H21')],
  jardineria: [p('M12 21v-9'), p('M12 12c0-4 2.5-6 6.5-6 0 4-2.5 6-6.5 6z'), p('M12 15c0-3-2-4.5-5.5-4.5 0 3 2 4.5 5.5 4.5z'), p('M8 21h8')],
  juegos_mesa: [{ t: 'r', x: 4, y: 4, w: 16, h: 16, rx: 3 }, c(8.5, 8.5, 0.9), c(15.5, 8.5, 0.9), c(12, 12, 0.9), c(8.5, 15.5, 0.9), c(15.5, 15.5, 0.9)],
  talleres: [p('M4 20l1-4.5L16.5 4a2 2 0 0 1 3 3L8 18.5z'), p('M14.5 6l3.5 3.5')],
  cursos_charlas: [p('M4 5.5h16v10H12l-4.5 4v-4H4z')],
  voluntariado: [p('M12 20s-7.5-4.6-7.5-10.2A4.3 4.3 0 0 1 12 7.2a4.3 4.3 0 0 1 7.5 2.6C19.5 15.4 12 20 12 20z')],
  juntada_amigos: [p('M4 20l4.5-11.5 7 7z'), p('M13.5 4.5v2M17.5 7.5l1.7-1M18.5 12h2')],
  // Cosas a saber
  movilidad_reducida: [c(10, 4.5, 1.8), p('M10 8v6h5l3 5'), p('M10 11h5'), p('M7.5 13a5 5 0 1 0 6 7.5')],
  kids_friendly: [p('M10 3h4v2h-4z'), p('M9 5h6l1 3v11a2 2 0 0 1-2 2h-4a2 2 0 0 1-2-2V8z'), p('M8 12h8M8 16h8')],
  pets_friendly: [c(6.5, 11, 1.8), c(10, 6.8, 1.8), c(14.5, 6.8, 1.8), c(18, 11, 1.8), p('M12 12c-3 0-5.5 3-5.5 5.2 0 1.8 1.5 2.3 3 2 1-.2 1.7-.5 2.5-.5s1.5.3 2.5.5c1.5.3 3-.2 3-2C17.5 15 15 12 12 12z')],
  lugar: [p('M12 21s-6.5-5.6-6.5-11a6.5 6.5 0 0 1 13 0c0 5.4-6.5 11-6.5 11z'), c(12, 10, 2.3)],
  precio: [p('M3.5 12.2V4.5h7.7l9.3 9.3-7.7 7.7z'), c(8, 8.5, 1.1)],
  reloj: [c(12, 12, 8.5), p('M12 7v5l3.5 2')],
  estrella: [p('M12 3.5l2.7 5.6 6.1.8-4.5 4.2 1.1 6-5.4-3-5.4 3 1.1-6L3.2 9.9l6.1-.8z')],
};

type Props = { nombre: string; tam?: number; color: string; grosor?: number; relleno?: boolean };

export function Icono({ nombre, tam = 24, color, grosor = 2, relleno = false }: Props) {
  const formas = FORMAS[nombre] ?? [];
  return (
    <Svg width={tam} height={tam} viewBox="0 0 24 24" fill={relleno ? color : 'none'} stroke={color} strokeWidth={grosor} strokeLinecap="round" strokeLinejoin="round">
      {formas.map((f, i) =>
        f.t === 'c' ? <Circle key={i} cx={f.cx} cy={f.cy} r={f.r} /> :
        f.t === 'r' ? <Rect key={i} x={f.x} y={f.y} width={f.w} height={f.h} rx={f.rx} /> :
        <Path key={i} d={f.d} />,
      )}
    </Svg>
  );
}
