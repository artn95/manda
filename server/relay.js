#!/usr/bin/env node
// Мандавошка: tiny game relay. No dependencies, plain Node (>=14).
// Clients connect by WebSocket and send JSON text frames:
//   {"s":"topic"}            subscribe to a topic
//   {"p":"topic","d":{...}}  publish d to everyone subscribed to topic (except the sender)
//   {"log":"text"}           write a line to the server log (client diagnostics)
// The server sends {"t":"topic","d":{...}} to subscribers, and {"ok":1} after connect.
'use strict';
const http = require('http'), crypto = require('crypto');
const PORT = +process.env.PORT || 8787;
const MAX = 1 << 20; // 1 MiB per message
const subs = new Map(); // topic -> Set(client)
let nextId = 1;
const ts = () => new Date().toISOString().replace('T', ' ').slice(0, 19);
const log = (...a) => console.log(ts(), ...a);

function frame(op, payload) {
  const n = payload.length; let h;
  if (n < 126) h = Buffer.from([0x80 | op, n]);
  else if (n < 65536) { h = Buffer.alloc(4); h[0] = 0x80 | op; h[1] = 126; h.writeUInt16BE(n, 2); }
  else { h = Buffer.alloc(10); h[0] = 0x80 | op; h[1] = 127; h.writeUInt32BE(0, 2); h.writeUInt32BE(n, 6); }
  return Buffer.concat([h, payload]);
}

function room(topic) { const m = /^mandavoshka\/v1\/([A-Z0-9]+)/.exec(topic || ''); return m ? m[1] : '-'; }

const server = http.createServer((req, res) => {
  res.writeHead(200, { 'content-type': 'text/plain; charset=utf-8', 'access-control-allow-origin': '*' });
  res.end('mandavoshka relay ok, clients ' + clients.size + '\n');
});
const clients = new Set();

server.on('upgrade', (req, sock) => {
  const key = req.headers['sec-websocket-key'];
  if (!key) { sock.destroy(); return; }
  const acc = crypto.createHash('sha1').update(key + '258EAFA5-E914-47DA-95CA-C5AB0DC85B11').digest('base64');
  sock.write('HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: ' + acc + '\r\n\r\n');
  sock.setNoDelay(true); sock.setKeepAlive(true, 15000);
  const c = { id: nextId++, sock, topics: new Set(), alive: true, ip: (req.headers['x-forwarded-for'] || sock.remoteAddress || '').toString().split(',')[0], rooms: new Set() };
  clients.add(c);
  log('+ client', c.id, c.ip, '(' + clients.size + ' online)');
  const send = obj => { try { if (!sock.destroyed) sock.write(frame(1, Buffer.from(JSON.stringify(obj)))); } catch (_) {} };
  c.send = send;
  send({ ok: 1 });
  let buf = Buffer.alloc(0), frag = [], fragOp = 0;
  sock.on('data', d => {
    buf = Buffer.concat([buf, d]);
    for (;;) {
      if (buf.length < 2) return;
      const fin = buf[0] & 0x80, op = buf[0] & 15, masked = buf[1] & 0x80; let n = buf[1] & 127, o = 2;
      if (n === 126) { if (buf.length < 4) return; n = buf.readUInt16BE(2); o = 4; }
      else if (n === 127) { if (buf.length < 10) return; n = buf.readUInt32BE(6); o = 10; }
      if (n > MAX) { log('! client', c.id, 'message too big', n); sock.destroy(); return; }
      const mo = o; if (masked) o += 4;
      if (buf.length < o + n) return;
      let p = Buffer.from(buf.subarray(o, o + n));
      if (masked) for (let i = 0; i < n; i++) p[i] ^= buf[mo + (i & 3)];
      buf = buf.subarray(o + n);
      c.alive = true;
      if (op === 8) { try { sock.write(frame(8, Buffer.alloc(0))); } catch (_) {} sock.end(); return; }
      if (op === 9) { try { sock.write(frame(10, p)); } catch (_) {} continue; }
      if (op === 10) continue;
      if (op !== 0) { fragOp = op; frag = []; }
      frag.push(p);
      if (!fin) continue;
      const msg = Buffer.concat(frag); frag = [];
      if (fragOp === 1) onText(c, msg.toString('utf8'));
    }
  });
  const bye = why => {
    if (!clients.has(c)) return;
    clients.delete(c);
    for (const t of c.topics) { const s = subs.get(t); if (s) { s.delete(c); if (!s.size) subs.delete(t); } }
    if (c.table) { log('  table', c.table.code, 'closed'); c.table = null; }
    pushTables();
    log('- client', c.id, why || '', 'rooms', [...c.rooms].join(',') || '-', '(' + clients.size + ' online)');
  };
  sock.on('close', () => bye('closed'));
  sock.on('error', e => bye('error ' + e.code));
});

