// Water and Zima, shared by the phone and the Mac so both sides look like one single splash.
'use strict'
const TAU = Math.PI * 2
const mezcla = (a, b, k) => a + (b - a) * k
const lim = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v))
const suave = k => { k = lim(k); return k * k * (3 - 2 * k) }

// ---- Water swelling out of a screen edge ----
// borde: 'der' | 'izq'. y: centre. alto: half height. sale: how far it comes in, in pixels.
function perfil(yy, y, alto, sale, t, f) {
  const d = (yy - y) / alto, g = Math.exp(-d * d * 2.4)
  return sale * g * (1 + 0.07 * Math.sin(yy / alto * 9 + t * 5 + f) + 0.05 * Math.sin(yy / alto * 17 - t * 7 + f * 2))
}
function ola(c, W, { borde, y, alto, sale, t }, frente) {
  if (sale < 0.5) return
  const X = v => borde === 'der' ? W - v : v
  const capas = frente ? [[0.42, 1, 0.5, 2.1]] : [[1.25, 1.18, 0.22, 0], [1.08, 1.06, 0.5, 1.3], [0.92, 1, 0.92, 2.1]]
  for (const [ks, ka, alfa, f] of capas) {
    const s = sale * ks, a = alto * ka, y0 = y - a * 1.9, y1 = y + a * 1.9, paso = Math.max(3, a / 40)
    c.beginPath(); c.moveTo(X(-4), y0)
    for (let yy = y0; yy <= y1; yy += paso) c.lineTo(X(perfil(yy, y, a, s, t, f)), yy)
    c.lineTo(X(-4), y1); c.closePath()
    const g = c.createLinearGradient(X(0), 0, X(s * 1.1), 0)
    g.addColorStop(0, `rgba(0,56,140,${alfa})`); g.addColorStop(0.55, `rgba(0,107,224,${alfa * 0.95})`); g.addColorStop(1, `rgba(120,220,255,${alfa * 0.8})`)
    c.fillStyle = g; c.fill()
  }
  if (frente) return
  // Bright lip and light threads inside the water
  c.lineCap = 'round'
  for (let k = 0; k < 4; k++) {
    const s = sale * (0.92 - k * 0.2), a = alto * (1 - k * 0.13)
    c.beginPath()
    for (let yy = y - a * 1.35, i = 0; yy <= y + a * 1.35; yy += Math.max(3, a / 40), i++) { const x = X(perfil(yy, y, a, s, t, 2.1 + k)); i ? c.lineTo(x, yy) : c.moveTo(x, yy) }
    c.strokeStyle = `rgba(225,248,255,${k ? 0.2 - k * 0.04 : 0.85})`; c.lineWidth = Math.max(1, alto * (k ? 0.012 : 0.016)); c.stroke()
  }
}

