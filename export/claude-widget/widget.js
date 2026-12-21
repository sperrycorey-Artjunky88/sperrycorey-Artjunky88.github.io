// Solstice Horizon — Claude iOS Widget (layout v2)
// Plain ES2022 JavaScript for Claude's JavaScriptCore widget engine.
// Live Open-Meteo atmospheric + US AQI data with deterministic Winter Solstice fallback.

const LAT = 39.0997;
const LON = -94.5786;
const CITY = "Kansas City";
const TZ = "America/Chicago";

const LENSES = [
  { id: "atmosphere", label: "ATMOS", title: "Atmosphere" },
  { id: "solar", label: "SOLAR", title: "Solar Arc" },
  { id: "airWind", label: "AIR", title: "Air & Wind" },
];

const PALETTES = {
  dawn: {
    bg: { light: "#161B38", dark: "#0B1026" },
    surface: { light: "#FFFFFF1A", dark: "#FFFFFF14" },
    border: { light: "#FFFFFF38", dark: "#FFFFFF28" },
    pill: { light: "#FFFFFF1F", dark: "#FFFFFF17" },
    accent: "#FFB07C",
    accent2: "#7DD3FC",
    text: "#F8FAFC",
    secondary: "#CBD5E1",
    tertiary: "#94A3B8",
    onAccent: "#09101F",
  },
  day: {
    bg: { light: "#102544", dark: "#091428" },
    surface: { light: "#FFFFFF18", dark: "#FFFFFF12" },
    border: { light: "#FFFFFF36", dark: "#FFFFFF26" },
    pill: { light: "#FFFFFF1C", dark: "#FFFFFF16" },
    accent: "#38BDF8",
    accent2: "#FBBF24",
    text: "#F8FAFC",
    secondary: "#CBD5E1",
    tertiary: "#8BA3C0",
    onAccent: "#09101F",
  },
  golden: {
    bg: { light: "#24213F", dark: "#0F1326" },
    surface: { light: "#FFFFFF18", dark: "#FFFFFF14" },
    border: { light: "#FDE68A45", dark: "#FDE68A36" },
    pill: { light: "#FFFFFF1C", dark: "#FFFFFF16" },
    accent: "#FBBF24",
    accent2: "#38BDF8",
    text: "#FAF7F2",
    secondary: "#D6CECA",
    tertiary: "#A69BA4",
    onAccent: "#0D101B",
  },
  dusk: {
    bg: { light: "#181B3A", dark: "#070B1A" },
    surface: { light: "#FFFFFF18", dark: "#FFFFFF12" },
    border: { light: "#C4B5FD38", dark: "#FFFFFF24" },
    pill: { light: "#FFFFFF1C", dark: "#FFFFFF16" },
    accent: "#C4B5FD",
    accent2: "#38BDF8",
    text: "#F5F3FF",
    secondary: "#C7D2FE",
    tertiary: "#8E97BA",
    onAccent: "#0B0D1D",
  },
  night: {
    bg: { light: "#0D1328", dark: "#05070F" },
    surface: { light: "#FFFFFF14", dark: "#FFFFFF10" },
    border: { light: "#FFFFFF2E", dark: "#FFFFFF22" },
    pill: { light: "#FFFFFF18", dark: "#FFFFFF14" },
    accent: "#7DD3FC",
    accent2: "#A78BFA",
    text: "#F8FAFC",
    secondary: "#BCC7DC",
    tertiary: "#7C8BA6",
    onAccent: "#070B16",
  },
};

function clamp(v, lo, hi) {
  return Math.max(lo, Math.min(hi, v));
}

function cardinalFromDeg(deg) {
  const dirs = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"];
  const norm = (((Number(deg) || 0) % 360) + 360) % 360;
  return dirs[Math.floor((norm + 22.5) / 45) % 8];
}

function aqiCategory(aqi) {
  if (aqi < 51) return "Good";
  if (aqi < 101) return "Mod";
  if (aqi < 151) return "Sens";
  if (aqi < 201) return "Unhealthy";
  return "Hazard";
}

function uvCategory(uv) {
  if (uv < 3) return "Low";
  if (uv < 6) return "Mod";
  if (uv < 8) return "High";
  if (uv < 11) return "V.High";
  return "Extreme";
}

