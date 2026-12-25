// If you want to use Phoenix channels, run `mix help phx.gen.channel`
// to get started and then uncomment the line below.
// import "./user_socket.js"

// You can include dependencies in two ways.
//
// The simplest option is to put them in assets/vendor and
// import them using relative paths:
//
//     import "../vendor/some-package.js"
//
// Alternatively, you can `npm install some-package --prefix assets` and import
// them using a path starting with the package name:
//
//     import "some-package"
//
// If you have dependencies that try to import CSS, esbuild will generate a separate `app.css` file.
// To load it, simply add a second `<link>` to your `root.html.heex` file.

// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
import "phoenix_html";
// Establish Phoenix Socket and LiveView configuration.
import { Socket } from "phoenix";
import { LiveSocket } from "phoenix_live_view";
import { hooks as colocatedHooks } from "phoenix-colocated/singh_sabha";
import topbar from "../vendor/topbar";

const csrfToken = document
  .querySelector("meta[name='csrf-token']")
  .getAttribute("content");

let Hooks = {};

// Scrolls a calendar grid to a given offset on mount, and again whenever the
// displayed date changes (but not on every re-render, so user scrolling sticks).
Hooks.ScrollToHour = {
  mounted() {
    this.scroll();
  },
  updated() {
    if (this.el.dataset.scrollKey !== this.key) this.scroll();
  },
  scroll() {
    this.key = this.el.dataset.scrollKey;
    this.el.scrollTop = parseInt(this.el.dataset.scrollOffset || "0", 10);
  },
};

// Gallery lightbox: swipe left/right on the stage to change photo, and keep the
// active thumbnail in view in the strip.
// Gallery uploads: resizes each chosen photo in the browser, then hands a
// full-size JPEG and a thumbnail to the "photos" and "thumbs" live uploads.
// Matching file names pair them up on the server.
const GALLERY_FULL_EDGE = 2400;
const GALLERY_THUMB_WIDTH = 640;

async function resizeToJpeg(bitmap, { maxEdge, width }, quality) {
  const scale = width
    ? Math.min(1, width / bitmap.width)
    : Math.min(1, maxEdge / Math.max(bitmap.width, bitmap.height));
  const canvas = document.createElement("canvas");
  canvas.width = Math.round(bitmap.width * scale);
  canvas.height = Math.round(bitmap.height * scale);
  const ctx = canvas.getContext("2d");
  ctx.fillStyle = "#fff"; // flatten transparent PNGs onto white
  ctx.fillRect(0, 0, canvas.width, canvas.height);
  ctx.drawImage(bitmap, 0, 0, canvas.width, canvas.height);
  return new Promise((resolve) => canvas.toBlob(resolve, "image/jpeg", quality));
}

Hooks.GalleryUpload = {
  mounted() {
    this.picker = this.el.querySelector("input[type=file]");
    this.status = this.el.querySelector("[data-status]");
    this.picker.addEventListener("change", () => {
      this.process(this.picker.files);
      this.picker.value = "";
    });
    this.el.addEventListener("dragover", (e) => {
      e.preventDefault();
      this.el.setAttribute("data-dragging", "");
    });
    this.el.addEventListener("dragleave", () => this.el.removeAttribute("data-dragging"));
    this.el.addEventListener("drop", (e) => {
      e.preventDefault();
      this.el.removeAttribute("data-dragging");
      this.process(e.dataTransfer.files);
    });
  },

  setStatus(text) {
    this.status.textContent = text || "";
    this.status.classList.toggle("hidden", !text);
  },

  async process(fileList) {
    const files = [...fileList].filter((f) => /^image\/(jpeg|png|webp)$/.test(f.type));
    const skipped = fileList.length - files.length;
    if (files.length === 0) {
      this.setStatus(skipped ? "Only JPEG, PNG and WebP photos are supported." : "");
      return;
    }

    const fulls = [];
    const thumbs = [];
    for (const [i, file] of files.entries()) {
      this.setStatus(`Preparing ${i + 1} of ${files.length}…`);
      try {
        const bitmap = await createImageBitmap(file, { imageOrientation: "from-image" });
        const name = `${crypto.randomUUID()}.jpg`;
        const full = await resizeToJpeg(bitmap, { maxEdge: GALLERY_FULL_EDGE }, 0.86);
        const thumb = await resizeToJpeg(bitmap, { width: GALLERY_THUMB_WIDTH }, 0.78);
        bitmap.close();
        fulls.push(new File([full], name, { type: "image/jpeg" }));
        thumbs.push(new File([thumb], name, { type: "image/jpeg" }));
      } catch (_error) {
        // Unreadable image: leave it out and say so below.
      }
    }

    const failed = files.length - fulls.length + skipped;
    this.setStatus(failed ? `${failed} file(s) couldn't be read and were skipped.` : "");
    if (fulls.length) {
      this.upload("thumbs", thumbs);
      this.upload("photos", fulls);
    }
  },
};

