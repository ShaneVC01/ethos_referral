import { useMemo, useState } from "react";
import { Select } from "@/components/ui/forms";
import { Button } from "@/components/ui/button";
import { PageHeader } from "@/components/ui/page-header";
import { STATUS_META } from "@/domain";
import type { DashboardOverview, ReferralStatus } from "@/domain";
import {
  ChartPanel,
  BarList,
  MonthBars,
  StatusPie,
  type PieSlice,
} from "./charts";
import { useDashboardOverview } from "./hooks";
import { MONTH_LONG } from "./months";

const count = new Intl.NumberFormat("en-AU");
const pct = (part: number, whole: number): number | null =>
  whole > 0 ? (part / whole) * 100 : null;
const pctText = (v: number | null): string =>
  v === null ? "n/a" : `${v.toFixed(1)}%`;

/** Status slices in the order staff think of them. Colours follow the status colours used in the lists. */
const STATUS_SLICES: { status: ReferralStatus; color: string }[] = [
  { status: "new", color: "var(--color-info)" },
  { status: "contacting", color: "var(--color-accent)" },
  { status: "to_call_us", color: "var(--color-ok)" },
  { status: "booked", color: "var(--color-yellow)" },
  { status: "declined", color: "var(--color-neutral)" },
  { status: "unsuccessful", color: "var(--color-line-strong)" },
  { status: "do_not_contact", color: "var(--color-brown)" },
];

/**
 * One year at a time. The page holds the chosen year and the chosen month. Every number is counted by the server
 * (api.dashboard_overview): the page never downloads or counts referral rows.
 */
export function DashboardPage() {
  const [year, setYear] = useState<number | undefined>(undefined);
  const [month, setMonth] = useState<number | null>(null);
  const query = useDashboardOverview(year);
  const m = query.data;

  const changeYear = (next: number) => {
    setYear(next);
    setMonth(null);
  };

  return (
    <>
      {/* Stays under the top bar while the charts scroll, so the year can be changed from anywhere on the page. */}
      <div className="sticky top-14 z-20 -mx-4 border-b border-line-subtle bg-canvas px-4 pb-3 pt-2 md:-mx-6 md:px-6">
        <PageHeader
          className="pb-0"
          title="Dashboard"
          description="Referrals received each month, what became of them and how many booked."
          actions={
            <Select
              aria-label="Year"
              value={m?.year ?? ""}
              onChange={(e) => changeYear(Number(e.target.value))}
              disabled={!m}
              className="w-28"
            >
              {(m?.years ?? []).map((y) => (
                <option key={y} value={y}>
                  {y}
                </option>
              ))}
            </Select>
          }
        />
      </div>

      {query.isError && !m ? (
        <p
          role="alert"
          className="mb-6 rounded-panel border border-line bg-surface p-4 text-sm text-ink"
        >
          The dashboard could not be loaded. Refresh the page to try again.
        </p>
      ) : null}

      <Charts
        m={m}
        month={month}
        onMonth={setMonth}
        loading={!m && !query.isError}
      />
    </>
  );
}

