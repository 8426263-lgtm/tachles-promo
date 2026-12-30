// כל התוכן כתוב ב-HTML. הקובץ הזה רק מחליף בין המסכים ובין שלבי הגבייה.
const root = document.documentElement;

function tabset(list, reveal) {
  const tabs = [...list.querySelectorAll('[role=tab]')];
  const panels = tabs.map((t) => document.getElementById(t.getAttribute('aria-controls')));
  function show(i) {
    tabs.forEach((t, k) => {
      t.setAttribute('aria-selected', String(k === i));
      t.tabIndex = k === i ? 0 : -1;
      reveal(panels[k], k === i);
    });
  }
  tabs.forEach((t, i) => {
    t.addEventListener('click', () => show(i));
    t.addEventListener('keydown', (e) => {
      const step = { ArrowLeft: 1, ArrowDown: 1, ArrowRight: -1, ArrowUp: -1 }[e.key];
      if (!step) return;
      e.preventDefault();
      const n = (i + step + tabs.length) % tabs.length;
      show(n);
      tabs[n].focus();
    });
  });
  show(0);
  return { show, panels };
}

const tour = document.getElementById('tour');
const list = document.querySelector('.tabs');
tabset(list, (p, on) => { p.hidden = !on; });
// התפריט קבוע, אז לוחצים עליו מכל מקום בדף. אם המסך לא מול העיניים, גוללים אליו
list.addEventListener('click', (e) => {
  const y = tour.getBoundingClientRect().top;
  if (e.target.closest('[role=tab]') && (y < 0 || y > 260)) tour.scrollIntoView();
  if (root.classList.contains('stuck')) seen();
});

const story = tabset(document.querySelector('.story-tabs'), (p, on) => p.classList.toggle('on', on));
document.querySelectorAll('.next').forEach((b, i) => {
  b.addEventListener('click', () => {
    story.show(i + 1);
    story.panels[i + 1].focus({ preventScroll: true });
    // בנייד השלב הבא מתחיל מעל המסך, אז חוזרים לתחילתו
    const steps = document.querySelector('.story-tabs');
    if (steps.getBoundingClientRect().top < bar.offsetHeight) steps.scrollIntoView();
  });
});

// איפה הקורא נמצא: זה מה שמסומן בניווט. בנייד, מתחת לתפריט המסכים, הוא נשאר כשורה אחת
const spots = ['top', 'tour', 'collect', 'agent', 'videos', 'fit', 'said', 'who', 'price', 'faq', 'end'].map((id) => document.getElementById(id));
const bar = document.querySelector('.bar');
const rail = document.querySelector('.rail');
const phone = matchMedia('(max-width: 1180px)');
// בשורה הצרה, הכפתור של המסך שפתוח צריך להיות גלוי
const seen = () => { const t = list.querySelector('[aria-selected=true]'); list.scrollLeft += t.getBoundingClientRect().left + t.offsetWidth / 2 - innerWidth / 2; };
function mark() {
  const now = spots.filter((s) => s.getBoundingClientRect().top < innerHeight * 0.5).pop() || spots[0];
  root.dataset.at = scrollY < 80 ? 'top' : now.id;
  const line = bar.offsetHeight;
  const stuck = phone.matches && rail.getBoundingClientRect().bottom <= line + 52 && spots[2].getBoundingClientRect().top > line + 48;
  if (stuck && !root.classList.contains('stuck')) rail.style.setProperty('--rail-h', rail.offsetHeight + 'px');
  const was = root.classList.contains('stuck');
  root.classList.toggle('stuck', stuck);
  if (stuck && !was) seen();
  if (!stuck) rail.style.removeProperty('--rail-h');
}
addEventListener('scroll', mark, { passive: true });
addEventListener('resize', mark);
mark();
// אחרי שהדף עלה, מביאים את שאר הצילומים, כדי שלחיצה לא תפתח מסגרת ריקה
addEventListener('load', () => document.querySelectorAll('img[loading=lazy]').forEach((i) => { i.loading = 'eager'; }));
// סרטונים: כל קישור לסרטון מנגן אותו בנגן הגדול. בלי הקוד הוא פשוט פותח את הקובץ
const video = document.querySelector('.player video');
const films = [...document.querySelectorAll('.player .watch')];
document.querySelectorAll('.watch').forEach((a) => a.addEventListener('click', (e) => {
  e.preventDefault();
  const film = films[a.dataset.v];
  films.forEach((f) => { if (f === film) f.setAttribute('aria-current', 'true'); else f.removeAttribute('aria-current'); });
  if (video.getAttribute('src') !== film.getAttribute('href')) {
    video.poster = film.querySelector('img').src;
    video.setAttribute('aria-label', film.querySelector('b').textContent);
    video.src = film.getAttribute('href');
  }
  if (!film.contains(a) || phone.matches) document.getElementById('videos').scrollIntoView();
  video.play().catch(() => {});
}));

// קישור לשאלה מסוימת פותח אותה
const openAsked = () => { const q = location.hash === '#faq-agent' && document.getElementById('faq-agent'); if (q) { q.open = true; q.scrollIntoView(); } };
addEventListener('hashchange', openAsked);
openAsked();
root.classList.add('ready');
