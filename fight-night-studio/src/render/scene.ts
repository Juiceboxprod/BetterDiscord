import type { Box } from './geometry';

export type Role = 'bg' | 'decor' | 'photoA' | 'photoB' | 'nameA' | 'nameB' | 'vs' | 'meta' | 'headline' | 'logo';

export interface FontSpec { family: string; weight: number; style?: 'italic' | 'normal' }

interface Base { id: string; role: Role; label: string }
export interface TextLayer extends Base {
  kind: 'text';
  box: Box;
  text: string;
  font: FontSpec;
  maxSize: number;
  /** Below this size (px) a legibility warning is raised. */
  minSize: number;
  color: string;
  align: 'left' | 'center' | 'right';
  maxLines?: number;
  tracking?: number; // em
  metal?: boolean;
  outline?: number; // stroke-only, px
  /** Solid block behind the text, sized to it. */
  plate?: { color: string; rough?: boolean; tilt?: number };
  shadow?: boolean;
}
export interface PhotoLayer extends Base {
  kind: 'photo';
  box: Box;
  assetId?: string;
  fadeBottom: number;
  fadeLeft?: number;
  fadeRight?: number;
  opacity?: number;
}
export interface LogoLayer extends Base { kind: 'logo'; box: Box; align: 'left' | 'center' | 'right' }
export interface ShapeLayer extends Base {
  kind: 'shape';
  background?: boolean; // omitted from transparent exports
  draw: (ctx: CanvasRenderingContext2D) => void;
}
export type Layer = TextLayer | PhotoLayer | LogoLayer | ShapeLayer;
export interface Warning { level: 'warn' | 'info'; layerId?: string; message: string }
export interface Hit { id: string; label: string; kind: Layer['kind']; role: Role; box: Box }
