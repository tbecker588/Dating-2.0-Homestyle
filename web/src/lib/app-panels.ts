export const dashboardPanels = ["home", "discovery", "chat", "profile", "verification", "unlock", "tokens"] as const;

export type DashboardPanel = (typeof dashboardPanels)[number];

export function isDashboardPanel(value: string | null | undefined): value is DashboardPanel {
  return dashboardPanels.includes((value ?? "") as DashboardPanel);
}