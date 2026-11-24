/* Appearance controls: mode (dark, light or follow the device), palette and accent.
   The choice lives in localStorage and is applied by the small script in every
   page's <head> (window.forgeTheme), so it never flashes the wrong colours.
   ForgeTheme.mount(element) fills an element with the controls. */
(() => {
  const PALETTES = [
    { id: "forge", name: "Forge", dark: "Forge", light: "Forge" },
    { id: "mocha", name: "Catppuccin", dark: "Mocha", light: "Latte" },
    { id: "sepia", name: "Sepia", dark: "Lamplight", light: "Paper" },
    { id: "nord", name: "Nord", dark: "Night", light: "Snow" },
    { id: "rose", name: "Rosé Pine", dark: "Pine", light: "Dawn" },
    { id: "solar", name: "Solarized", dark: "Dark", light: "Light" },
    { id: "gruv", name: "Gruvbox", dark: "Dark", light: "Light" },
  ];
  // Accents that read well on each mode's backgrounds.
  const ACCENTS = {
    dark: ["#f2b32a", "#ff8a4c", "#f2678a", "#c4a1ff", "#6cb2ff", "#35d0c0", "#79d27a"],
    light: ["#b37400", "#c4501b", "#c2315b", "#7a45d6", "#2563c9", "#0f8f83", "#2f8f3e"],
  };
  const MODES = [["dark", "Dark"], ["light", "Light"], ["auto", "Auto"]];
  const root = document.documentElement;

  const get = (k) => { try { return localStorage.getItem(k); } catch { return null; } };
  const set = (k, v) => { try { v === null ? localStorage.removeItem(k) : localStorage.setItem(k, v); } catch {} };
  const isLight = () => root.dataset.theme === "light";
  const modeKey = () => (isLight() ? "light" : "dark");
  const changed = () => {
    window.forgeTheme?.();
    document.dispatchEvent(new CustomEvent("forge-theme"));
  };

  function el(tag, attrs = {}, ...kids) {
    const n = document.createElement(tag);
    for (const [k, v] of Object.entries(attrs)) {
      if (k === "class") n.className = v;
      else if (k === "text") n.textContent = v;
      else if (k === "data") Object.assign(n.dataset, v);
      else if (v === true) n.setAttribute(k, "");
      else if (v !== false && v != null) n.setAttribute(k, v);
    }
    n.append(...kids);
    return n;
  }

  function chip(palette, light) {
    return el("span", { class: "pal-chip", data: light ? { palette, theme: "light" } : { palette } },
      el("b", { text: "Aa" }), el("i"));
  }

  function mount(host) {
    const draw = () => {
      const mode = get("theme") || "dark";
      const palette = get("palette") || "forge";
      const key = modeKey();
      const accent = (get(`accent-${key}`) || "").toLowerCase();

      const seg = el("div", { class: "seg", role: "radiogroup", "aria-label": "Theme" },
        ...MODES.map(([id, label]) => {
          const b = el("button", { type: "button", role: "radio", "aria-checked": String(mode === id), text: label });
          b.addEventListener("click", () => { set("theme", id); changed(); });
          return b;
        }));

      const grid = el("div", { class: "pal-grid", role: "radiogroup", "aria-label": "Palette" },
        ...PALETTES.map((p) => {
          const b = el("button", { type: "button", class: "pal", role: "radio", "aria-checked": String(palette === p.id) },
            el("span", { class: "pal-chips" }, chip(p.id, false), chip(p.id, true)),
            el("span", { class: "pal-name", text: p.name }),
            el("span", { class: "pal-sub", text: p.dark === p.light ? "Dark · Light" : `${p.dark} · ${p.light}` }));
          b.addEventListener("click", () => {
            set("palette", p.id === "forge" ? null : p.id);
            set("accent-dark", null);  // a new palette brings its own accent
            set("accent-light", null);
            changed();
          });
          return b;
        }));

      const pick = (hex) => { set(`accent-${key}`, hex); changed(); };
      const swatches = [
        (() => {
          const b = el("button", { type: "button", class: "acc", role: "radio", title: "The palette’s own accent",
            "aria-label": "Palette accent", "aria-checked": String(!accent) },
            el("span", { class: "acc-dot", data: ownAccent() }));
          b.addEventListener("click", () => pick(null));
          return b;
        })(),
        ...ACCENTS[key].map((hex) => {
          const b = el("button", { type: "button", class: "acc", role: "radio", title: hex,
            "aria-label": `Accent ${hex}`, "aria-checked": String(accent === hex) },
            el("span", { class: "acc-dot", style: `background:${hex}` }));
          b.addEventListener("click", () => pick(hex));
          return b;
        }),
      ];
      const custom = el("input", { type: "color", "aria-label": "Custom accent colour", value: accent || "#f2b32a" });
      custom.addEventListener("input", () => { set(`accent-${key}`, custom.value); window.forgeTheme?.(); });
      custom.addEventListener("change", () => changed());
      const isCustom = accent && !ACCENTS[key].includes(accent);
      swatches.push(el("label", { class: "acc acc-custom", title: "Pick any colour", "aria-checked": String(Boolean(isCustom)), role: "radio" },
        el("span", { class: "acc-dot", style: isCustom ? `background:${accent}` : "" }), custom));

      host.replaceChildren(
        el("p", { class: "ap-label", text: "Theme" }), seg,
        el("p", { class: "ap-label", text: "Palette" }), grid,
        el("p", { class: "ap-label", text: `Accent colour, ${key} theme` }),
        el("div", { class: "acc-row", role: "radiogroup", "aria-label": "Accent colour" }, ...swatches));
    };
    // The default swatch shows the palette's own accent in the current mode.
    function ownAccent() {
      const d = { palette: get("palette") || "forge" };
      if (isLight()) d.theme = "light";
      return d;
    }
    draw();
    document.addEventListener("forge-theme", draw);
    return draw;
  }

  window.ForgeTheme = { PALETTES, mount };
})();
