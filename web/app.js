const data = window.SFC_DATA;

const sectorColors = {
  "Households and NPISH": "#2f6f73",
  "Non-financial companies": "#8f4f2b",
  Government: "#4869a6",
  Banks: "#6a5a8c",
  ICPFs: "#4f7f52",
  "OFIs and residual": "#777777",
  "Rest of world": "#b35f33"
};

const sliders = [
  ["real_growth", "Real GDP growth", -2, 4, 0.1, "%"],
  ["inflation", "Inflation", 0, 7, 0.1, "%"],
  ["fiscal_impulse", "Fiscal impulse", -3, 3, 0.1, " pp GDP"],
  ["investment_impulse", "Investment impulse", -3, 3, 0.1, " pp GDP"],
  ["household_saving", "Household saving shift", -3, 3, 0.1, " pp GDP"],
  ["bank_tightening", "Bank credit tightening", -2, 3, 0.1, " index"],
  ["house_price_growth", "House price growth", -8, 10, 0.25, "%"],
  ["external_impulse", "External balance shock", -4, 4, 0.1, " pp GDP"]
];

let controls = {};
let currentPreset = "baseline";

function fmt(value, digits = 1) {
  if (value === null || value === undefined || Number.isNaN(Number(value))) return "";
  return Number(value).toLocaleString("en-GB", {
    minimumFractionDigits: digits,
    maximumFractionDigits: digits
  });
}

function escapeHtml(value) {
  return String(value)
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;");
}

function latestAnchors() {
  return Object.fromEntries(data.latest_observed.map((row) => [row.sector, row.balance_pct_gdp]));
}

function latestGdpQuarter() {
  const last = data.history[data.history.length - 1];
  return (last.balance_gbp_bn * 1000) / (last.balance_pct_gdp / 100);
}

function makeScenario() {
  const anchors = latestAnchors();
  const horizon = data.vintage.forecast_end - data.vintage.forecast_start + 1;
  const years = Array.from({ length: horizon }, (_, i) => data.vintage.forecast_start + i);
  const nominalGrowth = (1 + controls.real_growth / 100) * (1 + controls.inflation / 100) - 1;
  let gdp = latestGdpQuarter() * 4;
  const rows = [];

  years.forEach((year, index) => {
    const trend = (index + 1) / horizon;
    gdp *= 1 + nominalGrowth;

    const rowBalance =
      anchors["Rest of world"] -
      controls.external_impulse * trend +
      0.22 * controls.fiscal_impulse * trend +
      0.18 * controls.investment_impulse * trend -
      0.06 * (controls.real_growth - 1.2) * trend;

    const government =
      anchors.Government -
      controls.fiscal_impulse * trend +
      0.28 * (controls.real_growth - 1.2) * trend -
      0.08 * controls.bank_tightening * trend;

    const households =
      anchors["Households and NPISH"] +
      controls.household_saving * trend -
      0.12 * controls.fiscal_impulse * trend -
      0.08 * controls.investment_impulse * trend -
      0.06 * Math.max(controls.house_price_growth - 2, 0) * trend +
      0.12 * controls.bank_tightening * trend;

    const banks =
      anchors.Banks -
      0.12 * controls.bank_tightening * trend +
      0.05 * controls.investment_impulse * trend +
      0.03 * Math.max(controls.house_price_growth - 2, 0) * trend;

    const icpfs =
      anchors.ICPFs +
      0.03 * controls.bank_tightening * trend -
      0.03 * controls.household_saving * trend;

    const nfcs =
      anchors["Non-financial companies"] -
      0.75 * controls.investment_impulse * trend +
      0.18 * controls.fiscal_impulse * trend +
      0.15 * controls.bank_tightening * trend +
      0.06 * (controls.real_growth - 1.2) * trend;

    const ofis = -(households + nfcs + government + banks + icpfs + rowBalance);
    const values = {
      "Households and NPISH": households,
      "Non-financial companies": nfcs,
      Government: government,
      Banks: banks,
      ICPFs: icpfs,
      "OFIs and residual": ofis,
      "Rest of world": rowBalance
    };

    data.sectors.forEach((sector) => {
      rows.push({
        year,
        sector,
        balance_pct_gdp: values[sector],
        nominal_gdp_bn: gdp / 1000,
        balance_gbp_bn: (gdp * values[sector]) / 100000
      });
    });
  });

  return rows;
}

