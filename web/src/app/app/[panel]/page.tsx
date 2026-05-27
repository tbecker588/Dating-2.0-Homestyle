import { notFound } from "next/navigation";
import { AppDashboardPageContent } from "@/components/app-dashboard-page-content";
import { isDashboardPanel } from "@/lib/app-panels";

type AppPanelPageProps = {
  params: Promise<{ panel: string }>;
};

export default async function AppPanelPage({ params }: AppPanelPageProps) {
  const { panel } = await params;

  if (!isDashboardPanel(panel) || panel === "home") {
    notFound();
  }

  return <AppDashboardPageContent initialPanel={panel} />;
}