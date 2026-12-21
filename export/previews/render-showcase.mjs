#!/usr/bin/env node
import { readFile, writeFile, unlink } from "node:fs/promises";
import { execFile } from "node:child_process";
import { promisify } from "node:util";
import { resolve } from "node:path";
import vm from "node:vm";

const execFileAsync = promisify(execFile);

const NODE_TYPES = [
  "Button", "Capsule", "Chart", "Circle", "Divider", "Dots", "Ellipse",
  "Gauge", "Grid", "GridRow", "Group", "HStack", "Header", "Icon",
  "Image", "Link", "List", "Path", "Progress", "Rectangle",
  "RoundedRectangle", "Spacer", "Text", "Toggle", "VStack", "ZStack",
];

function isPropsObj(v) {
  return v !== null && typeof v === "object" && !Array.isArray(v) && !v.__node && !("date" in v) && !("timerInterval" in v);
}

function flattenChildren(arr) {
  const out = [];
  for (const item of arr) {
    if (item === null || item === false || item === undefined) continue;
    if (Array.isArray(item)) out.push(...flattenChildren(item));
    else if (typeof item === "string" || typeof item === "number") {
      out.push({ __node: true, type: "Text", props: {}, text: String(item), children: [] });
    } else if (item && item.__node) {
      out.push(item);
    }
  }
  return out;
}

function makeNodeFn(type) {
  return (...args) => {
    if (type === "Text") {
      const first = args[0];
      const props = isPropsObj(args[1]) ? args[1] : {};
      if (first && typeof first === "object" && ("date" in first || "timerInterval" in first)) {
        return { __node: true, type, props, liveText: first, children: [] };
      }
      return { __node: true, type, props, text: first === undefined || first === null ? "" : String(first), children: [] };
    }
    if (type === "Icon" || type === "Image") {
      const source = typeof args[0] === "string" ? args[0] : "";
      const props = isPropsObj(args[1]) ? args[1] : {};
      return { __node: true, type, source, props, children: [] };
    }
    if (type === "Link") {
      const url = typeof args[0] === "string" ? args[0] : "";
      const rest = args.slice(1);
      const props = isPropsObj(rest[0]) ? rest.shift() : {};
      return { __node: true, type, url, props, children: flattenChildren(rest) };
    }
    let props = {};
    let childArgs = args;
    if (args.length > 0 && isPropsObj(args[0])) {
      props = args[0];
      childArgs = args.slice(1);
    }
    return { __node: true, type, props, children: flattenChildren(childArgs) };
  };
}

function loadWidget(src, filename) {
  const sandbox = {
    Math, Date, Number, String, Boolean, Array, Object, JSON, encodeURIComponent,
    console: { log() {}, warn() {}, error() {} },
    storage: { get(_k, fb) { return fb; }, set() {} },
  };
  for (const t of NODE_TYPES) sandbox[t] = makeNodeFn(t);
  const ctx = vm.createContext(sandbox);
  vm.runInContext(src + "\n;globalThis.__widget = widget;", ctx, { filename });
  return sandbox.__widget;
}

function hexToRgba(hex, extraOpacity = 1) {
  let h = hex.replace("#", "").trim();
  if (h.length === 3) h = h.split("").map((c) => c + c).join("");
  let r = 255, g = 255, b = 255, a = 1;
  if (h.length === 6) {
    r = parseInt(h.slice(0, 2), 16);
    g = parseInt(h.slice(2, 4), 16);
    b = parseInt(h.slice(4, 6), 16);
  } else if (h.length === 8) {
    r = parseInt(h.slice(0, 2), 16);
    g = parseInt(h.slice(2, 4), 16);
    b = parseInt(h.slice(4, 6), 16);
    a = parseInt(h.slice(6, 8), 16) / 255;
  }
  const finalA = Math.max(0, Math.min(1, a * extraOpacity));
  return "rgba(" + r + "," + g + "," + b + "," + finalA.toFixed(3) + ")";
}

