/* Runs in <head> after the stylesheet, before first paint:
   1. applies the saved light/dark choice, 2. applies the brand's colors (from the last visit or config.js)
   so there is no flash of the wrong colors. store.js refreshes them from the database. */
(function () {
  "use strict";
  var root = document.documentElement;
  try {
    var saved = localStorage.getItem("theme");
    if (saved === "light" || saved === "dark") root.setAttribute("data-theme", saved);
  } catch (e) { /* storage unavailable: follow the system theme */ }

  var HEX = /^#[0-9a-f]{6}$/i;
  function rgb(h) { return [1, 3, 5].map(function (i) { return parseInt(h.slice(i, i + 2), 16); }); }
  function toHex(c) { return "#" + c.map(function (v) { return Math.round(v).toString(16).padStart(2, "0"); }).join(""); }
  function mix(a, b, t) {                                   // t = 0 → a, t = 1 → b
    var x = rgb(a), y = rgb(b);
    return toHex([0, 1, 2].map(function (i) { return x[i] + (y[i] - x[i]) * t; }));
  }
  function luminance(h) {
    var c = rgb(h).map(function (v) { v /= 255; return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); });
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2];
  }
  function onColor(accent) { return luminance(accent) > 0.45 ? "#1f1417" : "#ffffff"; }

  function valid(m) { return m && HEX.test(m.bg) && HEX.test(m.card) && HEX.test(m.text) && HEX.test(m.accent); }
  function vars(m, dark) {
    var v = {
      "--bg": m.bg, "--card": m.card, "--text": m.text, "--gold": m.accent,
      "--on": HEX.test(m.on || "") ? m.on : onColor(m.accent),
      "--line": mix(m.bg, m.text, 0.2), "--m1": mix(m.bg, m.text, 0.7), "--m2": mix(m.bg, m.text, 0.8), "--m3": mix(m.bg, m.text, 0.55),
      "--aside": m.card, "--sw": mix(m.bg, m.accent, 0.14), "--hdr": m.bg + "ee", "--glow": mix(m.bg, m.accent, 0.2),
      "--ov": dark ? "#000a" : "#0008", "--err": dark ? "#ff9a8a" : "#b3382c"
    };
    return Object.keys(v).map(function (k) { return k + ":" + v[k]; }).join(";");
  }
  function css(theme) {
    if (!theme) return "";
    var out = "";
    if (valid(theme.dark)) out += ":root{color-scheme:dark;" + vars(theme.dark, true) + "}";
    if (valid(theme.light)) {
      var l = "color-scheme:light;" + vars(theme.light, false);
      out += "@media(prefers-color-scheme:light){:root:not([data-theme=\"dark\"]){" + l + "}}:root[data-theme=\"light\"]{" + l + "}";
    }
    return out;
  }
  function apply(theme) {
    var el = document.getElementById("brand-theme");
    if (!el) { el = document.createElement("style"); el.id = "brand-theme"; document.head.appendChild(el); }
    el.textContent = css(theme);
  }
  function key(slug) { return "brand-theme:" + slug; }
  function remember(slug, theme) {
    try { if (theme) localStorage.setItem(key(slug), JSON.stringify(theme)); else localStorage.removeItem(key(slug)); } catch (e) { /* ignore */ }
  }

  window.BrandTheme = { apply: apply, remember: remember, css: css };

  var cfg = window.STORE_CONFIG || {};
  var slug = new URLSearchParams(location.search).get("brand") || cfg.BRAND_SLUG || "";
  var first = null;
  try { first = JSON.parse(localStorage.getItem(key(slug))); } catch (e) { /* ignore */ }
  apply(first || cfg.THEME || null);                         // last visit's colors, else the optional THEME in config.js
})();