function tables() {
  const seen = new Set(), out = [];
  for (const c of clients) if (c.table && !c.table.end && !seen.has(c.table.code)) { seen.add(c.table.code); out.push({ ...c.table, watchers: 0 }); }
  for (const t of out) { const s = subs.get('mandavoshka/v1/' + t.code + '/g'); t.watchers = Math.max(0, (s ? s.size : 0) - (t.hum - 1)); }
  return out.sort((a, b) => (a.started - b.started) || (b.hum - a.hum));
}
let pushT = null;
function pushTables() { // at most 2 updates a second to everyone looking at the list
  if (pushT) return;
  pushT = setTimeout(() => { pushT = null; const list = tables(); for (const c of clients) if (c.watchTables) c.send({ rooms: list }); }, 500);
}
const counts = new Map(); // room -> messages since last report
function onText(c, s) {
  if (s === 'p') { c.send('q'); return; } // app-level ping
  let m; try { m = JSON.parse(s); } catch (_) { return; }
  if (m.s) {
    c.topics.add(m.s); c.rooms.add(room(m.s));
    if (!subs.has(m.s)) subs.set(m.s, new Set());
    subs.get(m.s).add(c);
    if (/\/g$/.test(m.s)) pushTables();
    log('  client', c.id, 'sub', m.s);
  } else if (m.p) {
    const set = subs.get(m.p); const out = JSON.stringify({ t: m.p, d: m.d });
    const r = room(m.p); counts.set(r, (counts.get(r) || 0) + 1);
    if (m.d && m.d.t && m.d.t !== 's' && m.d.t !== 'ping') log('  room', r, 'client', c.id, '->', m.d.t);
    if (set) for (const o of set) if (o !== c) { try { if (!o.sock.destroyed) o.sock.write(frame(1, Buffer.from(out))); } catch (_) {} }
  } else if (m.room) { // a host announces its table
    const r = m.room, code = String(r.code || '').toUpperCase().replace(/[^A-Z0-9]/g, '').slice(0, 8);
    if (!code) return;
    const info = { code, hum: Math.max(0, Math.min(4, r.hum | 0)), started: !!r.started, end: !!r.end, col: Math.max(0, Math.min(3, r.col | 0)), priv: !!r.priv, name: String(r.name || '').slice(0, 16), av: String(r.av || '').slice(0, 4) };
    const prev = c.table ? JSON.stringify(c.table) : '';
    c.table = info; c.tableAt = Date.now();
    if (!prev) log('  table', code, 'opened by client', c.id);
    if (prev !== JSON.stringify(info)) pushTables();
  } else if (m.rooms) { // a phone wants the list of tables
    c.watchTables = !!(m.rooms === 1 || m.rooms === true);
    c.send({ rooms: tables() });
  } else if (m.log) {
    log('  LOG client', c.id, String(m.log).slice(0, 500));
  }
}

setInterval(() => { // drop dead connections, report traffic
  for (const c of clients) {
    if (!c.alive) { log('  client', c.id, 'timeout'); c.sock.destroy(); continue; }
    c.alive = false; try { c.sock.write(frame(9, Buffer.alloc(0))); } catch (_) {}
  }
  if (counts.size) { log('  traffic', [...counts].map(([r, n]) => r + ':' + n).join(' ')); counts.clear(); }
}, 30000);

server.listen(PORT, () => log('mandavoshka relay listening on port', PORT));