function resolveColor(c, mode, extraOpacity = 1, tinted = false, isAccentable = false) {
  if (!c) return null;
  if (tinted) {
    // In iOS 27 Tinted / Liquid Glass mode, monochrome frosted luminance + tinted accentable highlights
    const tintHex = "#FFE3A3"; // warm winter-solstice champagne gold tint
    if (typeof c === "string" && (c === "#0D101B" || c === "#09101F" || c === "#0B0D1D" || c === "#070B16")) {
      return "rgba(18, 15, 10, 0.94)";
    }
    if (isAccentable) return hexToRgba(tintHex, extraOpacity);
    if (typeof c === "string") {
      if (c === "#0D101B" || c === "#09101F" || c === "#0B0D1D" || c === "#070B16") {
        return "rgba(18, 16, 12, 0.92)";
      }
      if (c.startsWith("#FFFFFF")) {
        const op = c.length === 9 ? parseInt(c.slice(7, 9), 16) / 255 : 0.14;
        return hexToRgba("#FFECC2", Math.min(0.32, op * 1.15) * extraOpacity);
      }
      if (c.startsWith("#FDE68A")) return hexToRgba("#FFECC2", 0.28 * extraOpacity);
      if (c === "#FAF7F2" || c === "#F8FAFC" || c === "#FFFBEB" || c === "#F5F3FF") {
        return hexToRgba("#FFF6E5", 0.94 * extraOpacity);
      }
      if (c === "#D6CECA" || c === "#CBD5E1" || c === "#C7D2FE") {
        return hexToRgba("#F5DFB8", 0.78 * extraOpacity);
      }
      if (c === "#A69BA4" || c === "#94A3B8" || c === "#8BA3C0") {
        return hexToRgba("#E6CCA0", 0.58 * extraOpacity);
      }
      return hexToRgba(tintHex, 0.85 * extraOpacity);
    }
    if (typeof c === "object") {
      if ("light" in c || "dark" in c) {
        return resolveColor(c.dark ?? c.light, mode, extraOpacity, tinted, isAccentable);
      }
      if ("color" in c) {
        return resolveColor(c.color, mode, (c.opacity ?? 1) * extraOpacity, tinted, isAccentable);
      }
    }
    return null;
  }

  if (typeof c === "string") {
    if (c === "secondary") return "rgba(255,255,255,0.65)";
    if (c.startsWith("#")) return hexToRgba(c, extraOpacity);
    return c;
  }
  if (typeof c === "object") {
    if ("light" in c || "dark" in c) {
      return resolveColor(mode === "dark" ? (c.dark ?? c.light) : (c.light ?? c.dark), mode, extraOpacity, false, false);
    }
    if ("color" in c) {
      return resolveColor(c.color, mode, (c.opacity ?? 1) * extraOpacity, false, false);
    }
  }
  return null;
}

function esc(s) {
  return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
}

function weightNum(w) {
  const map = { ultraLight: 200, thin: 200, light: 300, regular: 400, medium: 500, semibold: 600, bold: 700, heavy: 800, black: 900 };
  return map[w] ?? (typeof w === "number" ? w : 400);
}

function paddingCss(p) {
  if (p === undefined || p === null) return "";
  if (typeof p === "number") return "padding:" + p + "px;";
  const t = p.top ?? p.vertical ?? 0;
  const r = p.trailing ?? p.right ?? p.horizontal ?? 0;
  const b = p.bottom ?? p.vertical ?? 0;
  const l = p.leading ?? p.left ?? p.horizontal ?? 0;
  return "padding:" + t + "px " + r + "px " + b + "px " + l + "px;";
}