// ---- Drops and bubbles ----
class Gotas {
  constructor() { this.g = []; this.a = [] }
  get vivas() { return this.g.length + this.a.length > 0 }
  salpica(x, y, dir, fuerza, n, tam) {
    for (let i = 0; i < n; i++) {
      const a = (Math.random() - 0.5) * 2.3, v = fuerza * (0.25 + Math.random() * 0.95)
      this.g.push({ x, y: y + (Math.random() - 0.5) * tam * 9, vx: Math.cos(a) * v * dir, vy: Math.sin(a) * v - fuerza * 0.28, r: tam * (0.25 + Math.random() ** 2), v: 0, m: 0.7 + Math.random() * 0.6 })
    }
  }
  burbuja(x, y, r) { if (this.g.length < 400) this.g.push({ x, y, vx: (Math.random() - 0.5) * 30, vy: -20 - Math.random() * 40, r, v: 0, m: 0.6 + Math.random() * 0.8, b: 1 }) }
  anillo(x, y, r) { this.a.push({ x, y, r, v: 0 }) }
  paso(dt, gravedad) {
    for (const p of this.g) { p.v += dt; if (p.b) { p.vx *= 0.98 } else p.vy += gravedad * dt; p.x += p.vx * dt; p.y += p.vy * dt }
    for (const a of this.a) a.v += dt
    this.g = this.g.filter(p => p.v < p.m); this.a = this.a.filter(a => a.v < 0.7)
  }
  dibuja(c) {
    for (const p of this.g) {
      const k = 1 - p.v / p.m
      if (p.b) { c.beginPath(); c.arc(p.x, p.y, p.r, 0, TAU); c.fillStyle = `rgba(90,190,255,${0.16 * k})`; c.fill(); c.strokeStyle = `rgba(215,245,255,${0.8 * k})`; c.lineWidth = Math.max(0.8, p.r * 0.16); c.stroke(); continue }
      const v = Math.hypot(p.vx, p.vy), est = 1 + Math.min(1.3, v / 900)
      c.save(); c.translate(p.x, p.y); c.rotate(Math.atan2(p.vy, p.vx))
      c.beginPath(); c.ellipse(0, 0, p.r * est, p.r / Math.sqrt(est), 0, 0, TAU); c.fillStyle = `rgba(20,130,240,${0.85 * Math.min(1, k * 2)})`; c.fill()
      c.beginPath(); c.arc(p.r * 0.3, -p.r * 0.3, p.r * 0.32, 0, TAU); c.fillStyle = `rgba(230,250,255,${0.9 * Math.min(1, k * 2)})`; c.fill(); c.restore()
    }
    for (const a of this.a) for (const d of [0, 0.12]) {
      const k = (a.v - d) / 0.58; if (k <= 0 || k >= 1) continue
      c.beginPath(); c.arc(a.x, a.y, a.r * (0.4 + 1.5 * (1 - (1 - k) ** 3)), 0, TAU); c.strokeStyle = `rgba(80,190,255,${(1 - k) * 0.9})`; c.lineWidth = 1 + 5 * (1 - k); c.stroke()
    }
  }
}

// ---- Zima: the real one. A filmed swim cycle, cut in slices that bend along any curve ----
// u runs from the nose (0) to the tip of the tail (1), as a fraction of her length. Sheets come from arte/recortar.py.
const HOJA = { w: 1280, h: 440, nariz: 1152, eje: 165, largo: 1140, columnas: 6 }      // cell measures in the original clip
const PATAS_U = -0.046, CABEZA_U = 0.3                                                  // front paws; head and arms do not bend
function hojaZima(src, cuadros) { const img = new Image(); img.src = src; img.decode().catch(() => {}); return { img, cuadros } }

