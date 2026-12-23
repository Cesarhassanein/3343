import http from 'node:http';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
import { WadiqRecommendationEngine } from '../engine.mjs';

function sendJson(res, statusCode, payload) {
  const body = JSON.stringify(payload);
  res.writeHead(statusCode, {
    'Content-Type': 'application/json; charset=utf-8',
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization, X-API-Key',
  });
  res.end(body);
}

async function readJsonBody(req) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let totalBytes = 0;
    req.on('data', (chunk) => {
      totalBytes += chunk.length;
      if (totalBytes > 2 * 1024 * 1024) {
        reject(new Error('Payload too large (max 2MB)'));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });
    req.on('end', () => {
      try {
        const raw = Buffer.concat(chunks).toString('utf8').trim();
        resolve(raw ? JSON.parse(raw) : {});
      } catch {
        reject(new Error('Invalid JSON body'));
      }
    });
    req.on('error', reject);
  });
}

export function createRecommendationServer({
  dataFile = path.resolve(process.cwd(), 'data', 'engine_snapshot.json'),
  apiKey = process.env.WADIQ_REC_API_KEY || '',
} = {}) {
  const engine = new WadiqRecommendationEngine({ dataFile });

  const server = http.createServer(async (req, res) => {
    if (req.method === 'OPTIONS') {
      sendJson(res, 204, {});
      return;
    }

    if (apiKey) {
      const provided = req.headers['x-api-key'] || '';
      if (provided !== apiKey && req.url !== '/health') {
        sendJson(res, 401, { ok: false, error: 'Unauthorized: invalid X-API-Key' });
        return;
      }
    }

    const parsed = new URL(req.url || '/', 'http://127.0.0.1');
    const pathname = parsed.pathname || '/';

    try {
      if (pathname === '/health' && req.method === 'GET') {
        sendJson(res, 200, { ok: true, service: 'wadiq-recommendation-engine', stats: engine.getStats() });
        return;
      }

      if (pathname === '/api/v1/users' && req.method === 'POST') {
        const body = await readJsonBody(req);
        const user = engine.upsertUser(body);
        sendJson(res, 200, { ok: true, user });
        return;
      }

      if (pathname === '/api/v1/items' && req.method === 'POST') {
        const body = await readJsonBody(req);
        const item = engine.upsertItem(body);
        sendJson(res, 200, { ok: true, item });
        return;
      }

      if (pathname === '/api/v1/signals' && req.method === 'POST') {
        const body = await readJsonBody(req);
        const event = engine.recordSignal(body);
        sendJson(res, 200, { ok: true, event });
        return;
      }

      if (pathname === '/api/v1/feed/posts' && req.method === 'POST') {
        const body = await readJsonBody(req);
        const feed = engine.getPostsFeed({
          viewerId: body.viewerId,
          limit: Number(body.limit || 20),
          offset: Number(body.offset || 0),
          seenIds: Array.isArray(body.seenIds) ? body.seenIds : [],
          educationalBoost: body.educationalBoost != null ? Number(body.educationalBoost) : 1.25,
        });
        sendJson(res, 200, { ok: true, ...feed });
        return;
      }

      if (pathname === '/api/v1/feed/reels' && req.method === 'POST') {
        const body = await readJsonBody(req);
        const feed = engine.getReelsFeed({
          viewerId: body.viewerId,
          limit: Number(body.limit || 15),
          offset: Number(body.offset || 0),
          seenIds: Array.isArray(body.seenIds) ? body.seenIds : [],
          educationalBoost: body.educationalBoost != null ? Number(body.educationalBoost) : 1.2,
        });
        sendJson(res, 200, { ok: true, ...feed });
        return;
      }

      if (pathname === '/api/v1/users/suggestions' && req.method === 'POST') {
        const body = await readJsonBody(req);
        const suggestions = engine.getAccountSuggestions({
          viewerId: body.viewerId,
          limit: Number(body.limit || 10),
        });
        sendJson(res, 200, { ok: true, suggestions });
        return;
      }

      const interestMatch = pathname.match(/^\/api\/v1\/users\/([^/]+)\/interests$/);
      if (interestMatch && req.method === 'GET') {
        const userId = decodeURIComponent(interestMatch[1]);
        const analytics = engine.getUserAnalytics(userId);
        sendJson(res, 200, { ok: true, ...analytics });
        return;
      }

      if (pathname === '/api/v1/trending' && req.method === 'GET') {
        const viewerId = parsed.searchParams.get('viewerId');
        const limit = Number(parsed.searchParams.get('limit') || 10);
        const trending = engine.getTrending({ viewerId, limit });
        sendJson(res, 200, { ok: true, ...trending });
        return;
      }

      sendJson(res, 404, { ok: false, error: `Endpoint not found: ${pathname}` });
    } catch (err) {
      sendJson(res, 400, { ok: false, error: err.message });
    }
  });

  return { server, engine };
}

const isMain = process.argv[1] && path.resolve(process.argv[1]) === path.resolve(fileURLToPath(import.meta.url));
if (isMain) {
  const port = Number(process.env.PORT || 4090);
  const { server } = createRecommendationServer();
  server.listen(port, () => {
    console.log(`[WadiqRecommendationEngine] Listening on http://localhost:${port}`);
  });
}