function weatherMeta(code, isDay) {
  switch (Number(code)) {
    case 0:
      return isDay
        ? { label: "Clear & Crisp", icon: "sun" }
        : { label: "Clear Sky", icon: "moon" };
    case 1:
    case 2:
      return isDay
        ? { label: "Partly Clear", icon: "cloud-sun" }
        : { label: "Partly Cloudy", icon: "moon" };
    case 3:
      return { label: "Overcast", icon: "cloud" };
    case 45:
    case 48:
      return { label: "Freezing Fog", icon: "cloud-fog" };
    case 51:
    case 53:
    case 55:
    case 56:
    case 57:
      return { label: "Light Drizzle", icon: "drop" };
    case 61:
    case 63:
    case 65:
    case 66:
    case 67:
    case 80:
    case 81:
    case 82:
      return { label: "Rain", icon: "cloud-rain" };
    case 71:
    case 73:
    case 75:
    case 77:
    case 85:
    case 86:
      return { label: "Snow", icon: "cloud-snow" };
    case 95:
    case 96:
    case 99:
      return { label: "Storms", icon: "cloud-lightning" };
    default:
      return isDay
        ? { label: "Clear", icon: "sun" }
        : { label: "Clear Night", icon: "moon" };
  }
}

function computePhase(nowMs, srMs, ssMs) {
  const s = nowMs / 1000;
  const sr = srMs / 1000;
  const ss = ssMs / 1000;
  if (s < sr - 2400) return { key: "night", label: "NIGHT" };
  if (s < sr + 2700) return { key: "dawn", label: "DAWN" };
  if (s < ss - 4200) return { key: "day", label: "DAYLIGHT" };
  if (s < ss + 900) return { key: "golden", label: "GOLDEN HOUR" };
  if (s < ss + 3300) return { key: "dusk", label: "TWILIGHT" };
  return { key: "night", label: "NIGHT" };
}

function formatShortTime(isoOrMs) {
  if (typeof isoOrMs === "string" && isoOrMs.includes("T")) {
    const hm = isoOrMs.split("T")[1] || "12:00";
    const parts = hm.split(":");
    const hh = Number(parts[0]);
    const mm = String(parts[1] || "00").slice(0, 2);
    const h12 = hh % 12 === 0 ? 12 : hh % 12;
    const ampm = hh >= 12 ? "p" : "a";
    return h12 + ":" + mm + ampm;
  }
  const d = new Date(isoOrMs);
  return d.toLocaleTimeString("en-US", {
    timeZone: TZ,
    hour: "numeric",
    minute: "2-digit",
  }).replace(" AM", "a").replace(" PM", "p");
}

function parseLocalIsoMs(isoStr) {
  if (!isoStr || typeof isoStr !== "string") return null;
  const m = isoStr.match(/^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})/);
  if (!m) return null;
  return Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3]), Number(m[4]) + 6, Number(m[5]));
}

function winterSolsticeFallback(nowMs) {
  const ref = nowMs || Date.UTC(2026, 11, 21, 21, 25);
  const srMs = Date.UTC(2026, 11, 21, 13, 34); // 7:34 AM CST
  const ssMs = Date.UTC(2026, 11, 21, 22, 59); // 4:59 PM CST
  const totalDay = Math.max(1, ssMs - srMs);
  const progress = clamp((ref - srMs) / totalDay, 0, 1);
  const phase = computePhase(ref, srMs, ssMs);
  const remMs = ssMs - ref;
  const remH = Math.floor(Math.max(0, remMs) / 3600000);
  const remM = Math.floor((Math.max(0, remMs) % 3600000) / 60000);
  const remText = remMs > 0
    ? (remH > 0 ? remH + "h " + remM + "m left" : remM + "m to sunset")
    : "After sunset";

  return {
    locationName: CITY,
    isLive: false,
    tempF: 38,
    feelsLikeF: 32,
    highF: 43,
    lowF: 24,
    weatherCode: 1,
    conditionLabel: "Partly Clear",
    icon: "cloud-sun",
    windSpeedMph: 11,
    windDirectionDeg: 315,
    windCardinal: "NW",
    uvIndex: 1.8,
    uvMax: 2.3,
    pressureHpa: 1021,
    pressureTrend: "rising",
    pressureSymbol: "↗",
    usAqi: 28,
    aqiCategory: "Good",
    sunriseLabel: "7:34a",
    sunsetLabel: "4:59p",
    solarProgress: progress,
    dayPhase: phase.key,
    dayPhaseLabel: phase.label,
    daylightDuration: "9h 25m",
    daylightRemaining: remText,
    hourly: [
      { label: "11a", temp: 36, precip: 0 },
      { label: "12p", temp: 39, precip: 0 },
      { label: "1p", temp: 41, precip: 5 },
      { label: "2p", temp: 43, precip: 5 },
      { label: "3p", temp: 42, precip: 10 },
      { label: "4p", temp: 38, precip: 10 },
      { label: "5p", temp: 34, precip: 5 },
      { label: "6p", temp: 31, precip: 0 },
    ],
  };
}

