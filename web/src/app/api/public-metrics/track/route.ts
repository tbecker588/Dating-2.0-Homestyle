import { randomUUID } from "node:crypto";
import { cookies } from "next/headers";
import { NextResponse } from "next/server";
import { trackPublicVisit } from "@/lib/public-visitor-metrics";

const VISITOR_COOKIE_NAME = "tobede_public_visitor";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

function sourceFromPayload(payload: { referrer?: string; utmSource?: string }): string {
  const utmSource = payload.utmSource?.trim();
  if (utmSource) {
    return `Kampagne: ${utmSource}`;
  }

  const referrer = payload.referrer?.trim();
  if (!referrer) {
    return "Direkt";
  }

  try {
    return new URL(referrer).hostname.replace(/^www\./, "");
  } catch {
    return "Direkt";
  }
}

export async function POST(request: Request): Promise<Response> {
  const payload = (await request.json().catch(() => ({}))) as { path?: string; referrer?: string; utmSource?: string };
  const cookieStore = await cookies();
  const existingVisitorId = cookieStore.get(VISITOR_COOKIE_NAME)?.value;
  const visitorId = existingVisitorId || randomUUID();
  const summary = await trackPublicVisit(payload.path ?? "/", visitorId, sourceFromPayload(payload));

  const response = NextResponse.json(summary);

  if (!existingVisitorId) {
    response.cookies.set(VISITOR_COOKIE_NAME, visitorId, {
      httpOnly: true,
      sameSite: "lax",
      secure: true,
      maxAge: 60 * 60 * 24 * 365,
      path: "/",
    });
  }

  return response;
}