function observedAnchorRows() {
  const year = data.vintage.forecast_start - 1;
  const gdp = latestGdpQuarter() * 4;
  return data.latest_observed.map((row) => ({
    year,
    sector: row.sector,
    balance_pct_gdp: row.balance_pct_gdp,
    nominal_gdp_bn: gdp / 1000,
    balance_gbp_bn: (gdp * row.balance_pct_gdp) / 100000,
    observed: true
  }));
}

function grouped(rows, key) {
  return rows.reduce((acc, row) => {
    const group = row[key];
    if (!acc[group]) acc[group] = [];
    acc[group].push(row);
    return acc;
  }, {});
}

function chartFrame(target, width = 920, height = 410, margin = { top: 24, right: 28, bottom: 70, left: 64 }) {
  const svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
  svg.setAttribute("viewBox", `0 0 ${width} ${height}`);
  svg.setAttribute("aria-hidden", "true");
  document.getElementById(target).replaceChildren(svg);
  return { svg, width, height, margin, plotW: width - margin.left - margin.right, plotH: height - margin.top - margin.bottom };
}

function addSvg(parent, name, attrs = {}) {
  const el = document.createElementNS("http://www.w3.org/2000/svg", name);
  Object.entries(attrs).forEach(([key, value]) => el.setAttribute(key, value));
  parent.appendChild(el);
  return el;
}

function extent(values) {
  return [Math.min(...values), Math.max(...values)];
}

function makeScale(domain, range) {
  const [d0, d1] = domain;
  const [r0, r1] = range;
  const span = d1 - d0 || 1;
  return (value) => r0 + ((value - d0) / span) * (r1 - r0);
}

function lineChart(target, rows, xKey, yKey, groupKey, colors, options = {}) {
  const frame = chartFrame(target, 920, options.height || 410, options.margin);
  const { svg, margin, plotW, plotH } = frame;
  const xValues = [...new Set(rows.map((row) => row[xKey]))];
  const yValues = rows.map((row) => row[yKey]).filter((value) => value !== null && !Number.isNaN(value));
  const [rawMin, rawMax] = extent(yValues);
  const pad = Math.max((rawMax - rawMin) * 0.12, 0.6);
  const yDomain = [Math.min(rawMin - pad, 0), Math.max(rawMax + pad, 0)];
  const x = makeScale([0, xValues.length - 1], [margin.left, margin.left + plotW]);
  const y = makeScale(yDomain, [margin.top + plotH, margin.top]);
  const groups = grouped(rows, groupKey);

  [0, yDomain[0], yDomain[1]].forEach((tick) => {
    const yy = y(tick);
    addSvg(svg, "line", { x1: margin.left, x2: margin.left + plotW, y1: yy, y2: yy, stroke: tick === 0 ? "#7c8582" : "#edf0ef", "stroke-width": tick === 0 ? 1.1 : 1 });
    addSvg(svg, "text", { x: margin.left - 8, y: yy + 4, "text-anchor": "end", class: "axis" }).textContent = fmt(tick, 1);
  });

  xValues.forEach((value, index) => {
    if (index % Math.ceil(xValues.length / 8) === 0 || xValues.length <= 6) {
      const xx = x(index);
      addSvg(svg, "text", { x: xx, y: margin.top + plotH + 24, "text-anchor": "middle", class: "axis" }).textContent = value;
    }
  });

  Object.entries(groups).forEach(([name, series]) => {
    const points = series
      .filter((row) => row[yKey] !== null && !Number.isNaN(row[yKey]))
      .map((row) => `${x(xValues.indexOf(row[xKey]))},${y(row[yKey])}`)
      .join(" ");
    addSvg(svg, "polyline", {
      points,
      fill: "none",
      stroke: colors[name] || "#555",
      "stroke-width": options.strokeWidth || 2.3,
      "stroke-linejoin": "round",
      "stroke-linecap": "round"
    });
    if (options.points) {
      series.forEach((row) => {
        addSvg(svg, "circle", {
          cx: x(xValues.indexOf(row[xKey])),
          cy: y(row[yKey]),
          r: row.observed ? 4.2 : 2.7,
          fill: row.observed ? "#ffffff" : colors[name] || "#555",
          stroke: colors[name] || "#555",
          "stroke-width": row.observed ? 2 : 1
        });
      });
    }
  });

  const legendY = frame.height - 30;
  let lx = margin.left;
  Object.keys(groups).forEach((name) => {
    addSvg(svg, "circle", { cx: lx, cy: legendY - 4, r: 4, fill: colors[name] || "#555" });
    const text = addSvg(svg, "text", { x: lx + 9, y: legendY, class: "legend" });
    text.textContent = name;
    lx += Math.max(86, name.length * 6.7 + 23);
    if (lx > frame.width - 170) lx = margin.left;
  });
}

