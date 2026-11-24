# Installing Forge as an app

Forge is an installable web app (a PWA): it has a manifest, icons and a service
worker. Once installed it opens in its own window with its own icon, on a phone
or a PC.

## Why a browser may not offer "Install"

Browsers (Brave, Chrome, Edge) only install a site from a **secure origin**:
`https://…` or `localhost`. A plain `http://192.168.x.x:8080` or
`http://10.8.0.3:8080` address is not secure, so the browser does not run the
service worker and only offers *Add to Home screen*, which is a shortcut that
opens in the browser, not an installed app. Settings → *Install as an app* in
Forge tells you when this is the case.

## Three ways to fix it

**1. Tell the browser to trust that address (quickest, per device).**
In Brave or Chrome open `brave://flags` (or `chrome://flags`), search
*Insecure origins treated as secure*, add the address Forge shows in
Settings (for example `http://10.8.0.3:8080`), set the flag to *Enabled* and
relaunch the browser. The browser menu then offers **Install app**.

**2. Serve Forge over HTTPS with a local certificate.**
With [mkcert](https://github.com/FiloSottile/mkcert):

```sh
mkcert -install
mkcert -cert-file forge.pem -key-file forge-key.pem 10.8.0.3 192.168.1.142 localhost
```

Set `TLS_CERT=/path/to/forge.pem` and `TLS_KEY=/path/to/forge-key.pem` in `.env`
and restart (`native-linux.sh down && up`). Forge then listens on `https://`.
On a phone, install mkcert's root certificate (`mkcert -CAROOT` shows where it
is) as a *CA certificate* in Android's security settings, so the phone trusts it.

**3. Put Forge behind something that already has HTTPS**, such as
`tailscale serve`, a Caddy or nginx reverse proxy with a real certificate, or
Cloudflare Tunnel. Forge needs nothing special; it only has to be reached over
`https://`.

## What the service worker does

It keeps to the app's own pages and files, always asking the network first so
an update shows immediately. It never touches `/api`, audio or the voice
creator, and when the server can't be reached it shows a short "Forge isn't
answering" page instead of the browser's error.