function iconSvg(name, size, color) {
  const s = size || 16;
  const c = color || "#FFFFFF";
  const attrs = 'width="' + s + '" height="' + s + '" viewBox="0 0 24 24" fill="none" stroke="' + c + '" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" style="display:block;flex-shrink:0;"';
  switch (name) {
    case "sun":
      return "<svg " + attrs + '><circle cx="12" cy="12" r="4.5" fill="' + c + '"/><path d="M12 2v2.5M12 19.5V22M4.93 4.93l1.77 1.77M17.3 17.3l1.77 1.77M2 12h2.5M19.5 12H22M4.93 19.07l1.77-1.77M17.3 6.7l1.77-1.77"/></svg>';
    case "cloud-sun":
      return "<svg " + attrs + '><path d="M12 3v2M5.6 5.6l1.4 1.4M18.4 5.6L17 7M12 7a4 4 0 0 1 3.7 2.5"/><path d="M16 19H7a4 4 0 0 1-.5-7.97A5 5 0 0 1 16.3 11H16a3.5 3.5 0 0 1 0 7Z" fill="' + c + '" fill-opacity="0.22"/></svg>';
    case "cloud":
      return "<svg " + attrs + '><path d="M17.5 19H7a4.5 4.5 0 0 1-.5-8.97A5.5 5.5 0 0 1 17.3 11h.2a3.5 3.5 0 0 1 0 7Z" fill="' + c + '" fill-opacity="0.22"/></svg>';
    case "wind":
      return "<svg " + attrs + '><path d="M3 8h11a2.5 2.5 0 1 0-2.5-2.5"/><path d="M3 12h15a2.5 2.5 0 1 1-2.5 2.5"/><path d="M3 16h7a2 2 0 1 1-2 2"/></svg>';
    case "drop":
      return "<svg " + attrs + '><path d="M12 3s6 6.5 6 11a6 6 0 1 1-12 0c0-4.5 6-11 6-11Z" fill="' + c + '" fill-opacity="0.22"/></svg>';
    case "sun-horizon":
      return "<svg " + attrs + '><path d="M12 5v2M5.6 8.6l1.4 1.4M18.4 8.6L17 10M3 16h18M7 16a5 5 0 0 1 10 0"/></svg>';
    case "arrow-counter-clockwise":
      return "<svg " + attrs + '><path d="M3 12a9 9 0 1 0 3-6.7L3 8"/><path d="M3 3v5h5"/></svg>';
    default:
      return "<svg " + attrs + '><circle cx="12" cy="12" r="5"/></svg>';
  }
}

function commonStyles(p, mode, tinted, { inRow = false } = {}) {
  const s = [];
  if (typeof p.width === "number") s.push("width:" + p.width + "px;flex-shrink:0;");
  else if (p.maxWidth === "infinity") s.push(inRow ? "flex:1 1 0%;min-width:0;" : "width:100%;");
  if (typeof p.height === "number") s.push("height:" + p.height + "px;flex-shrink:0;");
  else if (p.maxHeight === "infinity") s.push("height:100%;flex:1 1 0%;min-height:0;");
  if (p.padding !== undefined) s.push(paddingCss(p.padding));
  if (p.background) {
    const bg = resolveColor(p.background, mode, 1, tinted, Boolean(p.accentable));
    if (bg) s.push("background:" + bg + ";");
  }
  if (p.clip === "capsule") s.push("border-radius:9999px;");
  else if (p.clip === "circle") s.push("border-radius:50%;");
  else if (typeof p.cornerRadius === "number") s.push("border-radius:" + p.cornerRadius + "px;");
  if (p.border) {
    const bc = resolveColor(p.border.color, mode, 1, tinted, Boolean(p.accentable)) || "rgba(255,255,255,0.18)";
    s.push("border:" + (p.border.width ?? 1) + "px solid " + bc + ";");
  }
  if (typeof p.opacity === "number") s.push("opacity:" + p.opacity + ";");
  return s.join("");
}

let svgUid = 0;