function buildSolarArcCommands(progress, steps) {
  const n = steps || 32;
  const maxIdx = Math.max(1, Math.round(n * clamp(progress, 0, 1)));
  const cmds = [];
  for (let i = 0; i <= maxIdx; i++) {
    const t = i / n;
    const x = t;
    const y = 0.80 - Math.sin(t * Math.PI) * 0.66;
    cmds.push([i === 0 ? "M" : "L", Number(x.toFixed(3)), Number(y.toFixed(3))]);
  }
  return cmds;
}

function solarArcView(snap, pal, height) {
  const h = height || 48;
  const prog = clamp(snap.solarProgress ?? 0.62, 0.03, 0.97);
  const fullArc = buildSolarArcCommands(1.0, 32);
  const activeArc = buildSolarArcCommands(prog, 32);
  const sunX = prog;
  const sunY = 0.80 - Math.sin(prog * Math.PI) * 0.66;

  const aspect = h >= 40 ? 280 / h : 140 / h;
  const ry = 0.055;
  const rx = ry / aspect;
  const sunDot = [
    ["M", sunX, sunY - ry],
    ["Q", sunX + rx, sunY - ry, sunX + rx, sunY],
    ["Q", sunX + rx, sunY + ry, sunX, sunY + ry],
    ["Q", sunX - rx, sunY + ry, sunX - rx, sunY],
    ["Q", sunX - rx, sunY - ry, sunX, sunY - ry],
    ["Z"],
  ];

  return ZStack(
    { maxWidth: "infinity", height: h },
    Path({
      d: [["M", 0, 0.80], ["L", 1, 0.80]],
      stroke: { color: "#FFFFFF", opacity: 0.22 },
      lineWidth: 1,
      dash: [3, 3],
      maxWidth: "infinity",
      height: h,
    }),
    Path({
      d: fullArc,
      stroke: { color: "#FFFFFF", opacity: 0.16 },
      lineWidth: 2,
      maxWidth: "infinity",
      height: h,
    }),
    Path({
      d: activeArc,
      stroke: pal.accent,
      lineWidth: 2.8,
      maxWidth: "infinity",
      height: h,
      accentable: true,
    }),
    Path({
      d: sunDot,
      fill: "#FFFBEB",
      stroke: pal.accent,
      lineWidth: 2.2,
      maxWidth: "infinity",
      height: h,
      accentable: true,
    })
  );
}

function lensBar(activeLens, pal, compact) {
  return HStack(
    { spacing: compact ? 3 : 5 },
    LENSES.map((item) => {
      const selected = item.id === activeLens;
      return Button(
        { action: "setLens", args: { lens: item.id } },
        Text(item.label, {
          font: compact ? 8.5 : 9.5,
          weight: "bold",
          color: selected ? pal.onAccent : pal.secondary,
          padding: { horizontal: compact ? 6 : 8, vertical: compact ? 3.5 : 4.5 },
          background: selected ? pal.accent : pal.pill,
          clip: "capsule",
          accentable: selected,
          fixedSize: true,
        })
      );
    })
  );
}

function hourlyChartBlock(snap, pal, chartHeight) {
  const pts = (snap.hourly || []).slice(0, 8);
  const tickPts = pts.filter((_, i) => i % 2 === 0 || i === pts.length - 1);
  return VStack(
    { align: "leading", spacing: 5, maxWidth: "infinity" },
    Chart({
      type: "line",
      data: pts.map((p) => ({ x: p.label, y: p.temp })),
      color: pal.accent,
      smooth: true,
      lineWidth: 2.4,
      fill: { from: { color: pal.accent, opacity: 0.30 }, to: { color: pal.accent, opacity: 0.01 } },
      maxWidth: "infinity",
      height: chartHeight || 46,
      accentable: true,
    }),
    HStack(
      { spacing: 0, maxWidth: "infinity" },
      tickPts.map((p) =>
        VStack(
          { align: "center", spacing: 1, maxWidth: "infinity" },
          Text(Math.round(p.temp) + "°", {
            font: 10,
            weight: "semibold",
            color: pal.text,
            monospacedDigit: true,
          }),
          Text(p.label, {
            font: 8.5,
            weight: "medium",
            color: pal.tertiary,
          })
        )
      )
    )
  );
}

