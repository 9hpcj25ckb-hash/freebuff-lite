import Foundation

/// Scripts that make the web page lighter for the WebKit renderer.
enum SpeedScripts {
    /// Injected at document start. Removes animations, transitions, smooth
    /// scrolling, backdrop blur and shadows.
    static let css = """
    (function () {
      if (document.getElementById('freebuff-lite-speed')) { return; }
      var style = document.createElement('style');
      style.id = 'freebuff-lite-speed';
      style.textContent = `
        *, *::before, *::after {
          animation: none !important;
          transition: none !important;
          scroll-behavior: auto !important;
          -webkit-backdrop-filter: none !important;
          backdrop-filter: none !important;
          box-shadow: none !important;
          text-shadow: none !important;
        }
      `;
      (document.head || document.documentElement).appendChild(style);
    })();
    """

    /// Injected at document end. Makes images lazy and lets WebKit decode
    /// them off the main thread.
    static let lazyImages = """
    (function () {
      function fixImage(img) {
        if (img.loading !== 'lazy') { img.loading = 'lazy'; }
        if (img.decoding !== 'async') { img.decoding = 'async'; }
      }

      function fixTree(root) {
        if (!root || !root.querySelectorAll) { return; }
        var images = root.querySelectorAll('img');
        for (var i = 0; i < images.length; i++) {
          fixImage(images[i]);
        }
      }

      fixTree(document);

      if (!document.documentElement || typeof MutationObserver === 'undefined') { return; }

      var observer = new MutationObserver(function (mutations) {
        for (var i = 0; i < mutations.length; i++) {
          var added = mutations[i].addedNodes;
          for (var j = 0; j < added.length; j++) {
            var node = added[j];
            if (node.nodeType !== 1) { continue; }
            if (node.tagName === 'IMG') { fixImage(node); }
            if (node.firstElementChild) { fixTree(node); }
          }
        }
      });

      observer.observe(document.documentElement, { childList: true, subtree: true });
    })();
    """
}