function finalYearRows(scenario) {
  const finalYear = Math.max(...scenario.map((row) => row.year));
  return scenario.filter((row) => row.year === finalYear);
}

function rowFor(rows, sector) {
  return rows.find((row) => row.sector === sector);
}

function signed(value, digits = 1) {
  const sign = value > 0 ? "+" : "";
  return `${sign}${fmt(value, digits)}`;
}

function renderImpact(scenario) {
  const finalRows = finalYearRows(scenario);
  const anchors = latestAnchors();
  const finalYear = finalRows[0].year;
  const finalGdp = rowFor(finalRows, "Government").nominal_gdp_bn;
  const government = rowFor(finalRows, "Government").balance_pct_gdp;
  const households = rowFor(finalRows, "Households and NPISH").balance_pct_gdp;
  const row = rowFor(finalRows, "Rest of world").balance_pct_gdp;
  const nfcs = rowFor(finalRows, "Non-financial companies").balance_pct_gdp;

  const metrics = [
    ["Government", `${fmt(government, 1)}%`, `${signed(government - anchors.Government, 1)} pp from latest`],
    ["Households", `${fmt(households, 1)}%`, `${signed(households - anchors["Households and NPISH"], 1)} pp from latest`],
    ["Rest of world", `${fmt(row, 1)}%`, `${signed(row - anchors["Rest of world"], 1)} pp from latest`],
    [`GDP ${finalYear}`, `£${fmt(finalGdp, 0)}bn`, `${fmt(controls.real_growth, 1)}% real, ${fmt(controls.inflation, 1)}% prices`]
  ];

  document.getElementById("forecast-strip").innerHTML = metrics.map(([label, value, detail]) => `
    <div class="metric">
      <span>${escapeHtml(label)}</span>
      <strong>${escapeHtml(value)}</strong>
      <span>${escapeHtml(detail)}</span>
    </div>
  `).join("");

  document.getElementById("impact-panel").innerHTML = [
    ["Final government balance", `${fmt(government, 1)}% GDP`],
    ["Final household balance", `${fmt(households, 1)}% GDP`],
    ["Final NFC balance", `${fmt(nfcs, 1)}% GDP`],
    ["Final external balance", `${fmt(row, 1)}% GDP`]
  ].map(([label, value]) => `
    <div class="impact-row">
      <span>${escapeHtml(label)}</span>
      <strong>${escapeHtml(value)}</strong>
    </div>
  `).join("");
}

function barChart(target, rows, xKey, yKey) {
  const frame = chartFrame(target, 760, 330, { top: 24, right: 24, bottom: 48, left: 68 });
  const { svg, margin, plotW, plotH } = frame;
  const yMax = Math.max(...rows.map((row) => row[yKey])) * 1.08;
  const xStep = plotW / rows.length;
  const y = makeScale([0, yMax], [margin.top + plotH, margin.top]);

  [0, yMax / 2, yMax].forEach((tick) => {
    const yy = y(tick);
    addSvg(svg, "line", { x1: margin.left, x2: margin.left + plotW, y1: yy, y2: yy, stroke: "#edf0ef" });
    addSvg(svg, "text", { x: margin.left - 8, y: yy + 4, "text-anchor": "end", class: "axis" }).textContent = fmt(tick, 0);
  });

  rows.forEach((row, index) => {
    const barW = Math.max(26, xStep * 0.58);
    const x = margin.left + index * xStep + (xStep - barW) / 2;
    const yTop = y(row[yKey]);
    addSvg(svg, "rect", { x, y: yTop, width: barW, height: margin.top + plotH - yTop, fill: "#2f6f73", rx: 3 });
    addSvg(svg, "text", { x: x + barW / 2, y: margin.top + plotH + 24, "text-anchor": "middle", class: "axis" }).textContent = row[xKey];
  });
}