function renderNode(node, mode, tinted, inZStack = false, inRow = false, zIndex = 0) {
  if (!node) return "";
  const p = node.props || {};
  const zItem = inZStack ? "grid-area:1/1;z-index:" + zIndex + ";" : "";

  switch (node.type) {
    case "Button":
    case "Group": {
      const inner = node.children.map((ch) => renderNode(ch, mode, tinted, false, false)).join("");
      const flexW = node.children[0]?.props?.maxWidth === "infinity" ? "width:100%;" : "";
      return '<div style="display:flex;align-items:center;justify-content:center;' + flexW + commonStyles(p, mode, tinted, { inRow }) + zItem + '">' + inner + "</div>";
    }

    case "VStack": {
      const alignMap = { leading: "flex-start", trailing: "flex-end", center: "center" };
      const align = alignMap[p.align] ?? "center";
      const gap = typeof p.spacing === "number" ? p.spacing : 6;
      const children = node.children.map((ch) => renderNode(ch, mode, tinted, false, false)).join("");
      return '<div style="display:flex;flex-direction:column;align-items:' + align + ";justify-content:center;gap:" + gap + "px;box-sizing:border-box;" + commonStyles(p, mode, tinted, { inRow }) + zItem + '">' + children + "</div>";
    }

    case "HStack": {
      const alignMap = { top: "flex-start", bottom: "flex-end", center: "center", firstTextBaseline: "baseline", lastTextBaseline: "baseline" };
      const align = alignMap[p.align] ?? "center";
      const gap = typeof p.spacing === "number" ? p.spacing : 6;
      const children = node.children.map((ch) => renderNode(ch, mode, tinted, false, true)).join("");
      return '<div style="display:flex;flex-direction:row;align-items:' + align + ";justify-content:flex-start;gap:" + gap + "px;box-sizing:border-box;" + commonStyles(p, mode, tinted, { inRow }) + zItem + '">' + children + "</div>";
    }

    case "ZStack": {
      const children = node.children.map((ch, idx) => renderNode(ch, mode, tinted, true, false, idx + 1)).join("");
      return '<div style="display:grid;place-items:center;grid-template-columns:minmax(0,1fr);grid-template-rows:minmax(0,1fr);position:relative;box-sizing:border-box;' + commonStyles(p, mode, tinted, { inRow }) + zItem + '">' + children + "</div>";
    }

    case "Spacer": {
      const minL = typeof p.minLength === "number" ? p.minLength : 0;
      return '<div style="flex:1 1 0%;min-width:' + minL + "px;min-height:" + minL + 'px;"></div>';
    }

    case "Text": {
      const fs = typeof p.font === "number" ? p.font : 15;
      const fw = weightNum(p.weight);
      const col = resolveColor(p.color, mode, 1, tinted, Boolean(p.accentable)) || "#F8FAFC";
      const tt = p.textCase === "uppercase" ? "text-transform:uppercase;letter-spacing:0.07em;" : "";
      const fvn = p.monospacedDigit ? "font-variant-numeric:tabular-nums;" : "";
      const ws = p.lineLimit === 1 ? "white-space:nowrap;overflow:hidden;text-overflow:ellipsis;" : "";
      const flexShrink = p.fixedSize ? "flex-shrink:0;" : "";
      const lh = fs >= 40 ? "0.94" : "1.14";
      const ls = fs >= 40 ? "letter-spacing:-0.04em;" : "";
      return '<span style="font-size:' + fs + "px;font-weight:" + fw + ";line-height:" + lh + ";" + ls + "color:" + col + ";" + tt + fvn + ws + flexShrink + "box-sizing:border-box;" + commonStyles(p, mode, tinted, { inRow }) + zItem + '">' + esc(node.text) + "</span>";
    }

    case "Icon": {
      const fs = typeof p.font === "number" ? p.font : 16;
      const col = resolveColor(p.color, mode, 1, tinted, Boolean(p.accentable)) || "#FFFFFF";
      const svg = iconSvg(node.source, fs, col);
      const wrap = commonStyles(p, mode, tinted, { inRow });
      return '<div style="display:flex;align-items:center;justify-content:center;flex-shrink:0;box-sizing:border-box;' + wrap + zItem + '">' + svg + "</div>";
    }

    case "Circle": {
      const w = p.width ?? 8;
      const h = p.height ?? w;
      const fill = resolveColor(p.fill, mode, 1, tinted, Boolean(p.accentable)) || "none";
      return '<svg width="' + w + '" height="' + h + '" viewBox="0 0 ' + w + " " + h + '" style="display:block;flex-shrink:0;' + zItem + '"><circle cx="' + (w / 2) + '" cy="' + (h / 2) + '" r="' + (w / 2) + '" fill="' + fill + '"/></svg>';
    }

    case "Path": {
      const cmds = (p.d || []).map((seg) => {
        const [op, ...nums] = seg;
        return op + (nums.length ? " " + nums.map((n) => (Number(n) * 100).toFixed(2)).join(" ") : "");
      }).join(" ");
      const fill = resolveColor(p.fill, mode, 1, tinted, Boolean(p.accentable)) || "none";
      const stroke = resolveColor(p.stroke, mode, 1, tinted, Boolean(p.accentable)) || "none";
      const lw = p.lineWidth ?? 2;
      const dash = Array.isArray(p.dash) ? 'stroke-dasharray="' + p.dash.join(" ") + '"' : "";
      const hStyle = p.height ? "height:" + p.height + "px;" : "height:100%;";
      const glow = (p.accentable && !tinted) ? "filter:drop-shadow(0 0 4px rgba(251,191,36,0.55));" : "";
      return '<svg viewBox="0 0 100 100" preserveAspectRatio="none" style="display:block;overflow:visible;width:100%;' + hStyle + "align-self:stretch;justify-self:stretch;" + glow + zItem + '"><path d="' + cmds + '" fill="' + fill + '" stroke="' + stroke + '" stroke-width="' + lw + '" stroke-linecap="round" stroke-linejoin="round" vector-effect="non-scaling-stroke" ' + dash + "/></svg>";
    }

    case "Chart": {
      const data = Array.isArray(p.data) ? p.data : [];
      const vals = data.map((d) => Number(d?.y ?? d ?? 0));
      const maxV = Math.max(...vals) + 1.5;
      const minV = Math.min(...vals) - 1.5;
      const span = Math.max(1, maxV - minV);
      const col = resolveColor(p.color, mode, 1, tinted, Boolean(p.accentable)) || "#FBBF24";
      const h = p.height ?? 48;
      const id = "cg" + (++svgUid);
      const pts = vals.map((v, i) => [
        vals.length > 1 ? (i / (vals.length - 1)) * 100 : 50,
        92 - ((v - minV) / span) * 80,
      ]);
      let lineD = "M " + pts[0][0].toFixed(2) + " " + pts[0][1].toFixed(2);
      for (let i = 1; i < pts.length; i++) {
        const [x0, y0] = pts[i - 1];
        const [x1, y1] = pts[i];
        const mx = (x0 + x1) / 2;
        lineD += " C " + mx.toFixed(2) + " " + y0.toFixed(2) + ", " + mx.toFixed(2) + " " + y1.toFixed(2) + ", " + x1.toFixed(2) + " " + y1.toFixed(2);
      }
      const areaD = lineD + " L 100 100 L 0 100 Z";
      const fillFrom = tinted ? "rgba(255,227,163,0.26)" : (resolveColor(p.color, mode, 0.30, false, false) || "rgba(56,189,248,0.30)");
      const fillTo = "rgba(0,0,0,0)";
      return '<svg viewBox="0 0 100 100" preserveAspectRatio="none" style="display:block;overflow:visible;width:100%;height:' + h + "px;flex-shrink:0;" + zItem + '"><defs><linearGradient id="' + id + '" x1="0" y1="0" x2="0" y2="1"><stop offset="0%" stop-color="' + fillFrom + '"/><stop offset="100%" stop-color="' + fillTo + '"/></linearGradient></defs><path d="' + areaD + '" fill="url(#' + id + ')"/><path d="' + lineD + '" fill="none" stroke="' + col + '" stroke-width="' + (p.lineWidth ?? 2.4) + '" stroke-linecap="round" stroke-linejoin="round" vector-effect="non-scaling-stroke"/></svg>';
    }

    case "Gauge": {
      const min = Number(p.min ?? 0);
      const max = Number(p.max ?? 1);
      const val = Number(p.value ?? 0);
      const share = Math.max(0, Math.min(1, (val - min) / Math.max(0.001, max - min)));
      const size = p.width ?? 50;
      const lw = 5;
      const r = (size - lw) / 2;
      const circ = 2 * Math.PI * r;
      const col = resolveColor(p.tint || p.color, mode, 1, tinted, Boolean(p.accentable)) || "#FBBF24";
      return '<div style="position:relative;width:' + size + "px;height:" + size + "px;display:grid;place-items:center;flex-shrink:0;" + zItem + '"><svg width="' + size + '" height="' + size + '" viewBox="0 0 ' + size + " " + size + '"><circle cx="' + (size / 2) + '" cy="' + (size / 2) + '" r="' + r + '" fill="none" stroke="rgba(255,255,255,0.14)" stroke-width="' + lw + '"/><circle cx="' + (size / 2) + '" cy="' + (size / 2) + '" r="' + r + '" fill="none" stroke="' + col + '" stroke-width="' + lw + '" stroke-linecap="round" stroke-dasharray="' + (share * circ).toFixed(2) + " " + circ.toFixed(2) + '" transform="rotate(-90 ' + (size / 2) + " " + (size / 2) + ')"/></svg><span style="position:absolute;font-size:12px;font-weight:700;color:' + (tinted ? "#FFF6E5" : "#FFFFFF") + ';">' + esc(p.valueLabel ?? "") + "</span></div>";
    }

    default:
      return "";
  }
}

