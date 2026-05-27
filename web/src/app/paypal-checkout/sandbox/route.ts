import { readFile } from "node:fs/promises";
import { join } from "node:path";

export const dynamic = "force-dynamic";
export const runtime = "nodejs";

const SANDBOX_PAYPAL_CLIENT_ID_FALLBACK = "AYQwbOZnNgfIaYXyYIyRMf5RsBWd_4zqTYmzEoH2VmJ16DoeEon8vAx7-z5Jet7kWoNxTKBPMSZpF9a2";

export async function GET(): Promise<Response> {
  try {
    const html = await readFile(join(process.cwd(), "public", "paypal-checkout.html"), "utf8");
    const payPalClientId = process.env.NEXT_PUBLIC_PAYPAL_SANDBOX_CLIENT_ID?.trim()
      || process.env.PAYPAL_SANDBOX_CLIENT_ID?.trim()
      || SANDBOX_PAYPAL_CLIENT_ID_FALLBACK;
    const configuredHtml = html
      .replaceAll("__PAYPAL_CLIENT_ID__", payPalClientId)
      .replaceAll("__PAYPAL_ENV__", "sandbox")
      .replaceAll("__PAYPAL_ENV_LABEL__", "Sandbox")
      .replaceAll("__PAYPAL_API_BASE__", "/api/paypal-sandbox");

    return new Response(configuredHtml, {
      headers: {
        "cache-control": "no-store",
        "content-type": "text/html; charset=utf-8",
      },
    });
  } catch {
    return new Response("PayPal Checkout Datei fehlt auf dem Server.", {
      status: 500,
      headers: {
        "content-type": "text/plain; charset=utf-8",
      },
    });
  }
}