function table(target, columns, rows) {
  const html = [
    "<thead><tr>",
    ...columns.map((col) => `<th>${escapeHtml(col.label)}</th>`),
    "</tr></thead><tbody>",
    ...rows.map((row) => `<tr>${columns.map((col) => `<td>${escapeHtml(col.value(row))}</td>`).join("")}</tr>`),
    "</tbody>"
  ].join("");
  document.getElementById(target).innerHTML = html;
}

function renderScenario() {
  const scenario = makeScenario();
  const scenarioWithAnchors = observedAnchorRows().concat(scenario);
  lineChart("balances-chart", scenarioWithAnchors, "year", "balance_pct_gdp", "sector", sectorColors, { points: true });
  renderImpact(scenario);

  const residual = Object.values(grouped(scenario, "year")).reduce((max, rows) => {
    const sum = rows.reduce((acc, row) => acc + row.balance_pct_gdp, 0);
    return Math.max(max, Math.abs(sum));
  }, 0);
  document.getElementById("identity-check").textContent =
    `Maximum annual sectoral-balance residual: ${residual.toFixed(6)} percentage points of GDP.`;

  const gdpRows = Object.values(grouped(scenario, "year")).map((rows) => ({
    year: rows[0].year,
    nominal_gdp_bn: rows[0].nominal_gdp_bn
  }));
  barChart("gdp-chart", gdpRows, "year", "nominal_gdp_bn");
  table("gdp-table", [
    { label: "Year", value: (row) => row.year },
    { label: "Nominal GDP (£bn)", value: (row) => fmt(row.nominal_gdp_bn, 1) }
  ], gdpRows);

  table("scenario-table", [
    { label: "Year", value: (row) => row.year },
    { label: "Sector", value: (row) => row.sector },
    { label: "Balance (% GDP)", value: (row) => fmt(row.balance_pct_gdp, 2) },
    { label: "Balance (£bn)", value: (row) => fmt(row.balance_gbp_bn, 1) }
  ], scenario);
}

function renderStaticViews() {
  lineChart("history-chart", data.history, "period", "balance_pct_gdp", "sector", sectorColors, { strokeWidth: 1.5 });
  table("latest-table", [
    { label: "Sector", value: (row) => row.sector },
    { label: "Latest balance (% GDP)", value: (row) => fmt(row.balance_pct_gdp, 2) },
    { label: "Latest balance (£bn)", value: (row) => fmt(row.balance_gbp_bn, 1) }
  ], data.latest_observed);

  const rateRows = data.macro_series.flatMap((row) => [
    { period: row.period, series: "Bank Rate", value: row.rga },
    { period: row.period, series: "Household deposits", value: row.i_dephh },
    { period: row.period, series: "Household mortgages", value: row.i_mort },
    { period: row.period, series: "NFC deposits", value: row.i_depnfc },
    { period: row.period, series: "NFC loans", value: row.i_loannfc }
  ]);
  lineChart("rates-chart", rateRows, "period", "value", "series", {
    "Bank Rate": "#4869a6",
    "Household deposits": "#2f6f73",
    "Household mortgages": "#8f4f2b",
    "NFC deposits": "#4f7f52",
    "NFC loans": "#6a5a8c"
  }, { strokeWidth: 1.5 });

  const latest = data.latest_model[0];
  table("rates-table", [
    { label: "Period", value: (row) => row.period },
    { label: "Bank Rate (%)", value: (row) => fmt(row.rga, 2) },
    { label: "Sterling ERI", value: (row) => fmt(row.eer, 1) },
    { label: "Household deposit rate (%)", value: (row) => fmt(row.i_dephh, 2) },
    { label: "Mortgage rate (%)", value: (row) => fmt(row.i_mort, 2) },
    { label: "NFC deposit rate (%)", value: (row) => fmt(row.i_depnfc, 2) },
    { label: "NFC loan rate (%)", value: (row) => fmt(row.i_loannfc, 2) }
  ], [latest]);

  const housingRows = data.macro_series
    .filter((row) => row.phouse !== null)
    .flatMap((row) => [
      { period: row.period, series: "Average house price (£000)", value: row.phouse },
      { period: row.period, series: "Residential transactions (000s)", value: row.housetrans }
    ]);
  lineChart("housing-chart", housingRows, "period", "value", "series", {
    "Average house price (£000)": "#8f4f2b",
    "Residential transactions (000s)": "#2f6f73"
  }, { strokeWidth: 1.5 });

  table("housing-table", [
    { label: "Period", value: (row) => row.period },
    { label: "Average house price (£000)", value: (row) => fmt(row.phouse, 1) },
    { label: "House price q/q growth (%)", value: (row) => fmt(row.dlog_phouse, 2) },
    { label: "Residential transactions (000s)", value: (row) => fmt(row.housetrans / 1000, 1) },
    { label: "Transactions q/q growth (%)", value: (row) => fmt(row.dlog_housetrans, 2) }
  ], [latest]);
}