function renderWidgetFrame(widget, family, width, height, lens, baseNow, tinted) {
  const state = structuredClone(widget.initialState || {});
  state.lens = lens;
  const ctx = {
    state,
    now: baseNow,
    family,
    width,
    height,
    timeZone: "America/Chicago",
    locale: "en-US",
    units: { temperature: "fahrenheit", system: "us", hours: 12 },
    loadError: null,
    isTap: false,
    isPreview: true,
  };
  const root = widget.render(ctx);
  const innerHtml = renderNode(root, "dark", tinted, false, false);

  const frameBg = tinted
    ? "linear-gradient(145deg, rgba(255,236,194,0.16) 0%, rgba(42,34,24,0.44) 55%, rgba(20,16,12,0.58) 100%)"
    : "radial-gradient(circle at 80% 88%, rgba(245,158,11,0.28) 0%, rgba(245,158,11,0.06) 42%, transparent 70%), linear-gradient(148deg, #0D1326 0%, #1C213E 52%, #3B263B 100%)";

  const frameBorder = tinted
    ? "inset 0 1px 0 rgba(255,245,220,0.42), inset 0 -1px 0 rgba(255,230,180,0.12), 0 0 0 1px rgba(255,235,195,0.26), 0 22px 48px rgba(0,0,0,0.55)"
    : "inset 0 1px 0 rgba(255,255,255,0.24), inset 0 -1px 0 rgba(255,255,255,0.05), 0 0 0 1px rgba(255,255,255,0.12), 0 22px 52px rgba(0,0,0,0.62)";

  const backdrop = tinted ? "backdrop-filter:blur(26px) saturate(135%);-webkit-backdrop-filter:blur(26px) saturate(135%);" : "";

  return '<div style="width:' + width + "px;height:" + height + "px;border-radius:24px;background:" + frameBg + ";" + backdrop + "padding:14px;box-sizing:border-box;overflow:hidden;position:relative;box-shadow:" + frameBorder + ';display:flex;">' + innerHtml + "</div>";
}