function airWindBlock(snap, pal, gaugeSize) {
  return HStack(
    { spacing: 10, align: "center", maxWidth: "infinity" },
    Gauge({
      value: clamp(snap.usAqi, 0, 150),
      min: 0,
      max: 150,
      valueLabel: String(snap.usAqi),
      label: "AQI",
      style: "circularCapacity",
      tint: pal.accent,
      width: gaugeSize || 50,
      height: gaugeSize || 50,
      accentable: true,
    }),
    VStack(
      { align: "leading", spacing: 4, maxWidth: "infinity" },
      HStack(
        { spacing: 4 },
        Text("WIND", { font: 8, weight: "bold", color: pal.tertiary, fixedSize: true }),
        Spacer({ minLength: 2 }),
        Text(Math.round(snap.windSpeedMph) + " mph " + snap.windCardinal, {
          font: 10.5,
          weight: "semibold",
          color: pal.text,
          monospacedDigit: true,
          lineLimit: 1,
        })
      ),
      HStack(
        { spacing: 4 },
        Text("UV INDEX", { font: 8, weight: "bold", color: pal.tertiary, fixedSize: true }),
        Spacer({ minLength: 2 }),
        Text(Number(snap.uvIndex).toFixed(1) + " · " + uvCategory(snap.uvIndex), {
          font: 10.5,
          weight: "semibold",
          color: pal.accent,
          monospacedDigit: true,
          lineLimit: 1,
          accentable: true,
        })
      ),
      HStack(
        { spacing: 4 },
        Text("BARO", { font: 8, weight: "bold", color: pal.tertiary, fixedSize: true }),
        Spacer({ minLength: 2 }),
        Text(Math.round(snap.pressureHpa) + " hPa " + snap.pressureSymbol, {
          font: 10.5,
          weight: "semibold",
          color: pal.text,
          monospacedDigit: true,
          lineLimit: 1,
        })
      )
    )
  );
}

function renderSmall(snap, lens, pal) {
  return VStack(
    {
      align: "leading",
      spacing: 0,
      maxWidth: "infinity",
      maxHeight: "infinity",
      containerBackground: pal.bg,
      tint: pal.accent,
      color: pal.text,
    },
    HStack(
      { spacing: 4, maxWidth: "infinity" },
      Circle({ fill: pal.accent, width: 5, height: 5, accentable: true }),
      Text(snap.locationName, {
        font: 9.5,
        weight: "bold",
        textCase: "uppercase",
        color: pal.secondary,
        lineLimit: 1,
      }),
      Spacer({ minLength: 2 }),
      Icon(snap.icon, { font: 13, color: pal.accent, accentable: true })
    ),
    Spacer({ minLength: 2 }),
    HStack(
      { align: "firstTextBaseline", spacing: 5 },
      Text(Math.round(snap.tempF) + "°", {
        font: 46,
        weight: "light",
        color: pal.text,
        monospacedDigit: true,
        lineLimit: 1,
        contentTransition: "numericText",
      }),
      VStack(
        { align: "leading", spacing: 1 },
        Text("H:" + Math.round(snap.highF) + "°", { font: 9.5, weight: "semibold", color: pal.secondary, monospacedDigit: true }),
        Text("L:" + Math.round(snap.lowF) + "°", { font: 9.5, weight: "medium", color: pal.tertiary, monospacedDigit: true })
      )
    ),
    Text(snap.conditionLabel, { font: 10.5, weight: "medium", color: pal.secondary, lineLimit: 1 }),
    Spacer({ minLength: 4 }),
    Button(
      { action: "cycleLens" },
      lens === "airWind"
        ? HStack(
            {
              spacing: 4,
              maxWidth: "infinity",
              padding: { horizontal: 8, vertical: 6 },
              background: pal.surface,
              cornerRadius: 10,
              border: { color: pal.border, width: 1 },
            },
            Icon("wind", { font: 11, color: pal.accent, accentable: true }),
            Text(Math.round(snap.windSpeedMph) + " " + snap.windCardinal, { font: 10, weight: "semibold", color: pal.text }),
            Spacer({ minLength: 2 }),
            Text("AQI " + snap.usAqi, { font: 10, weight: "bold", color: pal.accent, accentable: true })
          )
        : VStack(
            { align: "leading", spacing: 2, maxWidth: "infinity" },
            solarArcView(snap, pal, 24),
            HStack(
              { spacing: 4, maxWidth: "infinity" },
              Text(snap.dayPhaseLabel, { font: 8, weight: "bold", color: pal.accent, accentable: true }),
              Spacer({ minLength: 2 }),
              Text(snap.daylightRemaining, { font: 8.5, weight: "semibold", color: pal.tertiary, lineLimit: 1 })
            )
          )
    )
  );
}

