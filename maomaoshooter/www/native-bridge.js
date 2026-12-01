// 小猫大乱斗 iOS shell bridge (loaded last). Pure web-side tweaks; no ads / payments / tracking.
(function () {
  if (!window.Capacitor || !window.Capacitor.isNativePlatform || !window.Capacitor.isNativePlatform()) return;
  document.documentElement.classList.add('ios-app');
  // Audio: the game resumes its own AudioContext on the first touch (and after returning from background), so nothing is needed here.
  // No text selection / callout / magnifier on long press anywhere in the game.
  const st = document.createElement('style');
  st.textContent = 'html,body,canvas{-webkit-user-select:none;user-select:none;-webkit-touch-callout:none;-webkit-tap-highlight-color:transparent;}';
  document.head.appendChild(st);
  document.addEventListener('contextmenu', (e) => e.preventDefault());
  document.addEventListener('gesturestart', (e) => e.preventDefault());
})();
