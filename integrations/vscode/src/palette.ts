/**
 * Space Command's palette, light and dark (App/Sources/Palette.swift; the
 * help pages' tools/help-template.html copies the same values). Change it
 * with them.
 */
export const PALETTE = {
  light: { dim: "#7a6b5c", faint: "#b3a594", overlay: "#ebe3d8", terracotta: "#d63a31", clay: "#b04e2b", amber: "#b57609", sage: "#0d7895", leaf: "#5f9a12", oak: "#3d7a3f" },
  dark: { dim: "#a8927c", faint: "#6f6255", overlay: "#3c3731", terracotta: "#ff645a", clay: "#d0633d", amber: "#f5ae2e", sage: "#1398b9", leaf: "#98e036", oak: "#509552" },
};

export type Tone = keyof typeof PALETTE.light;

/** A role's colour at 14%, the tint behind its chip (TagChip.tinted). */
export function tint(hex: string): string {
  return `${hex}24`;
}