function renderMedium(snap, lens, pal) {
  let panelBody;
  if (lens === "solar") {
    panelBody = VStack(
      { align: "leading", spacing: 4, maxWidth: "infinity", maxHeight: "infinity" },
      solarArcView(snap, pal, 46),
      HStack(
        { spacing: 4, maxWidth: "infinity" },
        VStack(
          { align: "leading", spacing: 1 },
          Text("SUNRISE", { font: 7.5, weight: "bold", color: pal.tertiary }),
          Text(snap.sunriseLabel, { font: 10.5, weight: "semibold", color: pal.text, monospacedDigit: true })
        ),
        Spacer({ minLength: 2 }),
        VStack(
          { align: "center", spacing: 1 },
          Text(snap.daylightDuration, { font: 10, weight: "bold", color: pal.accent, accentable: true }),
          Text(snap.daylightRemaining, { font: 8, weight: "medium", color: pal.tertiary })
        ),
        Spacer({ minLength: 2 }),
        VStack(
          { align: "trailing", spacing: 1 },
          Text("SUNSET", { font: 7.5, weight: "bold", color: pal.tertiary }),
          Text(snap.sunsetLabel, { font: 10.5, weight: "semibold", color: pal.text, monospacedDigit: true })
        )
      )
    );
  } else if (lens === "airWind") {
    panelBody = airWindBlock(snap, pal, 48);
  } else {
    panelBody = hourlyChartBlock(snap, pal, 46);
  }

  return HStack(
    {
      spacing: 12,
      align: "center",
      maxWidth: "infinity",
      maxHeight: "infinity",
      containerBackground: pal.bg,
      tint: pal.accent,
      color: pal.text,
    },
    VStack(
      { align: "leading", spacing: 0, width: 120, maxHeight: "infinity" },
      HStack(
        { spacing: 4 },
        Circle({ fill: pal.accent, width: 5.5, height: 5.5, accentable: true }),
        Text(snap.locationName, {
          font: 9.5,
          weight: "bold",
          textCase: "uppercase",
          color: pal.secondary,
          lineLimit: 1,
        })
      ),
      Spacer({ minLength: 2 }),
      HStack(
        { align: "top", spacing: 4 },
        Text(Math.round(snap.tempF) + "°", {
          font: 50,
          weight: "light",
          color: pal.text,
          monospacedDigit: true,
          lineLimit: 1,
          contentTransition: "numericText",
        }),
        Icon(snap.icon, { font: 16, color: pal.accent, accentable: true, padding: { top: 6 } })
      ),
      Text(snap.conditionLabel, { font: 11.5, weight: "semibold", color: pal.text, lineLimit: 1 }),
      Spacer({ minLength: 3 }),
      Text("Feels " + Math.round(snap.feelsLikeF) + "° · H:" + Math.round(snap.highF) + "° L:" + Math.round(snap.lowF) + "°", {
        font: 9.5,
        weight: "medium",
        color: pal.tertiary,
        monospacedDigit: true,
        lineLimit: 1,
      })
    ),
    VStack(
      { align: "leading", spacing: 7, maxWidth: "infinity", maxHeight: "infinity" },
      HStack(
        { spacing: 4, maxWidth: "infinity" },
        lensBar(lens, pal, true),
        Spacer({ minLength: 2 }),
        Button(
          { action: "refresh" },
          Icon("arrow-counter-clockwise", {
            font: 10,
            color: pal.secondary,
            width: 22,
            height: 22,
            background: pal.pill,
            clip: "circle",
          })
        )
      ),
      VStack(
        {
          align: "leading",
          spacing: 4,
          maxWidth: "infinity",
          maxHeight: "infinity",
          padding: 9,
          background: pal.surface,
          cornerRadius: 13,
          border: { color: pal.border, width: 1 },
        },
        panelBody
      )
    )
  );
}

