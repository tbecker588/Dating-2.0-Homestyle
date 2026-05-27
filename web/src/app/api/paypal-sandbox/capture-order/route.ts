export const dynamic = "force-dynamic";
export const runtime = "nodejs";

const upstreamUrl = "http://127.0.0.1/api/paypal-sandbox/capture-order.php";

function responseHeaders(contentType: string | null): HeadersInit {
  return contentType ? { "content-type": contentType } : {};
}

export async function POST(request: Request): Promise<Response> {
  try {
    const body = await request.text();
    const upstreamResponse = await fetch(upstreamUrl, {
      method: "POST",
      headers: {
        "content-type": request.headers.get("content-type") ?? "application/json",
      },
      body,
      cache: "no-store",
    });

    const responseBody = await upstreamResponse.text();

    return new Response(responseBody, {
      status: upstreamResponse.status,
      headers: responseHeaders(upstreamResponse.headers.get("content-type")),
    });
  } catch {
    return Response.json(
      { error: "PayPal Sandbox capture-order Upstream ist aktuell nicht erreichbar." },
      { status: 502 },
    );
  }
}