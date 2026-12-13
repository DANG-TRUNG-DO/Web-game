import http from "node:http";
import crypto from "node:crypto";

const PORT = Number(process.env.PORT || 8098);
const EXPECTED_API_KEY = process.env.SERVICE_API_KEY || "cardwar-dev-service-key";
const EXPECTED_GAME_SLUG = process.env.GAME_SLUG || "card-war";

const consumedTickets = new Set();

function sendJson(res, status, body, contentType = "application/json") {
  const payload = JSON.stringify(body);
  res.writeHead(status, {
    "Content-Type": contentType,
    "Content-Length": Buffer.byteLength(payload),
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Headers": "Content-Type, X-Service-Api-Key",
    "Access-Control-Allow-Methods": "GET, POST, OPTIONS"
  });
  res.end(payload);
}

function sendProblem(res, status, title, detail) {
  sendJson(
    res,
    status,
    {
      type: "about:blank",
      title,
      status,
      detail,
      correlationId: crypto.randomUUID()
    },
    "application/problem+json"
  );
}

function readBody(req) {
  return new Promise((resolve, reject) => {
    let data = "";
    req.on("data", (chunk) => {
      data += chunk;
      if (data.length > 1024 * 64) {
        reject(new Error("Payload too large"));
      }
    });
    req.on("end", () => resolve(data));
    req.on("error", reject);
  });
}

const server = http.createServer(async (req, res) => {
  if (req.method === "OPTIONS") {
    res.writeHead(204, {
      "Access-Control-Allow-Origin": "*",
      "Access-Control-Allow-Headers": "Content-Type, X-Service-Api-Key",
      "Access-Control-Allow-Methods": "GET, POST, OPTIONS"
    });
    res.end();
    return;
  }

  if (req.method === "GET" && req.url === "/health") {
    sendJson(res, 200, { status: "UP", service: "mock-platform-api" });
    return;
  }

  if (req.method === "POST" && req.url === "/mock/reset") {
    consumedTickets.clear();
    sendJson(res, 200, { reset: true });
    return;
  }

  if (req.method === "POST" && req.url === "/internal/v1/launch-tickets/redeem") {
    const apiKey = req.headers["x-service-api-key"];
    if (!apiKey || apiKey !== EXPECTED_API_KEY) {
      sendProblem(res, 401, "Unauthorized", "Missing or invalid X-Service-Api-Key");
      return;
    }

    let body;
    try {
      const raw = await readBody(req);
      body = JSON.parse(raw || "{}");
    } catch {
      sendProblem(res, 400, "Bad Request", "Invalid JSON body");
      return;
    }

    const { ticket, gameSlug } = body;
    if (!ticket || typeof ticket !== "string" || ticket.length < 16) {
      sendProblem(res, 401, "Unauthorized", "Unknown or malformed launch ticket");
      return;
    }

    if (gameSlug !== EXPECTED_GAME_SLUG) {
      sendProblem(res, 403, "Forbidden", `Ticket does not belong to game '${gameSlug}'`);
      return;
    }

    if (ticket.startsWith("expired-ticket-")) {
      sendProblem(res, 410, "Gone", "Launch ticket has expired");
      return;
    }

    if (ticket.startsWith("invalid-ticket-")) {
      sendProblem(res, 401, "Unauthorized", "Invalid launch ticket");
      return;
    }

    const isReusable = ticket.startsWith("reusable-dev-ticket-");
    if (!isReusable && consumedTickets.has(ticket)) {
      sendProblem(res, 409, "Conflict", "Launch ticket has already been consumed");
      return;
    }

    if (!isReusable) {
      consumedTickets.add(ticket);
    }

    const isAdminTicket =
      ticket.startsWith("admin-") || ticket.startsWith("reusable-dev-admin-ticket-");

    sendJson(res, 200, {
      launchId: crypto.randomUUID(),
      playerId: isAdminTicket
        ? "aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee"
        : "11111111-2222-3333-4444-555555555555",
      displayName: isAdminTicket ? "MockCardWarAdmin" : "MockCardWarPlayer",
      avatarUrl: null,
      roles: isAdminTicket ? ["PLAYER", "ADMIN"] : ["PLAYER"],
      issuedAt: new Date().toISOString()
    });
    return;
  }

  sendProblem(res, 404, "Not Found", `Route ${req.method} ${req.url} not found`);
});

server.listen(PORT, "0.0.0.0", () => {
  console.log(`[mock-platform-api] Listening on http://0.0.0.0:${PORT}`);
});