function renderLarge(snap, lens, pal) {
  const activeMeta = LENSES.find((l) => l.id === lens) || LENSES[0];
  return VStack(
    {
      align: "leading",
      spacing: 7,
      maxWidth: "infinity",
      maxHeight: "infinity",
      containerBackground: pal.bg,
      tint: pal.accent,
      color: pal.text,
    },
    HStack(
      { spacing: 6, maxWidth: "infinity" },
      Circle({ fill: pal.accent, width: 6, height: 6, accentable: true }),
      Text(snap.locationName, {
        font: 10.5,
        weight: "bold",
        textCase: "uppercase",
        color: pal.text,
        lineLimit: 1,
      }),
      Spacer({ minLength: 4 }),
      lensBar(lens, pal, false),
      Button(
        { action: "refresh" },
        Icon("arrow-counter-clockwise", {
          font: 11,
          color: pal.secondary,
          width: 24,
          height: 24,
          background: pal.pill,
          clip: "circle",
        })
      )
    ),
    HStack(
      { spacing: 12, align: "center", maxWidth: "infinity" },
      Text(Math.round(snap.tempF) + "°", {
        font: 52,
        weight: "ultraLight",
        color: pal.text,
        monospacedDigit: true,
        lineLimit: 1,
        contentTransition: "numericText",
      }),
      VStack(
        { align: "leading", spacing: 3, maxWidth: "infinity" },
        HStack(
          { spacing: 6 },
          Icon(snap.icon, { font: 15, color: pal.accent, accentable: true }),
          Text(snap.conditionLabel, { font: 14, weight: "semibold", color: pal.text, lineLimit: 1 })
        ),
        Text("Feels " + Math.round(snap.feelsLikeF) + "° · H:" + Math.round(snap.highF) + "°  L:" + Math.round(snap.lowF) + "°", {
          font: 11,
          weight: "medium",
          color: pal.secondary,
          monospacedDigit: true,
          lineLimit: 1,
        }),
        HStack(
          { spacing: 5 },
          Text(snap.dayPhaseLabel, { font: 8.5, weight: "bold", color: pal.accent, accentable: true }),
          Text("·", { font: 9, color: pal.tertiary }),
          Text("Solstice " + snap.daylightDuration, { font: 9.5, weight: "medium", color: pal.tertiary, lineLimit: 1 })
        )
      )
    ),
    VStack(
      {
        align: "leading",
        spacing: 4,
        maxWidth: "infinity",
        padding: { horizontal: 10, vertical: 8 },
        background: pal.surface,
        cornerRadius: 14,
        border: { color: pal.border, width: 1 },
      },
      HStack(
        { spacing: 4, maxWidth: "infinity" },
        Text("SOLAR HORIZON", { font: 8.5, weight: "bold", color: pal.tertiary }),
        Spacer({ minLength: 4 }),
        Text(snap.daylightRemaining, { font: 9.5, weight: "semibold", color: pal.accent, accentable: true })
      ),
      solarArcView(snap, pal, 40),
      HStack(
        { spacing: 4, maxWidth: "infinity" },
        Text("Rise " + snap.sunriseLabel, { font: 9.5, weight: "semibold", color: pal.secondary, monospacedDigit: true }),
        Spacer({ minLength: 4 }),
        Text(Math.round(snap.solarProgress * 100) + "% daylight", { font: 9, weight: "medium", color: pal.tertiary, monospacedDigit: true }),
        Spacer({ minLength: 4 }),
        Text("Set " + snap.sunsetLabel, { font: 9.5, weight: "semibold", color: pal.secondary, monospacedDigit: true })
      )
    ),
    VStack(
      {
        align: "leading",
        spacing: 5,
        maxWidth: "infinity",
        padding: { horizontal: 10, vertical: 8 },
        background: pal.surface,
        cornerRadius: 14,
        border: { color: pal.border, width: 1 },
      },
      HStack(
        { spacing: 4, maxWidth: "infinity" },
        Text(activeMeta.title, { font: 8.5, weight: "bold", textCase: "uppercase", color: pal.tertiary }),
        Spacer({ minLength: 4 }),
        Text(snap.isLive ? "OPEN-METEO LIVE" : "WINTER SOLSTICE", { font: 8, weight: "bold", color: pal.tertiary })
      ),
      lens === "airWind"
        ? airWindBlock(snap, pal, 48)
        : hourlyChartBlock(snap, pal, 38)
    ),
    HStack(
      { spacing: 7, maxWidth: "infinity" },
      [
        { icon: "wind", label: "WIND", val: Math.round(snap.windSpeedMph) + " " + snap.windCardinal },
        { icon: "sun-horizon", label: "US AQI", val: snap.usAqi + " · " + snap.aqiCategory },
        { icon: "drop", label: "BARO", val: Math.round(snap.pressureHpa) + " " + snap.pressureSymbol },
      ].map((m) =>
        HStack(
          {
            spacing: 5,
            maxWidth: "infinity",
            padding: { horizontal: 8, vertical: 6 },
            background: pal.surface,
            cornerRadius: 10,
            border: { color: pal.border, width: 1 },
          },
          Icon(m.icon, { font: 11, color: pal.accent, accentable: true }),
          VStack(
            { align: "leading", spacing: 0 },
            Text(m.label, { font: 7.5, weight: "bold", color: pal.tertiary }),
            Text(m.val, { font: 9.5, weight: "semibold", color: pal.text, monospacedDigit: true, lineLimit: 1 })
          ),
          Spacer({ minLength: 0 })
        )
      )
    )
  );
}