async function renderShowcase(widget, outPng, tinted) {
  const baseNow = new Date("2026-12-21T15:25:00-06:00").getTime(); // Winter Solstice Golden Hour
  const smallHtml = renderWidgetFrame(widget, "small", 162, 162, "atmosphere", baseNow, tinted);
  const mediumHtml = renderWidgetFrame(widget, "medium", 342, 162, "solar", baseNow, tinted);
  const largeHtml = renderWidgetFrame(widget, "large", 342, 358, "atmosphere", baseNow, tinted);

  const pageBg = tinted
    ? "radial-gradient(circle at 20% 25%, #3B2B1C 0%, #1F1813 42%, #0E0B09 100%)"
    : "radial-gradient(circle at 18% 18%, #1C203B 0%, #0E101C 52%, #07080E 100%)";

  const orb1 = tinted ? "rgba(255,212,130,0.24)" : "rgba(56,189,248,0.18)";
  const orb2 = tinted ? "rgba(245,158,11,0.22)" : "rgba(251,191,36,0.16)";
  const subtitle = tinted
    ? "iOS 27 Tinted · Liquid Glass Mode (Accented Monochrome)"
    : "iOS 27 Full Color · Liquid Glass Showcase (Winter Solstice)";
  const badgeText = tinted ? "TINTED GLASS" : "FULL COLOR";
  const badgeBg = tinted ? "rgba(255,227,163,0.16)" : "rgba(251,191,36,0.15)";
  const badgeCol = tinted ? "#FFE3A3" : "#FBBF24";

  const html = `<!doctype html>
<html>
<head>
<meta charset="utf-8" />
<style>
  * { box-sizing: border-box; margin: 0; padding: 0; }
  body {
    width: 820px;
    height: 510px;
    background: ${pageBg};
    font-family: -apple-system, BlinkMacSystemFont, "SF Pro Display", "SF Pro Text", "Inter", system-ui, sans-serif;
    color: #F8FAFC;
    display: flex;
    flex-direction: column;
    padding: 30px 42px;
    position: relative;
    overflow: hidden;
    -webkit-font-smoothing: antialiased;
  }
  .orb {
    position: absolute;
    border-radius: 50%;
    filter: blur(65px);
    pointer-events: none;
    z-index: 0;
  }
  .orb-1 { width: 320px; height: 320px; left: -60px; top: 90px; background: ${orb1}; }
  .orb-2 { width: 360px; height: 360px; right: -40px; bottom: -80px; background: ${orb2}; }
  .content { position: relative; z-index: 1; display: flex; flex-direction: column; height: 100%; }
  .header {
    display: flex;
    align-items: center;
    justify-content: space-between;
    margin-bottom: 22px;
  }
  .title-wrap { display: flex; align-items: center; gap: 10px; }
  .title { font-size: 21px; font-weight: 700; letter-spacing: -0.025em; color: #F8FAFC; }
  .badge {
    font-size: 10px; font-weight: 700; letter-spacing: 0.08em;
    padding: 4px 9px; border-radius: 999px;
    background: ${badgeBg}; color: ${badgeCol};
    border: 1px solid rgba(255,255,255,0.14);
  }
  .subtitle { font-size: 11.5px; font-weight: 600; letter-spacing: 0.06em; text-transform: uppercase; color: rgba(255,255,255,0.58); }
  .stage { display: flex; gap: 34px; align-items: flex-start; }
  .left-col { display: flex; flex-direction: column; gap: 22px; }
  .slot { display: flex; flex-direction: column; gap: 8px; }
  .label { font-size: 10.5px; font-weight: 600; letter-spacing: 0.07em; text-transform: uppercase; color: rgba(255,255,255,0.55); }
</style>
</head>
<body>
  <div class="orb orb-1"></div>
  <div class="orb orb-2"></div>
  <div class="content">
    <div class="header">
      <div class="title-wrap">
        <div class="title">Solstice Horizon</div>
        <div class="badge">${badgeText}</div>
      </div>
      <div class="subtitle">${subtitle}</div>
    </div>
    <div class="stage">
      <div class="left-col">
        <div class="slot">
          <div class="label">Small · 162×162 · Atmosphere</div>
          ${smallHtml}
        </div>
        <div class="slot">
          <div class="label">Medium · 342×162 · Solar Arc Lens</div>
          ${mediumHtml}
        </div>
      </div>
      <div class="slot">
        <div class="label">Large · 342×358 · Full Telemetry</div>
        ${largeHtml}
      </div>
    </div>
  </div>
</body>
</html>`;

  const tmpHtml = "/tmp/solstice-preview-" + Date.now() + "-" + Math.random().toString(36).slice(2) + ".html";
  await writeFile(tmpHtml, html, "utf8");
  try {
    await execFileAsync("/usr/bin/google-chrome", [
      "--headless=new",
      "--no-sandbox",
      "--disable-gpu",
      "--hide-scrollbars",
      "--force-device-scale-factor=2",
      "--window-size=820,510",
      "--screenshot=" + resolve(outPng),
      "file://" + tmpHtml,
    ], { timeout: 25000 });
  } finally {
    await unlink(tmpHtml).catch(() => {});
  }
  console.log("Rendered:", resolve(outPng));
}

async function main() {
  const widgetPath = "/workspace/CoreOS-SolsticeHorizon/claude-widget/widget.js";
  const src = await readFile(widgetPath, "utf8");
  const widget = loadWidget(src, widgetPath);
  await renderShowcase(widget, "/workspace/CoreOS-SolsticeHorizon/previews/solstice-horizon-fullcolor.png", false);
  await renderShowcase(widget, "/workspace/CoreOS-SolsticeHorizon/previews/solstice-horizon-tinted.png", true);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
