/* Installing Forge as an app: registers the service worker (browsers only offer
   "Install" for a site that has one) and explains what is missing when they don't.
   ForgePWA.mount(element) fills an element with the install status. */
(() => {
  const standalone = () => matchMedia("(display-mode: standalone)").matches || navigator.standalone === true;
  let prompt = null;

  if ("serviceWorker" in navigator && window.isSecureContext) {
    navigator.serviceWorker.register("/sw.js", { scope: "/" }).catch(() => {});
  }
  addEventListener("beforeinstallprompt", (e) => { e.preventDefault(); prompt = e; document.dispatchEvent(new Event("forge-pwa")); });
  addEventListener("appinstalled", () => { prompt = null; document.dispatchEvent(new Event("forge-pwa")); });

  function el(tag, attrs = {}, ...kids) {
    const n = document.createElement(tag);
    for (const [k, v] of Object.entries(attrs)) { if (k === "class") n.className = v; else if (k === "text") n.textContent = v; else n.setAttribute(k, v); }
    n.append(...kids);
    return n;
  }

  function mount(host) {
    const draw = () => {
      const parts = [];
      if (standalone()) {
        parts.push(el("p", { class: "hint", text: "Forge is running as an app on this device." }));
      } else if (prompt) {
        const b = el("button", { type: "button", class: "primary", text: "Install Forge as an app" });
        b.addEventListener("click", async () => { prompt.prompt(); await prompt.userChoice.catch(() => {}); prompt = null; draw(); });
        parts.push(el("p", { class: "hint", text: "Opens in its own window, with its own icon, like any other app." }), b);
      } else if (!window.isSecureContext) {
        const origin = location.origin;
        const copy = el("button", { type: "button", class: "quiet", text: "Copy address" });
        copy.addEventListener("click", async () => {
          try { await navigator.clipboard.writeText(origin); copy.textContent = "Copied"; }
          catch { copy.textContent = origin; }
        });
        parts.push(
          el("p", { class: "hint", text: `Browsers only install web apps from a secure address: https://, or localhost. This page is on ${origin}, so Brave and Chrome offer only a plain shortcut here.` }),
          el("p", { class: "hint", text: "Fix it either way: serve Forge over HTTPS (docs/pwa.md), or on this device open brave://flags (or chrome://flags), search “Insecure origins treated as secure”, add the address below, enable it and relaunch the browser." }),
          el("div", { class: "pwa-addr" }, el("code", { text: origin }), copy));
      } else {
        parts.push(el("p", { class: "hint", text: "Open the browser’s menu and choose “Install app” or “Add to Home screen”. If it isn’t there yet, reload this page once so the browser can finish checking it." }));
      }
      host.replaceChildren(...parts);
    };
    draw();
    document.addEventListener("forge-pwa", draw);
  }

  window.ForgePWA = { mount };
})();