const widget = {
  layout: 2,
  refreshMinutes: 30,
  initialState: {
    lens: "atmosphere",
    snapshot: null,
  },

  async load(ctx) {
    const nowMs = ctx.now || Date.now();
    const fallback = winterSolsticeFallback(nowMs);
    if (typeof fetch !== "function") {
      return { snapshot: fallback };
    }

    const tzEnc = encodeURIComponent(TZ);
    const forecastUrl =
      "https://api.open-meteo.com/v1/forecast?latitude=" + LAT + "&longitude=" + LON +
      "&current=temperature_2m,apparent_temperature,weather_code,wind_speed_10m,wind_direction_10m,pressure_msl,uv_index,is_day" +
      "&hourly=temperature_2m,precipitation_probability,pressure_msl" +
      "&daily=temperature_2m_max,temperature_2m_min,sunrise,sunset,uv_index_max" +
      "&temperature_unit=fahrenheit&wind_speed_unit=mph&timezone=" + tzEnc + "&forecast_days=2";
    const aqiUrl =
      "https://air-quality-api.open-meteo.com/v1/air-quality?latitude=" + LAT + "&longitude=" + LON +
      "&current=us_aqi&timezone=" + tzEnc;

    try {
      const [fRes, aRes] = await Promise.all([
        fetch(forecastUrl),
        fetch(aqiUrl).catch(() => null),
      ]);
      if (!fRes || !fRes.ok) return { snapshot: fallback };
      const f = await fRes.json();
      let usAqi = 28;
      if (aRes && aRes.ok) {
        const a = await aRes.json().catch(() => null);
        if (a && a.current && typeof a.current.us_aqi === "number") {
          usAqi = Math.round(a.current.us_aqi);
        }
      }

      const cur = f.current || {};
      const daily = f.daily || {};
      const hourly = f.hourly || {};
      const srIso = (daily.sunrise && daily.sunrise[0]) || "2026-12-21T07:34";
      const ssIso = (daily.sunset && daily.sunset[0]) || "2026-12-21T16:59";
      const srMs = parseLocalIsoMs(srIso) || Date.UTC(2026, 11, 21, 13, 34);
      const ssMs = parseLocalIsoMs(ssIso) || Date.UTC(2026, 11, 21, 22, 59);
      const totalDay = Math.max(1, ssMs - srMs);
      const progress = clamp((nowMs - srMs) / totalDay, 0, 1);
      const phase = computePhase(nowMs, srMs, ssMs);

      const durH = Math.floor(totalDay / 3600000);
      const durM = Math.floor((totalDay % 3600000) / 60000);
      const remMs = ssMs - nowMs;
      const remH = Math.floor(Math.max(0, remMs) / 3600000);
      const remM = Math.floor((Math.max(0, remMs) % 3600000) / 60000);
      const remText = nowMs < srMs
        ? "Before sunrise"
        : remMs > 0
          ? (remH > 0 ? remH + "h " + remM + "m left" : remM + "m to sunset")
          : "After sunset";

      const times = hourly.time || [];
      const temps = hourly.temperature_2m || [];
      const precips = hourly.precipitation_probability || [];
      const pressures = hourly.pressure_msl || [];

      let startIdx = 0;
      for (let i = 0; i < times.length; i++) {
        const ms = parseLocalIsoMs(times[i]);
        if (ms && ms >= nowMs - 1800000) {
          startIdx = i;
          break;
        }
      }

      const pts = [];
      for (let i = startIdx; i < Math.min(times.length, startIdx + 8); i++) {
        const tStr = String(times[i] || "");
        const hh = Number((tStr.split("T")[1] || "12:00").split(":")[0]);
        const h12 = hh % 12 === 0 ? 12 : hh % 12;
        const label = h12 + (hh >= 12 ? "p" : "a");
        pts.push({
          label,
          temp: Number(temps[i] ?? cur.temperature_2m ?? 38),
          precip: Number(precips[i] ?? 0),
        });
      }

      let pressureSymbol = "→";
      let pressureTrend = "steady";
      if (startIdx >= 2 && pressures[startIdx] !== undefined && pressures[startIdx - 2] !== undefined) {
        const delta = pressures[startIdx] - pressures[startIdx - 2];
        if (delta > 0.6) {
          pressureTrend = "rising";
          pressureSymbol = "↗";
        } else if (delta < -0.6) {
          pressureTrend = "falling";
          pressureSymbol = "↘";
        }
      }

      const isDay = cur.is_day !== 0;
      const meta = weatherMeta(cur.weather_code ?? 0, isDay);

      return {
        snapshot: {
          locationName: CITY,
          isLive: true,
          tempF: Number(cur.temperature_2m ?? fallback.tempF),
          feelsLikeF: Number(cur.apparent_temperature ?? fallback.feelsLikeF),
          highF: Number((daily.temperature_2m_max && daily.temperature_2m_max[0]) ?? fallback.highF),
          lowF: Number((daily.temperature_2m_min && daily.temperature_2m_min[0]) ?? fallback.lowF),
          weatherCode: Number(cur.weather_code ?? 0),
          conditionLabel: meta.label,
          icon: meta.icon,
          windSpeedMph: Number(cur.wind_speed_10m ?? fallback.windSpeedMph),
          windDirectionDeg: Number(cur.wind_direction_10m ?? fallback.windDirectionDeg),
          windCardinal: cardinalFromDeg(cur.wind_direction_10m ?? 315),
          uvIndex: Number(cur.uv_index ?? fallback.uvIndex),
          uvMax: Number((daily.uv_index_max && daily.uv_index_max[0]) ?? fallback.uvMax),
          pressureHpa: Number(cur.pressure_msl ?? fallback.pressureHpa),
          pressureTrend,
          pressureSymbol,
          usAqi,
          aqiCategory: aqiCategory(usAqi),
          sunriseLabel: formatShortTime(srIso),
          sunsetLabel: formatShortTime(ssIso),
          solarProgress: progress,
          dayPhase: phase.key,
          dayPhaseLabel: phase.label,
          daylightDuration: durH + "h " + durM + "m",
          daylightRemaining: remText,
          hourly: pts.length >= 4 ? pts : fallback.hourly,
        },
      };
    } catch (_err) {
      return { snapshot: fallback };
    }
  },

  actions: {
    setLens(ctx, args) {
      const next = args && args.lens;
      if (LENSES.some((l) => l.id === next)) {
        ctx.state.lens = next;
      }
    },
    cycleLens(ctx) {
      const idx = LENSES.findIndex((l) => l.id === ctx.state.lens);
      ctx.state.lens = LENSES[(idx + 1) % LENSES.length].id;
    },
    refresh(ctx) {
      ctx.state.lastManualRefresh = ctx.now || Date.now();
    },
  },

  render(ctx) {
    const snap = (ctx.state && ctx.state.snapshot) || winterSolsticeFallback(ctx.now);
    const lens = (ctx.state && ctx.state.lens) || "atmosphere";
    const pal = PALETTES[snap.dayPhase] || PALETTES.golden;

    if (ctx.family === "small") return renderSmall(snap, lens, pal);
    if (ctx.family === "large" || ctx.family === "extraLarge") return renderLarge(snap, lens, pal);
    return renderMedium(snap, lens, pal);
  },

  lockScreen: {
    circular(ctx) {
      const snap = (ctx.state && ctx.state.snapshot) || winterSolsticeFallback(ctx.now);
      return Gauge({
        value: snap.solarProgress,
        min: 0,
        max: 1,
        valueLabel: Math.round(snap.tempF) + "°",
        label: "Sun",
        style: "circularCapacity",
        accentable: true,
      });
    },
    rectangular(ctx) {
      const snap = (ctx.state && ctx.state.snapshot) || winterSolsticeFallback(ctx.now);
      return VStack(
        { align: "leading", spacing: 2 },
        HStack(
          { spacing: 4 },
          Icon(snap.icon, { font: 12, accentable: true }),
          Text(Math.round(snap.tempF) + "° · " + snap.locationName, { font: 13, weight: "bold", monospacedDigit: true })
        ),
        Text(snap.conditionLabel + " · AQI " + snap.usAqi, { font: 11, color: "secondary" }),
        Text("Sun " + Math.round(snap.solarProgress * 100) + "% · " + snap.daylightRemaining, { font: 10, color: "secondary", monospacedDigit: true })
      );
    },
    inline(ctx) {
      const snap = (ctx.state && ctx.state.snapshot) || winterSolsticeFallback(ctx.now);
      return Text(Math.round(snap.tempF) + "° " + snap.conditionLabel + " · " + snap.daylightRemaining, { font: 12 });
    },
  },
};
