"use client";

import { useEffect, useState } from "react";
import { usePathname } from "next/navigation";
import type { PublicVisitorMetricsSummary } from "@/lib/public-visitor-metrics";

function formatDayLabel(rawDay: string): string {
  const [year, month, day] = rawDay.split("-");
  if (!year || !month || !day) {
    return rawDay;
  }

  return `${day}.${month}.`;
}

export function PublicVisitorPanel() {
  const pathname = usePathname();
  const [summary, setSummary] = useState<PublicVisitorMetricsSummary | null>(null);

  useEffect(() => {
    let isCancelled = false;

    async function track() {
      try {
        const response = await fetch("/api/public-metrics/track", {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
          },
          body: JSON.stringify({
            path: pathname || "/",
            referrer: document.referrer,
            utmSource: new URLSearchParams(window.location.search).get("utm_source") ?? "",
          }),
          cache: "no-store",
        });

        if (!response.ok) {
          return;
        }

        const nextSummary = (await response.json()) as PublicVisitorMetricsSummary;
        if (!isCancelled) {
          setSummary(nextSummary);
        }
      } catch {
        // Besuchertracking darf die öffentliche Seite nie blockieren.
      }
    }

    void track();

    return () => {
      isCancelled = true;
    };
  }, [pathname]);

  return (
    <div className="public-visitor-panel" aria-live="polite">
      <p className="public-visitor-kicker">Reichweite</p>
      <strong>Oeffentliche Besucher</strong>
      <div className="public-visitor-grid">
        <div>
          <span>Unique Besucher</span>
          <b>{summary?.uniqueVisitors ?? "-"}</b>
        </div>
        <div>
          <span>Seitenaufrufe</span>
          <b>{summary?.totalVisits ?? "-"}</b>
        </div>
        <div>
          <span>Heute</span>
          <b>{summary?.todayVisits ?? "-"}</b>
        </div>
        <div>
          <span>Heute Unique</span>
          <b>{summary?.todayUniqueVisitors ?? "-"}</b>
        </div>
      </div>
      <p>
        Diese Seite: {summary?.currentPathUniqueVisitors ?? "-"} Besucher und {summary?.currentPathVisits ?? "-"} Aufrufe.
      </p>
      <p>
        Top-Quelle: {summary?.topSourceLabel ?? "-"} mit {summary?.topSourceVisits ?? "-"} Aufrufen.
      </p>
      {summary?.topSources.length ? (
        <div className="public-visitor-sources">
          {summary.topSources.map((source) => (
            <div className="public-visitor-source-row" key={source.label}>
              <span>{source.label}</span>
              <b>{source.visits}</b>
            </div>
          ))}
        </div>
      ) : null}
      {summary?.recentDays.length ? (
        <div className="public-visitor-days" aria-label="Besuche der letzten Tage">
          {summary.recentDays.map((day) => (
            <div className="public-visitor-day" key={day.day}>
              <span>{formatDayLabel(day.day)}</span>
              <strong>{day.visits}</strong>
              <small>{day.uniqueVisitors} unique</small>
            </div>
          ))}
        </div>
      ) : null}
    </div>
  );
}