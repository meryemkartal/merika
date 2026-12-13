// Uygulamadaki temalar: 6 vurgu rengi + sistem/açık/koyu
const RENKLER = [
  ['Yeşil', '#1B8A68'], ['Mavi', '#1E6FD9'], ['Mor', '#7B4FD1'],
  ['Pembe', '#D6477F'], ['Turuncu', '#E8771E'], ['Kahve', '#8D6E63'],
];
const MODLAR = [['sistem', 'Sistem'], ['light', 'Açık'], ['dark', 'Koyu']];
const kok = document.documentElement;
let renk = localStorage.getItem('renk') || RENKLER[0][1];
let mod = localStorage.getItem('mod') || 'sistem';

function uygula() {
  kok.style.setProperty('--p', renk);
  kok.dataset.mod = mod;
  document.querySelectorAll('.renk').forEach(b => b.classList.toggle('sec', b.dataset.v === renk));
  document.querySelectorAll('.mod button').forEach(b => b.classList.toggle('sec', b.dataset.v === mod));
}
const kutu = document.getElementById('tema');
if (kutu) {
  RENKLER.forEach(([ad, v]) => {
    const b = document.createElement('button');
    b.className = 'renk'; b.style.background = v; b.dataset.v = v; b.title = ad;
    b.setAttribute('aria-label', ad);
    b.onclick = () => { renk = v; localStorage.setItem('renk', v); uygula(); };
    kutu.appendChild(b);
  });
  const m = document.createElement('div'); m.className = 'mod';
  MODLAR.forEach(([v, ad]) => {
    const b = document.createElement('button'); b.textContent = ad; b.dataset.v = v;
    b.onclick = () => { mod = v; localStorage.setItem('mod', v); uygula(); };
    m.appendChild(b);
  });
  kutu.appendChild(m);
}
uygula();
