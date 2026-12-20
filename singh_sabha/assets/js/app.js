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
