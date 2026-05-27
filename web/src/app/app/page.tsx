import { AppDashboardPageContent } from "@/components/app-dashboard-page-content";
import { isDashboardPanel } from "@/lib/app-panels";

type AppDashboardPageProps = {
  searchParams?: Promise<{ panel?: string }>;
};

export default async function AppDashboardPage({ searchParams }: AppDashboardPageProps) {
  const resolvedSearchParams = searchParams ? await searchParams : undefined;
  const requestedPanel = resolvedSearchParams?.panel;
  const initialPanel = isDashboardPanel(requestedPanel) ? requestedPanel : "home";

  return <AppDashboardPageContent initialPanel={initialPanel} />;
}