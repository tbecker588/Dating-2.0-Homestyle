import { mkdir, readFile, writeFile } from "node:fs/promises";
import { join } from "node:path";

type PageMetrics = {
  totalVisits: number;
  uniqueVisitors: number;
  visitorIds: string[];
  lastVisitAt: string | null;
};

type AggregateMetrics = {
  totalVisits: number;
  uniqueVisitors: number;
  visitorIds: string[];
  lastVisitAt: string | null;
};

type PublicVisitorMetricsStore = {
  totalVisits: number;
  uniqueVisitors: number;
  visitorIds: string[];
  lastVisitAt: string | null;
  pages: Record<string, PageMetrics>;
  days: Record<string, AggregateMetrics>;
  sources: Record<string, AggregateMetrics>;
};

export type PublicVisitorMetricsSummary = {
  totalVisits: number;
  uniqueVisitors: number;
  lastVisitAt: string | null;
  currentPathVisits: number;
  currentPathUniqueVisitors: number;
  todayVisits: number;
  todayUniqueVisitors: number;
  topSourceLabel: string;
  topSourceVisits: number;
  topSources: Array<{
    label: string;
    visits: number;
  }>;
  recentDays: Array<{
    day: string;
    visits: number;
    uniqueVisitors: number;
  }>;
};

const DATA_DIRECTORY = join(process.cwd(), ".data");
const DATA_FILE = join(DATA_DIRECTORY, "public-visitor-metrics.json");

function createEmptyStore(): PublicVisitorMetricsStore {
  return {
    totalVisits: 0,
    uniqueVisitors: 0,
    visitorIds: [],
    lastVisitAt: null,
    pages: {},
    days: {},
    sources: {},
  };
}

async function ensureDataDirectory(): Promise<void> {
  await mkdir(DATA_DIRECTORY, { recursive: true });
}

async function readStore(): Promise<PublicVisitorMetricsStore> {
  await ensureDataDirectory();

  try {
    const raw = await readFile(DATA_FILE, "utf8");
    const parsed = JSON.parse(raw) as Partial<PublicVisitorMetricsStore>;

    return {
      totalVisits: parsed.totalVisits ?? 0,
      uniqueVisitors: parsed.uniqueVisitors ?? 0,
      visitorIds: Array.isArray(parsed.visitorIds) ? parsed.visitorIds : [],
      lastVisitAt: parsed.lastVisitAt ?? null,
      pages: parsed.pages ?? {},
      days: parsed.days ?? {},
      sources: parsed.sources ?? {},
    };
  } catch {
    return createEmptyStore();
  }
}

async function writeStore(store: PublicVisitorMetricsStore): Promise<void> {
  await ensureDataDirectory();
  await writeFile(DATA_FILE, JSON.stringify(store, null, 2), "utf8");
}

function sanitizePath(path: string): string {
  if (!path.startsWith("/")) {
    return "/";
  }

  return path.slice(0, 120);
}

function aggregateDefaults(): AggregateMetrics {
  return {
    totalVisits: 0,
    uniqueVisitors: 0,
    visitorIds: [],
    lastVisitAt: null,
  };
}

function todayKey(isoTimestamp: string): string {
  return isoTimestamp.slice(0, 10);
}

function sanitizeSource(source: string | null | undefined): string {
  const value = (source ?? "").trim();
  if (!value) {
    return "Direkt";
  }

  return value.slice(0, 80);
}

function summarize(store: PublicVisitorMetricsStore, path: string): PublicVisitorMetricsSummary {
  const pageMetrics = store.pages[path] ?? {
    totalVisits: 0,
    uniqueVisitors: 0,
    visitorIds: [],
    lastVisitAt: null,
  };
  const currentDay = todayKey(new Date().toISOString());
  const dayMetrics = store.days[currentDay] ?? aggregateDefaults();
  const topSourceEntry = Object.entries(store.sources).sort((left, right) => right[1].totalVisits - left[1].totalVisits)[0];
  const topSources = Object.entries(store.sources)
    .sort((left, right) => right[1].totalVisits - left[1].totalVisits)
    .slice(0, 3)
    .map(([label, metrics]) => ({
      label,
      visits: metrics.totalVisits,
    }));
  const recentDays = Object.entries(store.days)
    .sort((left, right) => left[0].localeCompare(right[0]))
    .slice(-7)
    .map(([day, metrics]) => ({
      day,
      visits: metrics.totalVisits,
      uniqueVisitors: metrics.uniqueVisitors,
    }));

  return {
    totalVisits: store.totalVisits,
    uniqueVisitors: store.uniqueVisitors,
    lastVisitAt: store.lastVisitAt,
    currentPathVisits: pageMetrics.totalVisits,
    currentPathUniqueVisitors: pageMetrics.uniqueVisitors,
    todayVisits: dayMetrics.totalVisits,
    todayUniqueVisitors: dayMetrics.uniqueVisitors,
    topSourceLabel: topSourceEntry?.[0] ?? "Direkt",
    topSourceVisits: topSourceEntry?.[1].totalVisits ?? 0,
    topSources,
    recentDays,
  };
}

export async function trackPublicVisit(path: string, visitorId: string, source: string): Promise<PublicVisitorMetricsSummary> {
  const store = await readStore();
  const sanitizedPath = sanitizePath(path);
  const sanitizedSource = sanitizeSource(source);
  const now = new Date().toISOString();
  const currentDay = todayKey(now);

  if (!store.pages[sanitizedPath]) {
    store.pages[sanitizedPath] = {
      totalVisits: 0,
      uniqueVisitors: 0,
      visitorIds: [],
      lastVisitAt: null,
    };
  }

  if (!store.days[currentDay]) {
    store.days[currentDay] = aggregateDefaults();
  }

  if (!store.sources[sanitizedSource]) {
    store.sources[sanitizedSource] = aggregateDefaults();
  }

  const pageMetrics = store.pages[sanitizedPath];
  const dayMetrics = store.days[currentDay];
  const sourceMetrics = store.sources[sanitizedSource];
  const isNewVisitor = !store.visitorIds.includes(visitorId);
  const isNewPageVisitor = !pageMetrics.visitorIds.includes(visitorId);
  const isNewDayVisitor = !dayMetrics.visitorIds.includes(visitorId);
  const isNewSourceVisitor = !sourceMetrics.visitorIds.includes(visitorId);

  store.totalVisits += 1;
  store.lastVisitAt = now;
  pageMetrics.totalVisits += 1;
  pageMetrics.lastVisitAt = now;
  dayMetrics.totalVisits += 1;
  dayMetrics.lastVisitAt = now;
  sourceMetrics.totalVisits += 1;
  sourceMetrics.lastVisitAt = now;

  if (isNewVisitor) {
    store.visitorIds.push(visitorId);
    store.uniqueVisitors += 1;
  }

  if (isNewPageVisitor) {
    pageMetrics.visitorIds.push(visitorId);
    pageMetrics.uniqueVisitors += 1;
  }

  if (isNewDayVisitor) {
    dayMetrics.visitorIds.push(visitorId);
    dayMetrics.uniqueVisitors += 1;
  }

  if (isNewSourceVisitor) {
    sourceMetrics.visitorIds.push(visitorId);
    sourceMetrics.uniqueVisitors += 1;
  }

  await writeStore(store);
  return summarize(store, sanitizedPath);
}

export async function getPublicVisitorSummary(path: string): Promise<PublicVisitorMetricsSummary> {
  const store = await readStore();
  return summarize(store, sanitizePath(path));
}