function setControlsFromPreset(name) {
  currentPreset = name;
  const preset = data.presets[name];
  controls = Object.fromEntries(sliders.map(([id]) => [id, preset[id]]));
  document.getElementById("preset").value = name;
  sliders.forEach(([id]) => {
    const input = document.getElementById(id);
    input.value = controls[id];
    document.getElementById(`${id}-value`).textContent = `${fmt(controls[id], id === "house_price_growth" ? 2 : 1)}${sliders.find((slider) => slider[0] === id)[5]}`;
  });
  renderScenario();
}

function setupControls() {
  const preset = document.getElementById("preset");
  Object.entries(data.presets).forEach(([id, item]) => {
    const option = document.createElement("option");
    option.value = id;
    option.textContent = item.label;
    preset.appendChild(option);
  });

  const sliderRoot = document.getElementById("sliders");
  sliders.forEach(([id, label, min, max, step, suffix]) => {
    const wrapper = document.createElement("label");
    wrapper.className = "slider";
    wrapper.innerHTML = `
      <div class="slider-head">
        <span class="slider-label">${label}</span>
        <span class="slider-value" id="${id}-value"></span>
      </div>
      <input id="${id}" type="range" min="${min}" max="${max}" step="${step}">
    `;
    sliderRoot.appendChild(wrapper);
    const updateControl = (event) => {
      controls[id] = Number(event.target.value);
      document.getElementById(`${id}-value`).textContent = `${fmt(controls[id], id === "house_price_growth" ? 2 : 1)}${suffix}`;
      renderScenario();
    };
    wrapper.querySelector("input").addEventListener("input", updateControl);
    wrapper.querySelector("input").addEventListener("change", updateControl);
  });

  preset.addEventListener("change", (event) => setControlsFromPreset(event.target.value));
  document.getElementById("reset-button").addEventListener("click", () => setControlsFromPreset(currentPreset));
  document.getElementById("download-button").addEventListener("click", downloadCsv);
}

function setupTabs() {
  document.querySelectorAll(".tab").forEach((button) => {
    button.addEventListener("click", () => {
      document.querySelectorAll(".tab").forEach((tab) => tab.classList.remove("is-active"));
      document.querySelectorAll(".view").forEach((view) => view.classList.remove("is-active"));
      button.classList.add("is-active");
      document.getElementById(`view-${button.dataset.view}`).classList.add("is-active");
    });
  });
}

function downloadCsv() {
  const rows = makeScenario();
  const header = ["year", "sector", "balance_pct_gdp", "nominal_gdp_bn", "balance_gbp_bn"];
  const csv = [header.join(",")]
    .concat(rows.map((row) => header.map((key) => `"${String(row[key]).replaceAll('"', '""')}"`).join(",")))
    .join("\n");
  const blob = new Blob([csv], { type: "text/csv" });
  const url = URL.createObjectURL(blob);
  const link = document.createElement("a");
  link.href = url;
  link.download = `uk-financial-balances-${currentPreset}.csv`;
  link.click();
  URL.revokeObjectURL(url);
}

function boot() {
  document.getElementById("vintage-line").textContent =
    `${data.vintage.source} endpoint: ${data.vintage.endpoint}. Scenario horizon: ${data.vintage.forecast_start}-${data.vintage.forecast_end}.`;
  setupControls();
  setupTabs();
  renderStaticViews();
  setControlsFromPreset("baseline");
}

boot();
