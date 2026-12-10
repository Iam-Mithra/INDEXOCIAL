(function () {
  'use strict';

  var isFrench = (navigator.language || 'fr').toLowerCase().startsWith('fr');
  var textEl = document.getElementById('pwa-update-text');
  var btnEl = document.getElementById('pwa-update-btn');
  var bannerEl = document.getElementById('pwa-update-banner');

  if (textEl) {
    textEl.textContent = isFrench
      ? '⚡ Nouvelle version disponible !'
      : '⚡ New version available!';
  }
  if (btnEl) {
    btnEl.textContent = isFrench ? 'ACTUALISER' : 'REFRESH';
    btnEl.addEventListener('click', function () {
      window.location.reload();
    });
  }

  if ('serviceWorker' in navigator) {
    window.addEventListener('load', function () {
      navigator.serviceWorker.getRegistration().then(function (reg) {
        if (!reg) return;
        reg.addEventListener('updatefound', function () {
          var newWorker = reg.installing;
          if (!newWorker) return;
          newWorker.addEventListener('statechange', function () {
            if (newWorker.state === 'installed' && navigator.serviceWorker.controller) {
              if (bannerEl) bannerEl.style.display = 'flex';
            }
          });
        });
      });
    });
  }
})();
