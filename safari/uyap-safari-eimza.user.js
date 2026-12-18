// ==UserScript==
// @name         UYAP Safari E-Imza HTTPS Koprusu
// @namespace    local.uyap.safari.eimza
// @version      1.0.0
// @description  Safari'de UYAP Avukat Portal'in http://localhost:5975 isteklerini yerel guvenilir https://localhost:5977 koprusune yonlendirir.
// @match        https://*.uyap.gov.tr/*
// @match        https://*.adalet.gov.tr/*
// @match        https://*.yargitay.gov.tr/*
// @match        https://*.danistay.gov.tr/*
// @run-at       document-start
// @inject-into  page
// ==/UserScript==

(function () {
  "use strict";

  const RE = /^http:\/\/(localhost|127\.0\.0\.1):5975(\/|$)/i;
  const rewrite = (url) => {
    if (typeof url === "string" && RE.test(url)) {
      return url.replace(RE, "https://localhost:5977$2");
    }
    return url;
  };

  // 1. Patch fetch()
  const origFetch = window.fetch;
  if (typeof origFetch === "function") {
    window.fetch = function (input, init) {
      try {
        if (typeof input === "string") {
          input = rewrite(input);
        } else if (input instanceof URL) {
          const s = rewrite(input.href);
          if (s !== input.href) input = new URL(s);
        } else if (input instanceof Request) {
          const s = rewrite(input.url);
          if (s !== input.url) {
            input = new Request(s, input);
          }
        }
      } catch (_) {}
      return origFetch.call(this, input, init);
    };
  }

  // 2. Patch XMLHttpRequest.prototype.open()
  const origOpen = XMLHttpRequest.prototype.open;
  XMLHttpRequest.prototype.open = function (method, url, ...rest) {
    try {
      if (typeof url === "string") {
        url = rewrite(url);
      } else if (url instanceof URL) {
        const s = rewrite(url.href);
        if (s !== url.href) url = new URL(s);
      }
    } catch (_) {}
    return origOpen.call(this, method, url, ...rest);
  };

  // 3. Patch EventSource() (for /api/v1/usb-stream)
  const OrigEventSource = window.EventSource;
  if (typeof OrigEventSource === "function") {
    window.EventSource = function (url, config) {
      try {
        if (typeof url === "string") {
          url = rewrite(url);
        } else if (url instanceof URL) {
          const s = rewrite(url.href);
          if (s !== url.href) url = new URL(s);
        }
      } catch (_) {}
      return new OrigEventSource(url, config);
    };
    window.EventSource.prototype = OrigEventSource.prototype;
    window.EventSource.CONNECTING = OrigEventSource.CONNECTING;
    window.EventSource.OPEN = OrigEventSource.OPEN;
    window.EventSource.CLOSED = OrigEventSource.CLOSED;
  }
})();
