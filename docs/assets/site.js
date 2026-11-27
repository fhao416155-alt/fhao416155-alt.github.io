(function(){
  var L=['ja','zh','en'];
  function pick(){
    var q=(location.search.match(/[?&]lang=([a-z]{2})/)||[])[1];
    if(q&&L.indexOf(q)>=0) return q;
    try{var s=localStorage.getItem('mth_lang'); if(s&&L.indexOf(s)>=0) return s;}catch(e){}
    var n=(navigator.languages&&navigator.languages[0])||navigator.language||'ja'; n=n.toLowerCase();
    return n.indexOf('zh')===0?'zh':(n.indexOf('ja')===0?'ja':(n.indexOf('en')===0?'en':'ja'));
  }
  function set(l){
    var h=document.documentElement; h.setAttribute('data-lang',l); h.lang=(l==='zh'?'zh-Hans':l);
    try{localStorage.setItem('mth_lang',l);}catch(e){}
    var t=document.querySelector('meta[name="t-'+l+'"]'); if(t) document.title=t.content;
    [].forEach.call(document.querySelectorAll('.langs button'),function(b){var on=b.getAttribute('data-set')===l; b.classList.toggle('on',on); b.setAttribute('aria-pressed',on?'true':'false');});
    [].forEach.call(document.querySelectorAll('a[data-keep-lang]'),function(a){a.href=a.getAttribute('href').split('?')[0]+'?lang='+l;});
  }
  set(pick());
  document.addEventListener('click',function(e){var b=e.target.closest&&e.target.closest('.langs button'); if(b) set(b.getAttribute('data-set'));});
})();
