// Bar widths for the Reports charts: each value as a percent of the largest in its group.
// A value above zero never draws thinner than 4% so it stays visible next to a big one.
export function barShare(values: number[]): number[] {
  const max = Math.max(0, ...values);
  if (max <= 0) return values.map(() => 0);
  return values.map((v) => (v <= 0 ? 0 : Math.max(4, Math.round((v / max) * 100))));
}