Hooks.Lightbox = {
  mounted() {
    this.onStart = (e) => {
      const t = e.touches[0];
      this.start = { x: t.clientX, y: t.clientY };
    };
    this.onEnd = (e) => {
      if (!this.start) return;
      const t = e.changedTouches[0];
      const dx = t.clientX - this.start.x;
      const dy = t.clientY - this.start.y;
      this.start = null;
      if (Math.abs(dx) < 50 || Math.abs(dx) < Math.abs(dy)) return;
      document.getElementById(dx < 0 ? "gallery-next" : "gallery-prev")?.click();
    };
    this.el.addEventListener("touchstart", this.onStart, { passive: true });
    this.el.addEventListener("touchend", this.onEnd, { passive: true });
    requestAnimationFrame(() => this.reveal("instant"));
  },
  updated() {
    this.reveal("smooth");
  },
  reveal(behavior) {
    const strip = document.getElementById("lightbox-strip");
    const thumb = strip?.querySelector('[data-active="true"]');
    if (!thumb) return;
    const left = thumb.offsetLeft - (strip.clientWidth - thumb.offsetWidth) / 2;
    strip.scrollTo({ left, behavior });
  },
};

// Cloudflare Turnstile. The script loads once, on the first form that needs it.
let turnstileReady;
const loadTurnstile = () =>
  (turnstileReady ||= new Promise((resolve, reject) => {
    window.onTurnstileLoad = () => resolve(window.turnstile);
    const s = document.createElement("script");
    s.src = "https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit&onload=onTurnstileLoad";
    s.async = true;
    s.onerror = () => {
      turnstileReady = null;
      reject(new Error("Turnstile failed to load"));
    };
    document.head.appendChild(s);
  }));

// Closes a flash message once its countdown bar runs out. Hovering pauses it.
Hooks.AutoCloseFlash = {
  mounted() {
    this.bar = this.el.querySelector("[data-flash-countdown]")
    this.bar?.addEventListener("animationend", () => {
      this.liveSocket.execJS(this.el, this.el.getAttribute("phx-click"))
    })
  },
}

Hooks.Turnstile = {
  mounted() {
    this.input = document.createElement("input");
    this.input.type = "hidden";
    this.input.name = "cf-turnstile-response";
    this.setToken("");
    this.el.appendChild(this.input);
    // Turnstile draws its own 1px border; pull it under our frame's edge so the
    // widget reads as part of the form field.
    this.slot = document.createElement("div");
    this.slot.style.margin = "-1px";
    this.el.appendChild(this.slot);

    loadTurnstile().then(() => this.renderWidget());

    // Follow the site's light/dark toggle.
    this.themeObserver = new MutationObserver(() => {
      if (this.widget !== undefined && this.theme() !== this.renderedTheme) this.renderWidget();
    });
    this.themeObserver.observe(document.documentElement, { attributeFilter: ["data-theme"] });

    this.handleEvent("turnstile:reset", () => {
      this.setToken("");
      if (this.widget !== undefined) window.turnstile.reset(this.widget);
    });
  },
  // The form's submit button stays greyed out (see app.css) until there's a token.
  setToken(token) {
    this.input.value = token;
    this.input.toggleAttribute("data-pending", !token);
  },
  showField(show) {
    const field = document.getElementById(`${this.el.id}-field`);
    if (!field) return;
    // JS commands stick across LiveView patches, unlike a plain class change.
    show ? this.js().show(field, { display: "block" }) : this.js().hide(field);
  },
  theme() {
    return document.documentElement.dataset.theme === "dark" ? "dark" : "light";
  },
  renderWidget() {
    if (!this.el.isConnected) return;
    if (this.widget !== undefined) window.turnstile.remove(this.widget);
    this.setToken("");
    this.renderedTheme = this.theme();
    this.widget = window.turnstile.render(this.slot, {
      sitekey: this.el.dataset.sitekey,
      action: this.el.dataset.action,
      theme: this.renderedTheme,
      size: "flexible",
      "response-field": false,
      appearance: "interaction-only",
      // The field stays hidden unless Cloudflare needs a click.
      "before-interactive-callback": () => this.showField(true),
      "after-interactive-callback": () => this.showField(false),
      callback: (token) => this.setToken(token),
      "expired-callback": () => this.setToken(""),
      "error-callback": () => this.setToken(""),
    });
  },
  destroyed() {
    this.themeObserver?.disconnect();
    if (this.widget !== undefined) window.turnstile?.remove(this.widget);
  },
};

const liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 2500,
  params: { _csrf_token: csrfToken },
  hooks: { ...colocatedHooks, ...Hooks },
});

// Show progress bar on live navigation and form submits
// Multi-day events are drawn one segment per day; hovering any segment
// highlights the whole event across days and week rows.
const toggleSegments = (e, on) => {
  const seg = e.target.closest?.("[data-event-segment]");
  if (!seg || (e.relatedTarget && seg.contains(e.relatedTarget))) return;
  document
    .querySelectorAll(`[data-event-segment="${seg.dataset.eventSegment}"]`)
    .forEach((el) => el.classList.toggle("segment-hover", on));
};
document.addEventListener("mouseover", (e) => toggleSegments(e, true));
document.addEventListener("mouseout", (e) => toggleSegments(e, false));

// Neutral bar that reads on both themes, matching the monochrome UI
topbar.config({ barColors: { 0: "#737373" }, shadowColor: "rgba(0, 0, 0, 0)", barThickness: 2 });
window.addEventListener("phx:page-loading-start", (info) => {
  topbar.show(300);
  // Patches (calendar month/view changes) dim the content instead of blanking it
  if (info.detail?.kind === "patch") document.documentElement.classList.add("phx-patching");
});
window.addEventListener("phx:page-loading-stop", (_info) => {
  topbar.hide();
  document.documentElement.classList.remove("phx-patching");
});

// connect if there are any LiveViews on the page
liveSocket.connect();

// expose liveSocket on window for web console debug logs and latency simulation:
// >> liveSocket.enableDebug()
// >> liveSocket.enableLatencySim(1000)  // enabled for duration of browser session
// >> liveSocket.disableLatencySim()
window.liveSocket = liveSocket;

// The lines below enable quality of life phoenix_live_reload
// development features:
//
//     1. stream server logs to the browser console
//     2. click on elements to jump to their definitions in your code editor
//
if (process.env.NODE_ENV === "development") {
  window.addEventListener(
    "phx:live_reload:attached",
    ({ detail: reloader }) => {
      // Enable server log streaming to client.
      // Disable with reloader.disableServerLogs()
      reloader.enableServerLogs();

      // Open configured PLUG_EDITOR at file:line of the clicked element's HEEx component
      //
      //   * click with "c" key pressed to open at caller location
      //   * click with "d" key pressed to open at function component definition location
      let keyDown;
      window.addEventListener("keydown", (e) => (keyDown = e.key));
      window.addEventListener("keyup", (_e) => (keyDown = null));
      window.addEventListener(
        "click",
        (e) => {
          if (keyDown === "c") {
            e.preventDefault();
            e.stopImmediatePropagation();
            reloader.openEditorAtCaller(e.target);
          } else if (keyDown === "d") {
            e.preventDefault();
            e.stopImmediatePropagation();
            reloader.openEditorAtDef(e.target);
          }
        },
        true,
      );

      window.liveReloader = reloader;
    },
  );
}

// After a failed submit, bring the first highlighted field into view.
window.addEventListener("phx:scroll-to-error", () => {
  requestAnimationFrame(() => {
    const el = document.querySelector("[data-field-error], .text-error, .input-error, .border-error")
    if (el) el.scrollIntoView({ behavior: "smooth", block: "center" })
  })
})

window.addEventListener("scroll-to-content", (e) => {
  const target = document.querySelector(e.detail.target);
  if (target) {
    const offset = 80;
    const top = target.getBoundingClientRect().top + window.scrollY - offset;
    window.scrollTo({ top, behavior: "smooth" });
  }
});

// Server-pushed scroll, e.g. to bring the recording player into view.
window.addEventListener("phx:scroll-to", (e) => {
  requestAnimationFrame(() => {
    const target = document.getElementById(e.detail.id);
    if (target) {
      const top = target.getBoundingClientRect().top + window.scrollY - 80;
      window.scrollTo({ top, behavior: "smooth" });
    }
  });
});

window.addEventListener("phx:copy", (e) => {
  navigator.clipboard.writeText(e.detail.text);
  const btn = e.target;
  btn.dataset.copied = "true";
  setTimeout(() => delete btn.dataset.copied, 2000);
});
