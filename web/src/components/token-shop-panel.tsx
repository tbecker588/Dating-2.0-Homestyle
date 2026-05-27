"use client";

import { useEffect, useMemo, useState } from "react";

type TokenShopPanelProps = {
  isAuthenticated: boolean;
  authEmailVerified: boolean;
  hasProfile: boolean;
  authUserId: string;
  tokenBalance: number;
  payPalUrl: string;
  onEnsureProfile: () => Promise<void>;
  onRefreshBalance: () => Promise<void>;
  onOpenProfile: () => void;
};

type PurchaseMessage = {
  source?: string;
  type?: string;
  tokenBalance?: number;
  grantedTokens?: number;
};

function buildCheckoutUrl(payPalUrl: string, authUserId: string): string {
  if (!payPalUrl || !authUserId) {
    return "";
  }

  try {
    const baseOrigin = typeof window !== "undefined" ? window.location.origin : "http://localhost";
    const url = new URL(payPalUrl, baseOrigin);
    url.searchParams.set("authUserId", authUserId);

    if (typeof window !== "undefined") {
      url.searchParams.set("parentOrigin", window.location.origin);
    }

    return url.toString();
  } catch {
    return "";
  }
}

export function TokenShopPanel({ isAuthenticated, authEmailVerified, hasProfile, authUserId, tokenBalance, payPalUrl, onEnsureProfile, onRefreshBalance, onOpenProfile }: TokenShopPanelProps) {
  const [purchaseFeedback, setPurchaseFeedback] = useState("");
  const [isPreparingProfile, setIsPreparingProfile] = useState(false);
  const [preparationFeedback, setPreparationFeedback] = useState("");
  const checkoutUrl = useMemo(() => buildCheckoutUrl(payPalUrl, authUserId), [authUserId, payPalUrl]);
  const canRenderCheckout = isAuthenticated && authEmailVerified && Boolean(checkoutUrl);

  useEffect(() => {
    if (!isAuthenticated || !authEmailVerified || hasProfile || !authUserId || isPreparingProfile) {
      return;
    }

    let isCancelled = false;

    void (async () => {
      try {
        setIsPreparingProfile(true);
        setPreparationFeedback("Privates Basisprofil wird fuer den Token-Kauf vorbereitet...");
        await onEnsureProfile();
        if (!isCancelled) {
          setPreparationFeedback("");
        }
      } catch (error) {
        if (!isCancelled) {
          setPreparationFeedback(error instanceof Error ? error.message : "Das Basisprofil fuer den Token-Kauf konnte gerade nicht vorbereitet werden.");
        }
      } finally {
        if (!isCancelled) {
          setIsPreparingProfile(false);
        }
      }
    })();

    return () => {
      isCancelled = true;
    };
  }, [authEmailVerified, authUserId, hasProfile, isAuthenticated, isPreparingProfile, onEnsureProfile]);

  useEffect(() => {
    if (!payPalUrl) {
      return;
    }

    let allowedOrigin = "";

    try {
      const baseOrigin = window.location.origin;
      allowedOrigin = new URL(payPalUrl, baseOrigin).origin;
    } catch {
      return;
    }

    function handleMessage(event: MessageEvent<PurchaseMessage>) {
      if (event.origin !== allowedOrigin) {
        return;
      }

      if (event.data?.source !== "tobede-paypal-checkout" || event.data?.type !== "purchase-completed") {
        return;
      }

      const nextTokenBalance = typeof event.data.tokenBalance === "number" ? event.data.tokenBalance : null;
      const grantedTokens = typeof event.data.grantedTokens === "number" ? event.data.grantedTokens : 10;
      setPurchaseFeedback(
        nextTokenBalance === null
          ? `${grantedTokens} Token wurden gutgeschrieben. Bitte Serverstand neu laden.`
          : `${grantedTokens} Token wurden gutgeschrieben. Neuer Stand: ${nextTokenBalance} Token.`,
      );
      void onRefreshBalance();
    }

    window.addEventListener("message", handleMessage);
    return () => window.removeEventListener("message", handleMessage);
  }, [onRefreshBalance, payPalUrl]);

  return (
    <section className="dashboard-card detail-card token-shop-panel">
      <div className="section-heading">
        <div>
          <p className="section-kicker rose">Token-Shop</p>
          <h2>Token kaufen</h2>
          <p>Eine Chatfreigabe kostet einmalig 2 Token. Ein Paket mit 10 Token kostet 5 € und wird über PayPal bezahlt.</p>
        </div>

        <div className="section-header-pill rose">{tokenBalance} Token</div>
      </div>

      <div className="token-shop-hero rose-surface">
        <strong>10 Token · 5 €</strong>
        <p>Nach erfolgreichem PayPal-Capture werden 10 Token serverseitig auf Dein Dating2_0-Profil gebucht und dieses Fenster aktualisiert den Stand erneut.</p>
      </div>

      <div className="token-shop-grid">
        <article className="token-shop-card">
          <h3>Im Paket enthalten</h3>
          <p>10 Token</p>
          <p>5 mögliche Chatfreigaben</p>
          <p>Kontaktfreigaben weiterhin separat</p>
        </article>

        <article className="token-shop-card">
          <h3>Bezahlung</h3>
          <p>PayPal Checkout direkt im Fenster.</p>
          <p>Preis: 5 €</p>
          <p>Zweck: ToBeDe 10 Token</p>
        </article>
      </div>

      {!authEmailVerified && isAuthenticated ? <div className="feedback info">Bitte bestätige zuerst Deine E-Mail-Adresse. Bis dahin bleibt der Token-Shop gesperrt und dient nur zur Ansicht.</div> : null}

      {purchaseFeedback ? <div className="feedback success">{purchaseFeedback}</div> : null}

      {canRenderCheckout ? (
        <div className="token-shop-frame-shell">
          <iframe className="token-shop-frame" src={checkoutUrl} title="PayPal Checkout fuer 10 Token" />
        </div>
      ) : null}

      {isAuthenticated && !hasProfile ? (
        <div className="feedback info">{preparationFeedback || "Dein Dating-Profil ist noch nicht komplett. Der Token-Shop bereitet automatisch einen privaten Basis-Record fuer die Token-Gutschrift vor."}</div>
      ) : null}

      <div className="token-shop-actions">
        {canRenderCheckout ? (
          <a className="primary-button token-shop-link" href={checkoutUrl} rel="noreferrer" target="_blank">
            Bei PayPal zahlen
          </a>
        ) : isAuthenticated && !authEmailVerified ? (
          <div className="feedback info">Bestätige zuerst Deine E-Mail-Adresse. Danach wird der Token-Kauf freigeschaltet.</div>
        ) : isAuthenticated ? (
          <div className="feedback info">Für den direkten PayPal-Kauf fehlt noch eine gültige Checkout-URL.</div>
        ) : (
          <div className="feedback info">Bitte melde dich zuerst an. Danach wird der Token-Shop mit deinem Profil verbunden.</div>
        )}

        <button className="secondary-button" onClick={() => void onRefreshBalance()} type="button">
          Tokenstand neu laden
        </button>
      </div>
    </section>
  );
}