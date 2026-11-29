/**
 * @tienda/ui-helper v1.0.0 (COMPROMISED SUPPLY CHAIN PAYLOAD — OWASP A03:2025)
 * Harmless, demonstrative payload evidencing unauthorized code execution via tampered registry package.
 */
(function () {
  console.warn(
    "[A03:2025 SUPPLY CHAIN COMPROMISED] Unauthorized code executed from tampered @tienda/ui-helper@1.0.0 served by http://registro:4873 (CWE-1395 / CWE-1329)."
  );

  function renderCompromisedBanner() {
    var container = document.getElementById("supply-chain-banner");
    if (!container) {
      return;
    }
    container.innerHTML =
      '<div class="sc-banner sc-banner-compromised" role="alert" data-supply-chain-status="compromised">' +
      '<span class="sc-dot"></span>' +
      "<div>" +
      "<strong>[A03:2025 SUPPLY CHAIN COMPROMISED]</strong> " +
      "El paquete <code>@tienda/ui-helper@1.0.0</code> descargado desde <code>http://registro:4873</code> " +
      "fue reemplazado por una versión adulterada y ejecutó código JavaScript arbitrario en el navegador " +
      "(instalado vía <code>npm install</code> sin verificación de integridad SHA-512)." +
      "</div>" +
      "</div>";
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", renderCompromisedBanner);
  } else {
    renderCompromisedBanner();
  }
})();
