/* 搞怪互动语音包：每一步操作/提醒随机播一句（不重复上一句）
 * 音频在 assets/voice/zh|ja/场景_序号.mp3；日语=VOICEVOX ずんだもん，中文=合成奶声搞怪腔。
 * en 界面没有英文音频，默认播日语ずんだもん（设置里可关）。
 * 设置开关存 localStorage voiceLedger.voice.v1，默认开。 */
(function (global) {
  'use strict';
  var LS_VOICE = 'voiceLedger.voice.v1';
  // 场景 -> 句数（与 assets/voice 下文件一一对应）
  var SCENES = {
    greet_morning: 3, greet_day: 3, greet_evening: 3,
    ledger_ok: 6, ledger_big: 5, undo: 4,
    memo_add: 5, item_check: 5, memo_done: 6, delete: 4,
    remind_early: 5, remind_now: 5, offwork_early: 4, offwork_now: 5,
    late_night: 4, streak: 5,
    budget_warn: 5, budget_over: 5, budget_frugal: 4,
    voice_on: 3, voice_off: 3
  };
  var lastPick = {};   // scene -> 上次序号，避免连播同一句
  var current = null;  // 正在播的 Audio，新一句打断旧的
  var recording = false;  // 录音中禁止播放：播放与 SR 录音抢 AVAudioSession 会原生闪退
  var pending = null;     // 录音中被拦下的台词，录音结束后再播
  function stop() { try { if (current) { current.pause(); current = null; } } catch (e) {} }
  function setRecording(on) {
    recording = !!on;
    if (recording) stop();
    else if (pending) { var sc = pending; pending = null; setTimeout(function () { play(sc); }, 350); }
  }

  function enabled() {
    try { return localStorage.getItem(LS_VOICE) !== '0'; } catch (e) { return true; }
  }
  function setEnabled(on) {
    try { localStorage.setItem(LS_VOICE, on ? '1' : '0'); } catch (e) {}
  }
  function langDir() {
    var l = (global.I18N && global.I18N.lang) || 'zh';
    return l === 'zh' ? 'zh' : 'ja';   // en 用日语ずんだもん
  }
  function pick(scene) {
    var n = SCENES[scene] || 0;
    if (!n) return 0;
    if (n === 1) return 1;
    var i;
    do { i = 1 + Math.floor(Math.random() * n); } while (i === lastPick[scene]);
    lastPick[scene] = i;
    return i;
  }
  function fileFor(scene, idx) {
    return 'assets/voice/' + langDir() + '/' + scene + '_' + idx + '.mp3';
  }
  // 播一句；force=true 时无视开关（开关确认句用）
  function play(scene, force) {
    if (!SCENES[scene]) return;
    if (!force && !enabled()) return;
    if (recording && !force) { pending = scene; return; }   // 录音中不播，等松手后再播
    try {
      if (current) { current.pause(); current = null; }
      var a = new Audio(fileFor(scene, pick(scene)));
      current = a;
      var p = a.play();
      if (p && p.catch) p.catch(function () {});   // 自动播放被拦等情况静默
    } catch (e) {}
  }
  // 通知自定义声音（约 5 秒小铃铛，语音开时铃铛后再接这句猫语音，合成在同一个 .caf 里）。
  // iOS 通知声只认 bundle 里的 .caf/.wav/.aiff（Linear PCM / IMA4 等），mp3 不会播、会退回系统默认短声。
  // 文件名不带目录：插件只在 public/ 根目录找文件，子目录里的文件找不到。
  // 文件放在 www/ 根目录，cap sync 后在 App 包的 public/ 根目录，插件能找到。
  var NOTIF_CHIME = 'notif_chime5.caf';   // 语音关：只响约 5 秒铃铛
  function notifSound(scene) {
    if (!SCENES[scene] || !enabled()) return NOTIF_CHIME;
    return 'notif_' + langDir() + '_' + scene + '_' + pick(scene) + '.caf';
  }
  // 打开 App 打招呼：等首次触摸/点击后再播，避免自动播放被拦；每会话一次
  var greeted = false;
  function greetOnFirstTouch() {
    if (greeted) return;
    greeted = true;
    var h = new Date().getHours();
    play(h >= 5 && h < 11 ? 'greet_morning' : (h >= 18 || h < 5) ? 'greet_evening' : 'greet_day');
  }
  function init() {
    var once = function (ev) {
      document.removeEventListener('pointerdown', once, true);
      // 首次触摸就是按住说话键时不打招呼，避免播放与录音同时抢音频会话
      var t = ev && ev.target;
      if (t && t.closest && t.closest('#mic-btn,#memo-mic-btn,#mv-retry')) return;
      greetOnFirstTouch();
    };
    document.addEventListener('pointerdown', once, true);
    // 设置页开关
    var sw = document.getElementById('voice-switch');
    if (sw) {
      sw.checked = enabled();
      sw.addEventListener('change', function () {
        setEnabled(sw.checked);
        play(sw.checked ? 'voice_on' : 'voice_off', true);
      });
    }
  }
  global.VoicePack = { play: play, stop: stop, setRecording: setRecording, notifSound: notifSound, enabled: enabled, setEnabled: setEnabled, SCENES: SCENES, LS_VOICE: LS_VOICE };
  if (typeof document !== 'undefined') {
    if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init);
    else init();
  }
})(typeof window !== 'undefined' ? window : this);