// espina(d): point and direction of the path d pixels behind the nose → {x,y,tx,ty}. giro: roll around her spine (0 = upright going right).
// ciclo: how many swim cycles she has done so far (one cycle = one full stroke of the tail).
function zima(c, hoja, { espina, largo: L, giro, ciclo, alfa = 1 }) {
  const { img, cuadros } = hoja; if (!img.complete || !img.naturalWidth) return
  const cw = img.naturalWidth / HOJA.columnas, e = cw / HOJA.w, ch = HOJA.h * e, k = L / HOJA.largo
  const n = Math.floor((ciclo % 1 + 1) % 1 * cuadros) % cuadros, sx = n % HOJA.columnas * cw, sy = Math.floor(n / HOJA.columnas) * ch
  // Direction of each piece: a chord of the path, so she curves like an animal and not like a ribbon
  const rumbo = (u0, u1) => { const a = espina(u0 * L), b = espina(u1 * L); return Math.atan2(a.y - b.y, a.x - b.x) }
  const pieza = (c, vuelta, u0, u1, x, y, ang) => {   // x, y: where the front end (u0) of the slice goes
    const x1 = HOJA.nariz - u0 * HOJA.largo, x0 = Math.max(0, HOJA.nariz - u1 * HOJA.largo - 14), w = Math.min(HOJA.w, x1) - x0
    c.save(); c.translate(x, y); c.rotate(ang); c.scale(1, vuelta)
    c.drawImage(img, sx + x0 * e, sy, w * e, ch, -(x1 - x0) * k, -HOJA.eje * k, w * k, HOJA.h * k); c.restore()
  }
  const punta = -(HOJA.w - HOJA.nariz) / HOJA.largo, a0 = rumbo(PATAS_U, CABEZA_U), p = espina(PATAS_U * L), trozos = []
  let x = p.x - Math.cos(a0) * (CABEZA_U - PATAS_U) * L, y = p.y - Math.sin(a0) * (CABEZA_U - PATAS_U) * L
  trozos.push([punta, CABEZA_U, p.x + Math.cos(a0) * (PATAS_U - punta) * L, p.y + Math.sin(a0) * (PATAS_U - punta) * L, a0])
  const N = 36, du = (HOJA.nariz / HOJA.largo - CABEZA_U) / N
  let ang = a0
  for (let i = 0; i < N; i++) {
    const u = CABEZA_U + i * du, r = rumbo(u - 0.16, u + 0.16), d = Math.atan2(Math.sin(r - ang), Math.cos(r - ang))
    ang += lim(d, -0.07, 0.07)                        // a spine only bends so much
    trozos.push([u, u + du, x, y, ang]); x -= Math.cos(ang) * du * L; y -= Math.sin(ang) * du * L
  }
  trozos.reverse()                                    // tail first, so every joint is covered by the piece in front
  // Her body is round: while she rolls it stays thick and one side of her melts into the other
  const cg = Math.cos(giro), grueso = 0.74 + 0.26 * Math.abs(cg), k2 = suave((cg + 0.8) / 1.6)
  const lado = (signo, a) => {
    if (a < 0.01) return
    if (a * alfa > 0.99) { c.save(); c.imageSmoothingQuality = 'high'; for (const t of trozos) pieza(c, signo * grueso, ...t); c.restore(); return }
    const m = c.getTransform(), o = zima.lienzo ??= document.createElement('canvas'), q = o.getContext('2d')
    if (o.width !== c.canvas.width || o.height !== c.canvas.height) { o.width = c.canvas.width; o.height = c.canvas.height } else { q.setTransform(1, 0, 0, 1, 0, 0); q.clearRect(0, 0, o.width, o.height) }
    q.setTransform(m); for (const t of trozos) pieza(q, signo * grueso, ...t)
    c.save(); c.setTransform(1, 0, 0, 1, 0, 0); c.globalAlpha = a * alfa; c.drawImage(o, 0, 0); c.restore()
  }
  if (k2 > 0.5) { lado(-1, lim(2 - 2 * k2)); lado(1, 1) } else { lado(1, lim(2 * k2)); lado(-1, 1) }
}
const recta = (x, y, ang) => { const tx = Math.cos(ang), ty = Math.sin(ang); return d => ({ x: x - tx * d, y: y - ty * d, tx, ty }) }

function foto(c, img, x, y, w, h, ang, alfa = 1) {
  c.save(); c.globalAlpha = alfa; c.translate(x, y); c.rotate(ang)
  const b = Math.max(1.5, Math.min(w, h) * 0.035), r = Math.min(w, h) * 0.07
  c.shadowColor = 'rgba(0,20,60,.45)'; c.shadowBlur = h * 0.12; c.shadowOffsetY = h * 0.04
  c.fillStyle = '#fff'; c.beginPath(); c.roundRect(-w / 2 - b, -h / 2 - b, w + 2 * b, h + 2 * b, r + b); c.fill(); c.shadowColor = 'transparent'
  c.beginPath(); c.roundRect(-w / 2, -h / 2, w, h, r); c.clip(); c.drawImage(img, -w / 2, -h / 2, w, h); c.restore()
}