function Charts({
  m,
  month,
  onMonth,
  loading,
}: {
  m: DashboardOverview | undefined;
  month: number | null;
  onMonth: (v: number | null) => void;
  loading: boolean;
}) {
  const cur = m?.year ?? 0;
  const prev = m?.previousYear ?? 0;
  const months = useMemo(() => m?.months ?? [], [m]);
  const noneAtAll =
    !!m && months.every((x) => x.received === 0 && x.previousReceived === 0);

  const slices: PieSlice[] = useMemo(() => {
    const counts = new Map<string, number>();
    for (const row of m?.statusByMonth ?? []) {
      if (month === null || row.month === month + 1)
        counts.set(row.status, (counts.get(row.status) ?? 0) + row.count);
    }
    return STATUS_SLICES.map(({ status, color }) => ({
      key: status,
      label: STATUS_META[status].label,
      value: counts.get(status) ?? 0,
      color,
    }));
  }, [m, month]);
  const pieTotal = slices.reduce((sum, s) => sum + s.value, 0);
  const pieScope =
    month === null ? `All of ${cur}` : `${MONTH_LONG[month]} ${cur}`;

  const rate = (booked: number, received: number) => pct(booked, received);
  const split = (rows: { label: string; received: number; booked: number }[]) =>
    rows.map((r) => ({
      label: r.label,
      value: r.received,
      part: r.booked,
      display: count.format(r.received),
      sub: `${count.format(r.booked)} booked, ${pctText(rate(r.booked, r.received))}`,
    }));
  const barKeys = { whole: "Referrals received", part: "Booked" };
  const splitTable = (
    rows: { label: string; received: number; booked: number }[],
  ) =>
    rows.map((r) => [
      r.label,
      r.received,
      r.booked,
      pctText(rate(r.booked, r.received)),
    ]);

  const total = months.reduce((s, x) => s + x.received, 0);
  const totalPrev = months.reduce((s, x) => s + x.previousReceived, 0);
  const booked = months.reduce((s, x) => s + x.booked, 0);
  const bookedPrev = months.reduce((s, x) => s + x.previousBooked, 0);

  return (
    <div className="space-y-4">
      <div className="grid gap-4 xl:grid-cols-[minmax(0,3fr)_minmax(0,2fr)]">
        <ChartPanel
          title="Referrals per month"
          description={`${cur} compared with ${prev}. Select a month to see only its statuses.`}
          summary={`Referrals received per month. ${cur}: ${count.format(total)}. ${prev}: ${count.format(totalPrev)}.`}
          table={{
            headers: ["Month", String(cur), String(prev)],
            rows: months.map((x, i) => [
              MONTH_LONG[i]!,
              x.received,
              x.previousReceived,
            ]),
          }}
          loading={loading}
          empty={noneAtAll}
          emptyText="No referrals received in either year."
        >
          <MonthBars
            ariaLabel={`Referrals received per month, ${cur} and ${prev}`}
            series={[
              {
                label: String(cur),
                values: months.map((x) => x.received),
                tone: "accent",
              },
              {
                label: String(prev),
                values: months.map((x) => x.previousReceived),
                tone: "muted",
              },
            ]}
            format={(v) => count.format(v)}
            axisMax={{ min: 4 }}
            selected={month}
            onSelect={onMonth}
            tooltip={(i) => (
              <>
                <span className="block font-medium">{MONTH_LONG[i]}</span>
                <span className="block tabular-nums">
                  {cur}: {count.format(months[i]?.received ?? 0)} referrals
                </span>
                <span className="block tabular-nums">
                  {prev}: {count.format(months[i]?.previousReceived ?? 0)}{" "}
                  referrals
                </span>
              </>
            )}
          />
        </ChartPanel>

        <ChartPanel
          title="Referrals by status"
          description={pieScope}
          summary={`${pieScope}: ${count.format(pieTotal)} referrals. ${
            slices
              .filter((s) => s.value > 0)
              .map((s) => `${s.label} ${s.value}`)
              .join(", ") || "none"
          }.`}
          table={{
            headers: ["Status", "Referrals"],
            rows: slices.map((s) => [s.label, s.value]),
          }}
          loading={loading}
          empty={!loading && pieTotal === 0 && month === null}
          emptyText={`No referrals received in ${cur}.`}
        >
          <div className="space-y-3">
            {month !== null ? (
              <div className="flex items-center justify-between gap-2 rounded-control bg-accent-subtle px-3 py-2 text-sm text-ink">
                <span>Showing {MONTH_LONG[month]} only</span>
                <Button
                  size="sm"
                  variant="secondary"
                  onClick={() => onMonth(null)}
                >
                  Clear selection
                </Button>
              </div>
            ) : null}
            <StatusPie
              slices={slices}
              ariaLabel={`Referrals by status, ${pieScope}`}
            />
          </div>
        </ChartPanel>
      </div>

      <ChartPanel
        title="Percentage booked per month"
        description={`Of the referrals received in each month, the share that are now booked. ${cur}: ${pctText(rate(booked, total))}. ${prev}: ${pctText(rate(bookedPrev, totalPrev))}.`}
        summary={`Percentage booked per month. ${cur}: ${pctText(rate(booked, total))} of ${count.format(total)}. ${prev}: ${pctText(rate(bookedPrev, totalPrev))} of ${count.format(totalPrev)}.`}
        table={{
          headers: [
            "Month",
            `${cur} received`,
            `${cur} booked`,
            `${cur} %`,
            `${prev} received`,
            `${prev} booked`,
            `${prev} %`,
          ],
          rows: months.map((x, i) => [
            MONTH_LONG[i]!,
            x.received,
            x.booked,
            pctText(rate(x.booked, x.received)),
            x.previousReceived,
            x.previousBooked,
            pctText(rate(x.previousBooked, x.previousReceived)),
          ]),
        }}
        loading={loading}
        empty={noneAtAll}
        emptyText="No referrals received in either year."
      >
        <MonthBars
          ariaLabel={`Percentage booked per month, ${cur} and ${prev}`}
          series={[
            {
              label: String(cur),
              values: months.map((x) => rate(x.booked, x.received)),
              tone: "accent",
            },
            {
              label: String(prev),
              values: months.map((x) =>
                rate(x.previousBooked, x.previousReceived),
              ),
              tone: "muted",
            },
          ]}
          format={(v) => `${Math.round(v)}%`}
          axisMax={{ min: 100, fixed: true }}
          tooltip={(i) => {
            const x = months[i];
            return (
              <>
                <span className="block font-medium">{MONTH_LONG[i]}</span>
                <span className="block tabular-nums">
                  {cur}: {count.format(x?.received ?? 0)} received,{" "}
                  {pctText(rate(x?.booked ?? 0, x?.received ?? 0))} booked
                </span>
                <span className="block tabular-nums">
                  {prev}: {count.format(x?.previousReceived ?? 0)} received,{" "}
                  {pctText(
                    rate(x?.previousBooked ?? 0, x?.previousReceived ?? 0),
                  )}{" "}
                  booked
                </span>
              </>
            );
          }}
        />
      </ChartPanel>

      <div className="grid gap-4 lg:grid-cols-2">
        <ChartPanel
          title="Referrals by clinic"
          description={`Preferred clinic on the referral, ${cur}`}
          summary={`Referrals by preferred clinic in ${cur}, ${m?.byClinic.length ?? 0} groups.`}
          table={{
            headers: ["Clinic", "Received", "Booked", "Booked %"],
            rows: splitTable(m?.byClinic ?? []),
          }}
          loading={loading}
          empty={(m?.byClinic.length ?? 0) === 0}
          emptyText={`No referrals received in ${cur}.`}
        >
          <BarList
            ariaLabel="Referrals by clinic"
            items={split(m?.byClinic ?? [])}
            keys={barKeys}
          />
        </ChartPanel>
        <ChartPanel
          title="Referrals by orthodontist"
          description={`Preferred orthodontist on the referral, ${cur}`}
          summary={`Referrals by preferred orthodontist in ${cur}, ${m?.byOrtho.length ?? 0} groups.`}
          table={{
            headers: ["Orthodontist", "Received", "Booked", "Booked %"],
            rows: splitTable(m?.byOrtho ?? []),
          }}
          loading={loading}
          empty={(m?.byOrtho.length ?? 0) === 0}
          emptyText={`No referrals received in ${cur}.`}
        >
          <BarList
            ariaLabel="Referrals by orthodontist"
            items={split(m?.byOrtho ?? [])}
            keys={barKeys}
          />
        </ChartPanel>
      </div>

      <ChartPanel
        title="Top referrers"
        description={`The 15 professional referrers with the most referrals in ${cur}. Patient referrers are not named.`}
        summary={`Top referrers in ${cur}: ${(m?.topReferrers ?? []).map((r) => `${r.label} ${r.received}`).join(", ") || "none"}.`}
        table={{
          headers: ["Referrer", "Received", "Booked", "Booked %"],
          rows: splitTable(m?.topReferrers ?? []),
        }}
        loading={loading}
        empty={(m?.topReferrers.length ?? 0) === 0}
        emptyText={`No referrals from linked professional referrers in ${cur}.`}
      >
        <BarList
          ariaLabel="Top referrers"
          items={split(m?.topReferrers ?? [])}
          keys={barKeys}
        />
      </ChartPanel>
    </div>
  );
}
