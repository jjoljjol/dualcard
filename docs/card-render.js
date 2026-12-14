/* DualCard 명함 마크업 — docs/index.html(컬렉션)과 docs/c.html(공개 웹 명함)이 같이 쓴다.
   모양은 docs/card.css, 값은 docs/card-identity.json 이 정본이다.
   사용자 데이터는 모두 escapeHtml 을 거쳐 들어간다. */
(function(root){
'use strict';

var DEFAULT_ACCENT = '#2f6bff';
var WEBCARD_DISPLAY = 'jjoljjol.github.io/dualcard';

function clean(v){ return String(v == null ? '' : v).trim(); }
function escapeHtml(v){
  return clean(v).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;')
    .replace(/"/g,'&quot;').replace(/'/g,'&#39;');
}
function safeUrl(v){
  var u = clean(v);
  if(!u) return '';
  if(/^https?:\/\//i.test(u)) return u;
  if(/^[\w.-]+\.[a-z]{2,}(\/\S*)?$/i.test(u)) return 'https://' + u;
  return '';
}
function displayUrl(u){ return u.replace(/^https?:\/\//i,'').replace(/\/$/,''); }

/* 회사 대표색. 6자리 16진수만 받는다. 그 밖의 값은 기본값으로 되돌린다. */
function brandColorOf(p){
  var c = clean(p && p.brandColor).toLowerCase();
  if(/^#[0-9a-f]{6}$/.test(c)) return c;
  if(/^[0-9a-f]{6}$/.test(c)) return '#' + c;
  return DEFAULT_ACCENT;
}

/* 회사 CI 마크 글자. 소속의 첫 글자, 없으면 이름 첫 글자. 예: (주)예시테크 → 예 */
function initialsOf(p){
  var src = clean(p && p.org) || clean(p && p.name) || 'DC';
  var s = src.replace(/^[(（][^)）]*[)）]/,'').replace(/[^0-9A-Za-z가-힣]/g,'');
  return (s.charAt(0) || 'D').toUpperCase();
}

function front(p){
  var word = clean(p.org) || clean(p.name) || '이름 없는 명함';
  var role = [clean(p.title), clean(p.org)].filter(Boolean).join(' · ');
  var contacts = [clean(p.email), clean(p.phone), displayUrl(safeUrl(p.website))].filter(Boolean);
  var foot = '';
  contacts.forEach(function(c, i){
    if(i) foot += '<span class="bizcard__dot">·</span>';
    foot += '<span>' + escapeHtml(c) + '</span>';
  });
  return '<div class="bizcard__face bizcard__front">' +
    '<div class="bizcard__top">' +
      '<div class="bizcard__ci">' +
        '<span class="bizcard__mark" aria-hidden="true">' + escapeHtml(initialsOf(p)) + '</span>' +
        '<span class="bizcard__wordmark">' + escapeHtml(word) + '</span>' +
      '</div>' +
      (clean(p.label) ? '<span class="bizcard__tag">' + escapeHtml(p.label) + '</span>' : '') +
    '</div>' +
    '<div class="bizcard__body">' +
      '<div class="bizcard__name">' + escapeHtml(clean(p.name) || '이름 없음') + '</div>' +
      (clean(p.englishName) ? '<div class="bizcard__english">' + escapeHtml(p.englishName) + '</div>' : '') +
      (role ? '<div class="bizcard__role">' + escapeHtml(role) + '</div>' : '') +
      (clean(p.intro) ? '<div class="bizcard__intro">' + escapeHtml(p.intro) + '</div>' : '') +
    '</div>' +
    (foot ? '<div class="bizcard__foot">' + foot + '</div>' : '') +
  '</div>';
}

function back(p, qrId){
  return '<div class="bizcard__face bizcard__back">' +
    '<div class="bizcard__backmain">' +
      '<div class="bizcard__backlabel">' + escapeHtml(clean(p.org) ? 'Company CI' : 'DualCard') + '</div>' +
      '<div class="bizcard__backorg">' + escapeHtml(clean(p.org) || clean(p.name) || 'DualCard') + '</div>' +
      (clean(p.name) ? '<div class="bizcard__backname">' + escapeHtml(clean(p.name) + (clean(p.title) ? ' · ' + clean(p.title) : '')) + '</div>' : '') +
      '<div class="bizcard__backurl">' + escapeHtml(WEBCARD_DISPLAY) + '</div>' +
    '</div>' +
    '<div class="bizcard__qr"><div class="qr-slot" data-qr="' + escapeHtml(qrId) + '"><span class="qr-fallback">QR 준비 중</span></div></div>' +
  '</div>';
}

var api = {
  DEFAULT_ACCENT: DEFAULT_ACCENT,
  brandColorOf: brandColorOf,
  initialsOf: initialsOf,
  displayUrl: displayUrl,
  safeUrl: safeUrl,
  escapeHtml: escapeHtml,
  front: front,
  back: back,
  render: function(p, qrId){ return front(p) + back(p, qrId); }
};

root.DualCardCard = api;
if(typeof module !== 'undefined' && module.exports) module.exports = api;
})(typeof window !== 'undefined' ? window : globalThis);
