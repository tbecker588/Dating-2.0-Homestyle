import Image from "next/image";
import Link from "next/link";
import type { ReactNode } from "react";

type AppNavigationItem = {
  href: string;
  label: string;
};

type AppShellProps = {
  title: string;
  subtitle: string;
  authLabel: string;
  tokenBalance?: number;
  onLogout: () => void;
  navigationItems?: AppNavigationItem[];
  activeHref?: string;
  children: ReactNode;
};

export function AppShell({ title, subtitle, authLabel, tokenBalance, onLogout, navigationItems = [], activeHref, children }: AppShellProps) {
  return (
    <main className="app-shell">
      <header className="app-topbar">
        <div className="brand-lockup">
          <Image alt="Dating 2.0 HomeStyle Logo" className="brand-icon-image" height={60} src="/brand/dating-badge.svg" width={60} />

          <div>
            <p className="eyebrow">app.tobede.com</p>
            <div className="brand-title-row">
              <strong>Dating 2.0</strong>
              <span>HomeStyle</span>
            </div>
            {subtitle ? <p className="app-subtitle">{subtitle}</p> : null}
          </div>
        </div>

        <div className="app-userbox">
          <div className="app-userbox-topline">
            <div className="app-user-brand-chip">
              <strong>Liebe. Neu gedacht.</strong>
              <span>Web live mit Kampagnenlook</span>
            </div>
            {typeof tokenBalance === "number" ? (
              <div className="app-token-chip" aria-label="Aktueller Tokenstand">
                <span>Token</span>
                <strong>{tokenBalance}</strong>
              </div>
            ) : null}
          </div>

          <div className="app-userbox-actions">
            <span>{authLabel}</span>
            <button className="secondary-button" onClick={onLogout} type="button">
              Logout
            </button>
          </div>
        </div>
      </header>

      {navigationItems.length > 0 ? (
        <nav className="app-section-nav" aria-label="App-Bereiche">
          {navigationItems.map((item) => (
            <Link className={item.href === activeHref ? "active" : undefined} href={item.href} key={item.href}>
              {item.label}
            </Link>
          ))}
        </nav>
      ) : null}

      <section className="app-content">
        {title ? (
          <div className="screen-intro">
            <h1 className="app-title">{title}</h1>
          </div>
        ) : null}
        {children}
      </section>
    </main>
  );
}