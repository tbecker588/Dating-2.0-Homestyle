const pocketBaseUrl = process.env.NEXT_PUBLIC_POCKETBASE_URL ?? "https://dating-api.tobede.com";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

function escapeHtml(value: string): string {
  return value
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
    .replaceAll("'", "&#39;");
}

function renderPage(title: string, message: string, isSuccess: boolean): string {
  const safeTitle = escapeHtml(title);
  const safeMessage = escapeHtml(message);
  const accent = isSuccess ? "#157f52" : "#b42318";
  const surface = isSuccess ? "#ecfdf3" : "#fef3f2";

  return `<!DOCTYPE html>
<html lang="de">
  <head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1" />
    <title>${safeTitle}</title>
    <style>
      :root {
        color-scheme: light;
      }
      body {
        margin: 0;
        min-height: 100vh;
        display: grid;
        place-items: center;
        background: linear-gradient(180deg, #fffaf5 0%, #fff 100%);
        font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif;
        color: #1f2937;
      }
      main {
        width: min(92vw, 34rem);
        padding: 2rem;
        border-radius: 1.5rem;
        background: ${surface};
        box-shadow: 0 20px 60px rgba(15, 23, 42, 0.12);
      }
      h1 {
        margin: 0 0 1rem;
        font-size: 1.9rem;
        line-height: 1.15;
        color: ${accent};
      }
      p {
        margin: 0;
        font-size: 1rem;
        line-height: 1.6;
      }
      a {
        display: inline-block;
        margin-top: 1.5rem;
        padding: 0.85rem 1.15rem;
        border-radius: 999px;
        background: #111827;
        color: #fff;
        text-decoration: none;
        font-weight: 600;
      }
    </style>
  </head>
  <body>
    <main>
      <h1>${safeTitle}</h1>
      <p>${safeMessage}</p>
      <a href="https://app.tobede.com/login">Zur Anmeldung</a>
    </main>
  </body>
</html>`;
}

export async function GET(_: Request, context: { params: Promise<{ token: string }> }): Promise<Response> {
  const { token } = await context.params;
  const normalizedToken = String(token ?? "").trim();

  if (!normalizedToken) {
    return new Response(
      renderPage("Ungueltiger Link", "Der Bestaetigungslink ist unvollstaendig. Bitte fordere eine neue E-Mail an.", false),
      {
        status: 400,
        headers: {
          "Content-Type": "text/html; charset=utf-8",
          "Cache-Control": "no-store",
        },
      },
    );
  }

  const response = await fetch(`${pocketBaseUrl.replace(/\/$/, "")}/api/collections/users/confirm-verification`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ token: normalizedToken }),
    cache: "no-store",
  });

  if (response.ok) {
    return new Response(
      renderPage("E-Mail bestaetigt", "Deine E-Mail-Adresse wurde erfolgreich bestaetigt. Du kannst Dich jetzt anmelden und alle Funktionen nutzen.", true),
      {
        status: 200,
        headers: {
          "Content-Type": "text/html; charset=utf-8",
          "Cache-Control": "no-store",
        },
      },
    );
  }

  const payload = (await response.json().catch(() => null)) as { message?: string } | null;
  const message = payload?.message?.trim() || "Der Bestaetigungslink konnte nicht verarbeitet werden. Bitte fordere eine neue E-Mail an.";

  return new Response(renderPage("Bestaetigung fehlgeschlagen", message, false), {
    status: response.status,
    headers: {
      "Content-Type": "text/html; charset=utf-8",
      "Cache-Control": "no-store",
    },
  });
}