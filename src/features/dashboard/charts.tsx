import { useId, useState, type ReactNode } from "react";
import { Button } from "@/components/ui/button";
import { Panel, Skeleton } from "@/components/ui/surfaces";
import { cn } from "@/lib/utils";
import { MONTH_LONG, MONTH_SHORT } from "./months";

/*
 * Dashboard chart primitives. Plain HTML and SVG, tokens only (no raw hex).
 * Palette: the accent for the selected year, a neutral grey for the year before.
 * No dual axes. Every chart has a table alternative and a screen-reader summary.
 */

export interface ChartTable {
  headers: string[];
  rows: (string | number)[][];
}

export function ChartPanel({
  title,
  description,
  summary,
  table,
  loading = false,
  empty = false,
  emptyText,
  children,
  className,
}: {
  title: string;
  description?: string;
  /** Plain-language summary for screen readers, read before the chart. */
  summary: string;
  table: ChartTable;
  loading?: boolean;
  empty?: boolean;
  emptyText: string;
  children: ReactNode;
  className?: string;
}) {
  const [asTable, setAsTable] = useState(false);
  const summaryId = useId();
  return (
    <Panel
      title={title}
      description={description}
      className={className}
      actions={
        !loading && !empty ? (
          <Button
            size="sm"
            variant="secondary"
            aria-pressed={asTable}
            onClick={() => setAsTable((v) => !v)}
          >
            {asTable ? "Show chart" : "Show as table"}
          </Button>
        ) : null
      }
    >
      <p id={summaryId} className="sr-only">
        {summary}
      </p>
      {loading ? (
        <div
          className="space-y-2"
          aria-busy="true"
          aria-label={`Loading ${title}`}
        >
          <Skeleton className="h-4 w-2/3" />
          <Skeleton className="h-4 w-1/2" />
          <Skeleton className="h-4 w-5/6" />
          <Skeleton className="h-4 w-3/5" />
        </div>
      ) : empty ? (
        <p className="py-6 text-sm text-ink-muted">{emptyText}</p>
      ) : asTable ? (
        <div className="overflow-x-auto">
          <table
            className="w-full border-collapse text-sm tabular-nums"
            aria-describedby={summaryId}
          >
            <thead>
              <tr className="border-b border-line bg-panel text-left text-ink-muted">
                {table.headers.map((h, i) => (
                  <th
                    key={h}
                    scope="col"
                    className={cn(
                      "px-2 py-2 font-medium",
                      i > 0 && "text-right",
                    )}
                  >
                    {h}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody>
              {table.rows.map((row, ri) => (
                <tr key={ri} className="border-b border-line-subtle">
                  {row.map((cell, ci) => (
                    <td
                      key={ci}
                      className={cn("px-2 py-2", ci > 0 && "text-right")}
                    >
                      {cell}
                    </td>
                  ))}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      ) : (
        <div aria-describedby={summaryId}>{children}</div>
      )}
    </Panel>
  );
}

export interface BarItem {
  label: string;
  value: number;
  display: string;
  sub?: string;
  /** Part of value drawn over the same bar in yellow, for example how many of the referrals are booked. */
  part?: number;
}

/**
 * Horizontal bars. One bar per item: the accent bar is the whole, and with `part` a yellow bar over the same bar shows how much
 * of it is booked. `keys` names the two colours in a key above the bars.
 */
export function BarList({
  items,
  ariaLabel,
  keys,
}: {
  items: BarItem[];
  ariaLabel: string;
  keys?: { whole: string; part: string };
}) {
  const max = Math.max(1, ...items.map((i) => i.value));
  return (
    <>
      {keys ? (
        <ul
          className="mb-3 flex flex-wrap items-center gap-x-4 gap-y-1 text-sm text-ink-muted"
          aria-label="Key"
        >
          <li className="flex items-center gap-1.5">
            <span
              className="size-3 rounded-[3px] bg-accent"
              aria-hidden="true"
            />
            {keys.whole}
          </li>
          <li className="flex items-center gap-1.5">
            <span
              className="size-3 rounded-[3px]"
              style={{ background: "var(--color-yellow)" }}
              aria-hidden="true"
            />
            {keys.part}
          </li>
        </ul>
      ) : null}
      <ul className="space-y-3" aria-label={ariaLabel}>
        {items.map((item) => (
          <li
            key={item.label}
            className="grid grid-cols-[minmax(0,9rem)_1fr_auto] items-center gap-3 sm:grid-cols-[minmax(0,12rem)_1fr_auto]"
          >
            <div className="min-w-0">
              <p className="truncate text-sm text-ink">{item.label}</p>
              {item.sub ? (
                <p className="text-xs text-ink-muted tabular-nums">
                  {item.sub}
                </p>
              ) : null}
            </div>
            <div
              className="h-2 overflow-hidden rounded-pill bg-line-subtle"
              aria-hidden="true"
            >
              <div
                className="relative h-full rounded-pill bg-accent"
                style={{ width: `${(item.value / max) * 100}%` }}
              >
                {item.part ? (
                  <div
                    className="absolute inset-y-0 left-0 rounded-pill"
                    style={{
                      width: `${Math.min(100, (item.part / item.value) * 100)}%`,
                      background: "var(--color-yellow)",
                    }}
                  />
                ) : null}
              </div>
            </div>
            <span className="min-w-[3.5rem] text-right text-sm font-medium tabular-nums text-ink">
              {item.display}
            </span>
          </li>
        ))}
      </ul>
    </>
  );
}

/* ---------- Vertical bars by month ---------- */

export interface MonthSeries {
  label: string;
  /** Twelve values, January first. Null draws no bar. */
  values: (number | null)[];
  tone: "accent" | "muted";
}

/** A round axis maximum with four equal steps: 1, 2 or 5 times a power of ten per step. */
function niceMax(value: number, floor: number): number {
  const target = Math.max(value, floor) / 4;
  const pow = 10 ** Math.floor(Math.log10(target));
  const step =
    [1, 2, 5, 10].map((m) => m * pow).find((x) => x >= target) ?? pow * 10;
  return step * 4;
}

/**
 * Twelve months of grouped vertical bars, the selected year first. Hover or focus a month for its tooltip. With onSelect,
 * each month is a button: select it to pick that month, select it again to clear.
 */
export function MonthBars({
  series,
  ariaLabel,
  format,
  axisMax,
  tooltip,
  selected,
  onSelect,
}: {
  series: MonthSeries[];
  ariaLabel: string;
  /** Axis and value text, for example a count or a percentage. */
  format: (value: number) => string;
  /** Smallest axis maximum. Counts get a round maximum above this; percentages pass 100 to fix the axis. */
  axisMax: { min: number; fixed?: boolean };
  /** Tooltip body for a month, 0 for January. */
  tooltip: (monthIndex: number) => ReactNode;
  selected?: number | null;
  onSelect?: (monthIndex: number | null) => void;
}) {
  const peak = Math.max(
    0,
    ...series.flatMap((s) => s.values.map((v) => v ?? 0)),
  );
  const max = axisMax.fixed ? axisMax.min : niceMax(peak, axisMax.min);
  const ticks = [4, 3, 2, 1, 0].map((n) => (max * n) / 4);
  const toneClass = { accent: "bg-accent", muted: "bg-ink-subtle" } as const;

  return (
    <div role="group" aria-label={ariaLabel} className="flex gap-2 pt-4">
      <div
        className="flex h-56 shrink-0 flex-col justify-between text-right text-xs tabular-nums text-ink-muted"
        aria-hidden="true"
      >
        {ticks.map((t) => (
          <span key={t} className="leading-none">
            {format(t)}
          </span>
        ))}
      </div>
      <div className="min-w-0 flex-1">
        <div className="relative h-56">
          <div
            className="pointer-events-none absolute inset-0 flex flex-col justify-between"
            aria-hidden="true"
          >
            {ticks.map((t, i) => (
              <div
                key={t}
                className={cn(
                  "h-0 border-t",
                  i === ticks.length - 1
                    ? "border-line-strong"
                    : "border-line-subtle",
                )}
              />
            ))}
          </div>
          <div className="relative grid h-full grid-cols-12 gap-1">
            {MONTH_SHORT.map((name, mi) => {
              const isSelected = selected === mi;
              const dimmed = selected != null && !isSelected;
              const align =
                mi < 3
                  ? "left-0"
                  : mi > 8
                    ? "right-0"
                    : "left-1/2 -translate-x-1/2";
              const body = (
                <>
                  <span
                    className="flex h-full items-end justify-center gap-0.5"
                    aria-hidden="true"
                  >
                    {series.map((s) => {
                      const v = s.values[mi];
                      return (
                        <span
                          key={s.label}
                          className={cn(
                            "relative block w-full max-w-5 rounded-t-[3px]",
                            toneClass[s.tone],
                            dimmed && "opacity-40",
                          )}
                          style={{
                            height: v
                              ? `${Math.min(100, (v / max) * 100)}%`
                              : 0,
                            minHeight: v ? 2 : 0,
                          }}
                        >
                          {v ? (
                            <span className="absolute bottom-full left-1/2 mb-0.5 -translate-x-1/2 whitespace-nowrap text-[10px] leading-none tabular-nums text-ink-muted">
                              {format(v)}
                            </span>
                          ) : null}
                        </span>
                      );
                    })}
                  </span>
                  <span
                    role="tooltip"
                    className={cn(
                      "pointer-events-none absolute bottom-full z-10 mb-2 hidden w-max max-w-[16rem] rounded-control bg-ink px-2.5 py-1.5 text-left text-sm text-surface shadow-overlay group-hover:block group-focus-visible:block",
                      align,
                    )}
                  >
                    {tooltip(mi)}
                  </span>
                </>
              );
              const cls = cn(
                "group relative h-full min-w-0 rounded-control focus-visible:outline focus-visible:outline-2 focus-visible:outline-focus",
                isSelected && "bg-accent-subtle",
              );
              return onSelect ? (
                <button
                  key={name}
                  type="button"
                  aria-pressed={isSelected}
                  aria-label={`${MONTH_LONG[mi]}`}
                  onClick={() => onSelect(isSelected ? null : mi)}
                  className={cn(
                    cls,
                    "cursor-pointer hover:bg-canvas",
                    isSelected && "hover:bg-accent-subtle",
                  )}
                >
                  {body}
                </button>
              ) : (
                <div
                  key={name}
                  tabIndex={0}
                  aria-label={MONTH_LONG[mi]}
                  className={cls}
                >
                  {body}
                </div>
              );
            })}
          </div>
        </div>
        <div
          className="mt-1 grid grid-cols-12 gap-1 text-center text-xs text-ink-muted"
          aria-hidden="true"
        >
          {MONTH_SHORT.map((name, mi) => (
            <span
              key={name}
              className={cn(selected === mi && "font-semibold text-ink")}
            >
              {name}
            </span>
          ))}
        </div>
        <ul
          className="mt-3 flex flex-wrap items-center gap-x-4 gap-y-1 text-sm text-ink-muted"
          aria-label="Key"
        >
          {series.map((s) => (
            <li key={s.label} className="flex items-center gap-1.5">
              <span
                className={cn("size-3 rounded-[3px]", toneClass[s.tone])}
                aria-hidden="true"
              />
              {s.label}
            </li>
          ))}
        </ul>
      </div>
    </div>
  );
}

/* ---------- Pie ---------- */

export interface PieSlice {
  key: string;
  label: string;
  value: number;
  /** A CSS colour, normally a token such as var(--color-ok). */
  color: string;
}

const VIEW_W = 400;
const VIEW_H = 290;
const CX = VIEW_W / 2;
const CY = VIEW_H / 2;
const RADIUS = 112;
/** A slice with at least this share of the pie holds its numbers inside. Smaller ones use a call out line. */
const INSIDE_SHARE = 0.12;
const LABEL_GAP = 17;

const polar = (r: number, a: number) => ({
  x: CX + r * Math.sin(a),
  y: CY - r * Math.cos(a),
});

function arcPath(from: number, to: number): string {
  const a = polar(RADIUS, from);
  const b = polar(RADIUS, to);
  return `M ${CX} ${CY} L ${a.x.toFixed(2)} ${a.y.toFixed(2)} A ${RADIUS} ${RADIUS} 0 ${to - from > Math.PI ? 1 : 0} 1 ${b.x.toFixed(2)} ${b.y.toFixed(2)} Z`;
}

const fmtCount = new Intl.NumberFormat("en-AU");
const fmtShare = (v: number, total: number) =>
  `${((v / total) * 100).toFixed(1)}%`;

interface Placed {
  slice: PieSlice;
  mid: number;
  inside: boolean;
  /** Call out geometry for slices too small to hold their numbers. */
  edge: { x: number; y: number };
  elbow: { x: number; y: number };
  end: { x: number; y: number };
  right: boolean;
}

/**
 * A pie with its numbers on it: the count and share sit inside a slice that is big enough, and a call out line carries them
 * for a small one. Hover or focus a slice for a tooltip. The key below lists every status in three columns.
 */
export function StatusPie({
  slices,
  ariaLabel,
}: {
  slices: PieSlice[];
  ariaLabel: string;
}) {
  const [hover, setHover] = useState<{
    key: string;
    x: number;
    y: number;
  } | null>(null);
  const total = slices.reduce((sum, s) => sum + s.value, 0);
  const live = slices.filter((s) => s.value > 0);

  // Angles, then call out positions. Each side is spread so labels never overlap.
  let angle = 0;
  const placed: (Placed & { from: number; to: number })[] = live.map(
    (slice) => {
      const from = angle;
      angle += (slice.value / total) * Math.PI * 2;
      const mid = (from + angle) / 2;
      const right = Math.sin(mid) >= 0;
      const elbow = polar(RADIUS + 16, mid);
      return {
        slice,
        from,
        to: angle,
        mid,
        inside: live.length === 1 || slice.value / total >= INSIDE_SHARE,
        edge: polar(RADIUS, mid),
        elbow,
        end: { x: elbow.x + (right ? 14 : -14), y: elbow.y },
        right,
      };
    },
  );
  for (const side of [true, false]) {
    const group = placed
      .filter((p) => !p.inside && p.right === side)
      .sort((a, b) => a.end.y - b.end.y);
    group.forEach((p, i) => {
      const prev = group[i - 1];
      if (prev && p.end.y - prev.end.y < LABEL_GAP)
        p.end.y = prev.end.y + LABEL_GAP;
    });
    // Pushing down can run off the bottom; pull the last ones back up.
    for (let i = group.length - 1; i >= 0; i -= 1) {
      const p = group[i]!;
      const next = group[i + 1];
      const limit = next ? next.end.y - LABEL_GAP : VIEW_H - 8;
      if (p.end.y > limit) p.end.y = limit;
    }
  }

  const hovered = hover ? live.find((s) => s.key === hover.key) : undefined;
  const show = (
    key: string,
    e: { clientX: number; clientY: number; currentTarget: Element },
  ) => {
    const box = e.currentTarget.closest("[data-pie]")?.getBoundingClientRect();
    if (box) setHover({ key, x: e.clientX - box.left, y: e.clientY - box.top });
  };

  return (
    <div className="space-y-4">
      <div className="relative mx-auto w-full max-w-[28rem]" data-pie>
        <svg
          viewBox={`0 0 ${VIEW_W} ${VIEW_H}`}
          role="img"
          aria-label={ariaLabel}
          className="h-auto w-full"
        >
          {placed.length === 1 ? (
            <circle
              cx={CX}
              cy={CY}
              r={RADIUS}
              style={{ fill: placed[0]!.slice.color }}
              onMouseMove={(e) => show(placed[0]!.slice.key, e)}
              onMouseLeave={() => setHover(null)}
            />
          ) : (
            placed.map((p) => (
              <path
                key={p.slice.key}
                d={arcPath(p.from, p.to)}
                tabIndex={0}
                aria-label={`${p.slice.label}: ${p.slice.value}, ${fmtShare(p.slice.value, total)}`}
                style={{
                  fill: p.slice.color,
                  stroke: "var(--color-surface)",
                  strokeWidth: 1.5,
                  outline: "none",
                }}
                className="cursor-default focus-visible:opacity-80"
                onMouseMove={(e) => show(p.slice.key, e)}
                onMouseLeave={() => setHover(null)}
                onFocus={(e) => {
                  const r = e.currentTarget.getBoundingClientRect();
                  const box = e.currentTarget
                    .closest("[data-pie]")
                    ?.getBoundingClientRect();
                  if (box)
                    setHover({
                      key: p.slice.key,
                      x: r.left - box.left + r.width / 2,
                      y: r.top - box.top + r.height / 2,
                    });
                }}
                onBlur={() => setHover(null)}
              />
            ))
          )}
          {placed.map((p) => {
            if (p.inside) {
              const c =
                placed.length === 1
                  ? { x: CX, y: CY }
                  : polar(RADIUS * 0.62, p.mid);
              return (
                <g
                  key={`l-${p.slice.key}`}
                  className="pointer-events-none"
                  aria-hidden="true"
                >
                  <rect
                    x={c.x - 25}
                    y={c.y - 16}
                    width="50"
                    height="32"
                    rx="6"
                    style={{ fill: "var(--color-surface)", opacity: 0.94 }}
                  />
                  <text
                    x={c.x}
                    y={c.y - 2}
                    textAnchor="middle"
                    fontSize="13"
                    fontWeight="600"
                    style={{ fill: "var(--color-ink)" }}
                  >
                    {fmtCount.format(p.slice.value)}
                  </text>
                  <text
                    x={c.x}
                    y={c.y + 11}
                    textAnchor="middle"
                    fontSize="11"
                    style={{ fill: "var(--color-ink-muted)" }}
                  >
                    {fmtShare(p.slice.value, total)}
                  </text>
                </g>
              );
            }
            const gap = p.right ? 5 : -5;
            return (
              <g
                key={`l-${p.slice.key}`}
                className="pointer-events-none"
                aria-hidden="true"
              >
                <polyline
                  points={`${p.edge.x.toFixed(1)},${p.edge.y.toFixed(1)} ${p.elbow.x.toFixed(1)},${p.elbow.y.toFixed(1)} ${p.end.x.toFixed(1)},${p.end.y.toFixed(1)}`}
                  fill="none"
                  style={{ stroke: "var(--color-line-strong)", strokeWidth: 1 }}
                />
                <text
                  x={p.end.x + gap}
                  y={p.end.y + 4}
                  textAnchor={p.right ? "start" : "end"}
                  fontSize="12"
                  style={{ fill: "var(--color-ink)" }}
                >
                  <tspan fontWeight="600">
                    {fmtCount.format(p.slice.value)}
                  </tspan>
                  <tspan style={{ fill: "var(--color-ink-muted)" }}>
                    {" "}
                    {fmtShare(p.slice.value, total)}
                  </tspan>
                </text>
              </g>
            );
          })}
        </svg>
        {hover && hovered ? (
          <span
            role="tooltip"
            className="pointer-events-none absolute z-10 w-max max-w-[14rem] -translate-y-full rounded-control bg-ink px-2.5 py-1.5 text-sm text-surface shadow-overlay"
            style={{ left: Math.min(hover.x + 12, 9999), top: hover.y - 8 }}
          >
            <span className="flex items-center gap-1.5 font-medium">
              <span
                className="size-2.5 shrink-0 rounded-[3px]"
                style={{ background: hovered.color }}
                aria-hidden="true"
              />
              {hovered.label}
            </span>
            <span className="block tabular-nums">
              {fmtCount.format(hovered.value)} referrals,{" "}
              {fmtShare(hovered.value, total)}
            </span>
          </span>
        ) : null}
      </div>
      <ul
        className="grid grid-cols-2 gap-x-4 gap-y-2 text-sm sm:grid-cols-3"
        aria-label={`${ariaLabel}, key`}
      >
        {slices.map((s) => (
          <li key={s.key} className="flex items-center gap-2">
            <span
              className="size-3 shrink-0 rounded-[3px]"
              style={{ background: s.color }}
              aria-hidden="true"
            />
            <span className="min-w-0 truncate text-ink">{s.label}</span>
          </li>
        ))}
      </ul>
    </div>
  );
}
