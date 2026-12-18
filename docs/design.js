/* 명함 디자인 만들기 (Track A, 웹).
 *
 * 디자인 값은 docs/design-presets.json 한 곳에 있고, 앱도 같은 파일을 읽는다.
 * 서버 없이 브라우저에서만 그린다. 새 라이브러리를 쓰지 않는다.
 * 결과는 프로필 JSON(designPreset·designAccent·designAccent2·designAlign)에 저장되어
 * 목록 카드 미리보기에 그대로 반영된다.
 */
(function () {
  'use strict';

  var CARD = { widthMm: 91, heightMm: 55, bleedMm: 3, safeMm: 4, dpi: 300 };
  var FONTS = {
    sans: "'Helvetica Neue',Arial,'Malgun Gothic','Apple SD Gothic Neo',sans-serif",
    serif: "Georgia,'Nanum Myeongjo','Times New Roman',serif",
  };
  var DEFAULT_PRESET = {
    id: 'minimal', name: '미니멀', background: '#FFFFFF', ink: '#17202B',
    muted: '#5B6B7C', accent: '#2563EB', accent2: '#E8EEF7',
    font: 'sans', align: 'left', paddingMm: 9, motif: 'rule',
  };

  var presets = [DEFAULT_PRESET];
  var byId = { minimal: DEFAULT_PRESET };
  var state = { preset: '', accent: '', accent2: '', align: '', side: 'front', guides: true };
  var lastIssues = [];
  var lastLogoDpi = 0;
  var logoCache = {};
  var qrCache = {};
  var ui = {};

  /* ---------- 값 유틸 ---------- */

  function text(v) { return String(v == null ? '' : v).trim(); }
  function hasName(p) { return text(p && p.name).length > 0; }
  function px(mmValue) { return (mmValue * (CARD.dpi || 300)) / 25.4; }
  function hex(v) { return /^#[0-9a-fA-F]{6}$/.test(String(v || '')) ? String(v).toUpperCase() : ''; }
  function toRgb(h) {
    var s = h.replace('#', '');
    return [parseInt(s.slice(0, 2), 16), parseInt(s.slice(2, 4), 16), parseInt(s.slice(4, 6), 16)];
  }
  function channel(v) { var c = v / 255; return c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4); }
  function luminance(h) {
    var c = toRgb(h);
    return 0.2126 * channel(c[0]) + 0.7152 * channel(c[1]) + 0.0722 * channel(c[2]);
  }
  function contrast(a, b) {
    var l1 = luminance(a), l2 = luminance(b);
    var hi = Math.max(l1, l2), lo = Math.min(l1, l2);
    return (hi + 0.05) / (lo + 0.05);
  }
  function mix(a, b, t) {
    var x = toRgb(a), y = toRgb(b);
    function m(i) { return Math.round(x[i] + (y[i] - x[i]) * t); }
    return '#' + [m(0), m(1), m(2)].map(function (v) {
      return ('0' + v.toString(16)).slice(-2);
    }).join('').toUpperCase();
  }
  function stripUrl(u) { return String(u || '').replace(/^https?:\/\//i, '').replace(/\/$/, ''); }

  /* ---------- 프리셋 ---------- */

  function loadPresets() {
    if (typeof fetch !== 'function') return Promise.resolve();
    return fetch('design-presets.json', { cache: 'no-cache' })
      .then(function (r) { return r.ok ? r.json() : null; })
      .then(function (data) {
        if (!data || !Array.isArray(data.presets) || !data.presets.length) return;
        presets = data.presets;
        byId = {};
        presets.forEach(function (p) { byId[p.id] = p; });
        if (data.card) {
          CARD.widthMm = data.card.widthMm || CARD.widthMm;
          CARD.heightMm = data.card.heightMm || CARD.heightMm;
          CARD.bleedMm = data.card.bleedMm != null ? data.card.bleedMm : CARD.bleedMm;
          CARD.safeMm = data.card.safeMm != null ? data.card.safeMm : CARD.safeMm;
          CARD.dpi = data.card.dpi || CARD.dpi;
        }
      })
      .catch(function () { /* 파일을 못 읽으면 기본 프리셋 하나로 동작한다 */ });
  }

  function resolve(profile) {
    var p = profile || {};
    var base = byId[p.designPreset] || byId.minimal || presets[0] || DEFAULT_PRESET;
    return {
      id: base.id,
      name: base.name,
      background: base.background,
      ink: base.ink,
      muted: base.muted,
      accent: hex(p.designAccent) || base.accent,
      accent2: hex(p.designAccent2) || base.accent2,
      font: base.font,
      align: p.designAlign === 'center' || p.designAlign === 'left' ? p.designAlign : base.align,
      paddingMm: base.paddingMm,
      motif: base.motif,
      fontCss: FONTS[base.font] || FONTS.sans,
    };
  }

  /* 목록 카드(91:55 DOM 카드)가 쓰는 값. 프리셋이 없으면 null 이고, 카드는 지금까지의 기본 카드(#16 정본)를 그린다. */
  function forProfile(profile) {
    var p = profile || {};
    if (!p.designPreset && !p.designAccent && !p.designAccent2 && !p.designAlign) return null;
    var d = resolve(p);
    return {
      preset: d.id,
      background: d.background,
      ink: d.ink,
      muted: d.muted,
      accent: d.accent,
      line: mix(d.ink, '#FFFFFF', 0.86),
      fontCss: d.fontCss,
      align: d.align,
    };
  }

  /* ---------- 로고 · QR ---------- */

  function logoFor(p) {
    var url = p.logoImage || p.logoThumb || '';
    if (!url) return null;
    var entry = logoCache[url];
    if (!entry) {
      entry = { img: new Image(), ready: false };
      entry.img.onload = function () { entry.ready = true; scheduleRender(); };
      entry.img.onerror = function () { entry.ready = false; };
      entry.img.src = url;
      logoCache[url] = entry;
    }
    return entry.ready ? entry.img : null;
  }

  function qrFor(url) {
    if (!url || typeof QRCode === 'undefined') return null;
    if (qrCache[url]) return qrCache[url];
    var host = document.createElement('div');
    host.style.cssText = 'position:absolute;left:-9999px;top:0';
    document.body.appendChild(host);
    try {
      new QRCode(host, { text: url, width: 256, height: 256, correctLevel: QRCode.CorrectLevel.M });
      var canvas = host.querySelector('canvas');
      if (canvas) qrCache[url] = canvas;
      return qrCache[url] || null;
    } catch (e) {
      return null;
    } finally {
      host.remove();
    }
  }

  /* ---------- 그리기 도구 ---------- */

  function setFont(c, size, weight, family) {
    c.font = (weight ? weight + ' ' : '') + size.toFixed(1) + 'px ' + family;
  }
  function fitSize(c, text, weight, family, maxPx, minPx, maxW) {
    var size = maxPx;
    setFont(c, size, weight, family);
    while (c.measureText(text).width > maxW && size > minPx) {
      size -= Math.max(1, size * 0.05);
      setFont(c, size, weight, family);
    }
    return { size: size, clipped: c.measureText(text).width > maxW };
  }
  function ellipsize(c, text, maxW) {
    if (c.measureText(text).width <= maxW) return text;
    var t = String(text);
    while (t.length > 1 && c.measureText(t + '…').width > maxW) t = t.slice(0, -1);
    return t + '…';
  }
  function noteIssue(label) {
    if (lastIssues.indexOf(label) < 0) lastIssues.push(label);
  }

  /* 연락처 한 줄. 폭이 모자라면 글자를 줄이고, 그래도 넘치면 뒤 항목부터 뺘다. */
  function contactLine(c, p, family, maxPx, maxW) {
    var parts = [p.phone, p.email, p.website ? stripUrl(p.website) : ''].filter(Boolean);
    while (true) {
      var text = parts.join('   ·   ');
      var fit = fitSize(c, text, '400', family, maxPx, px(2.1), maxW);
      if (!fit.clipped || parts.length <= 1) return { text: text, size: fit.size };
      parts.pop();
    }
  }
  function drawText(c, text, x, y, o) {
    setFont(c, o.size, o.weight || '400', o.family);
    c.fillStyle = o.color;
    c.textAlign = o.align || 'left';
    c.textBaseline = o.baseline || 'alphabetic';
    var out = ellipsize(c, text, o.maxW || 1e6);
    if (out !== text) noteIssue(o.label || '글자');
    c.fillText(out, x, y);
    return o.size;
  }
  function wrap(c, text, maxW, maxLines) {
    var words = String(text).split(/\s+/).filter(Boolean);
    var lines = [];
    var current = '';
    for (var i = 0; i < words.length; i++) {
      var next = current ? current + ' ' + words[i] : words[i];
      if (c.measureText(next).width <= maxW) {
        current = next;
      } else {
        if (current) lines.push(current);
        current = words[i];
        if (lines.length === maxLines) break;
      }
    }
    if (current && lines.length < maxLines) lines.push(current);
    if (lines.length === maxLines) {
      var last = lines[maxLines - 1];
      if (c.measureText(last).width > maxW) lines[maxLines - 1] = ellipsize(c, last, maxW);
      else if (words.join(' ').length > lines.join(' ').length) {
        lines[maxLines - 1] = ellipsize(c, last + ' …', maxW);
      }
    }
    return lines;
  }

  /* 직함·소속. 한 줄에 들어가면 한 줄로 적고, 직함이 길면 직함과 소속을 두 줄로 나눠
     소속이 잘려 사라지지 않게 한다. 줄 수가 늘어난 만큼 다음에 올 내용의 y를 돌려준다. */
  function drawRoleBlock(c, p, ax, top, o) {
    var title = text(p.title);
    var org = text(p.org);
    if (!title && !org) return top;
    var family = o.family, color = o.color, align = o.align, maxW = o.maxW;
    var weight = o.weight || '600';
    var lineFactor = o.lineFactor || 1.15;
    var combined = title && org ? title + ' · ' + org : (title || org);
    var fit = fitSize(c, combined, weight, family, o.maxPx, o.minPx, maxW);
    if (!fit.clipped) {
      drawText(c, combined, ax, top + fit.size * 0.82, {
        size: fit.size, weight: weight, family: family, color: color, align: align,
        maxW: maxW, label: o.label,
      });
      return top + fit.size * lineFactor;
    }
    var lines = [];
    if (title) {
      var ft = fitSize(c, title, weight, family, o.maxPx, o.minPx, maxW);
      lines.push({ value: title, size: ft.size, label: '직함' });
    }
    if (org) {
      var fo = fitSize(c, org, weight, family, o.maxPx, o.minPx, maxW);
      lines.push({ value: org, size: fo.size, label: '소속' });
    }
    var y = top;
    lines.forEach(function (line, i) {
      if (i) y += px(0.5);
      drawText(c, line.value, ax, y + line.size * 0.82, {
        size: line.size, weight: weight, family: family, color: color, align: align,
        maxW: maxW, label: line.label,
      });
      y += line.size * lineFactor;
    });
    return y;
  }

  /* ---------- 모티프(프리셋 모양) ---------- */

  function drawMotif(c, trim, d, side, p) {
    c.save();
    c.fillStyle = d.accent2;
    switch (d.motif) {
      case 'band':
        c.fillRect(trim.x, trim.y, px(11), trim.h);
        break;
      case 'block':
        c.fillStyle = side === 'back' ? d.accent : d.accent2;
        c.fillRect(trim.x + trim.w - px(30), trim.y, px(30), trim.h);
        break;
      case 'edge':
        c.fillRect(trim.x, trim.y + trim.h - px(6), trim.w, px(6));
        break;
      case 'frame':
        c.fillStyle = 'transparent';
        c.strokeStyle = mix(d.accent, d.background, 0.45);
        c.lineWidth = Math.max(1, px(0.5));
        c.strokeRect(trim.x + px(5), trim.y + px(5), trim.w - px(10), trim.h - px(10));
        break;
      case 'line':
        c.fillStyle = 'transparent';
        c.strokeStyle = d.accent;
        c.lineWidth = Math.max(1, px(0.3));
        c.strokeRect(trim.x + px(4), trim.y + px(4), trim.w - px(8), trim.h - px(8));
        break;
      case 'photo':
        c.fillRect(trim.x, trim.y, px(30), trim.h);
        var logo = logoFor(p);
        var bandW = px(30), bandH = trim.h;
        if (logo) {
          var scale = Math.min(bandW * 0.62 / logo.naturalWidth, bandH * 0.42 / logo.naturalHeight);
          var w = logo.naturalWidth * scale, h = logo.naturalHeight * scale;
          c.drawImage(logo, trim.x + (bandW - w) / 2, trim.y + (bandH - h) / 2, w, h);
          noteLogoDpi(w, logo);
        } else {
          /* 로고가 없으면 이름 첫 글자를 넣어 빈 띠를 매운다. */
          var initial = (p.name || '·').trim().charAt(0) || '·';
          c.save();
          c.setTransform(1, 0, 0, 1, 0, 0);
          setFont(c, px(9), '800', FONTS.sans);
          c.fillStyle = mix(d.accent, d.accent2, 0.25);
          c.textAlign = 'center';
          c.textBaseline = 'alphabetic';
          c.fillText(initial, trim.x + bandW / 2, trim.y + bandH / 2 + px(3.2));
          c.restore();
        }
        break;
      case 'dots':
        for (var x = trim.x + px(1); x < trim.x + trim.w; x += px(4.5)) {
          for (var y = trim.y + trim.h - px(11); y < trim.y + trim.h; y += px(4.5)) {
            c.beginPath();
            c.arc(x, y, px(0.45), 0, Math.PI * 2);
            c.fill();
          }
        }
        break;
      default:
        break;
    }
    c.restore();
  }

  function motifInset(d) {
    switch (d.motif) {
      case 'band':
        return { left: px(11), right: 0, top: 0, bottom: 0 };
      case 'block':
        return { left: 0, right: px(30), top: 0, bottom: 0 };
      case 'edge':
        return { left: 0, right: 0, top: 0, bottom: px(6) };
      case 'photo':
        return { left: px(30), right: 0, top: 0, bottom: 0 };
      default:
        return { left: 0, right: 0, top: 0, bottom: 0 };
    }
  }

  function noteLogoDpi(placedPx, img) {
    if (!img || !img.naturalWidth) return;
    var dpi = Math.round(img.naturalWidth / (placedPx / (CARD.dpi || 300)));
    if (dpi > 0) lastLogoDpi = dpi;
  }

  /* ---------- 앞면 ---------- */

  function drawFront(c, inner, d, p, family) {
    var centered = d.align === 'center';
    var tx = centered ? 'center' : 'left';
    var ax = centered ? inner.x + inner.w / 2 : inner.x;
    var bottom = inner.y + inner.h;

    var contacts = contactLine(c, p, family, px(2.9), inner.w);
    var contactSize = contacts.size;

    var top = inner.y;
    var logo = logoFor(p);
    if (logo && d.motif !== 'photo') {
      var lh = Math.min(px(10), inner.h * 0.2);
      var lw = lh * (logo.naturalWidth / logo.naturalHeight);
      var maxW = Math.min(inner.w * 0.5, px(32));
      if (lw > maxW) { lh = lh * (maxW / lw); lw = maxW; }
      var lx = centered ? inner.x + (inner.w - lw) / 2 : inner.x;
      c.drawImage(logo, lx, top, lw, lh);
      noteLogoDpi(lw, logo);
      top += lh + px(2.6);
    }

    var name = p.name || '이름 없음';
    var fit = fitSize(c, name, '800', family, px(7.4), px(4), inner.w);
    if (fit.clipped) noteIssue('이름');
    setFont(c, fit.size, '800', family);
    c.fillStyle = d.ink;
    c.textAlign = tx;
    c.textBaseline = 'alphabetic';
    c.fillText(name, ax, top + fit.size * 0.82);
    top += fit.size * 1.16;

    if (p.englishName) {
      top += drawText(c, p.englishName, ax, top + px(2.2), {
        size: px(3.1), family: family, color: d.muted, align: tx, maxW: inner.w, label: '영문이름',
      }) * 1.1;
    }

    if (text(p.title) || text(p.org)) {
      top += px(1.2);
      top = drawRoleBlock(c, p, ax, top, {
        family: family, color: d.ink, align: tx, maxW: inner.w, weight: '600',
        maxPx: px(3.2), minPx: px(2.4), lineFactor: 1.12, label: '직함·소속',
      });
    }

    if (p.intro) {
      var room = bottom - contactSize - px(8) - top;
      if (room > px(4)) {
        drawText(c, p.intro, ax, top + px(3.2), {
          size: px(2.8), family: family, color: d.muted, align: tx, maxW: inner.w, label: '소개',
        });
      }
    }

    if (contacts.text) {
      c.strokeStyle = d.accent;
      c.lineWidth = Math.max(1, px(0.5));
      c.beginPath();
      c.moveTo(inner.x, bottom - contactSize - px(3.2));
      c.lineTo(inner.x + (centered ? inner.w : Math.min(inner.w, px(16))), bottom - contactSize - px(3.2));
      c.stroke();
      drawText(c, contacts.text, ax, bottom, {
        size: contactSize, family: family, color: d.accent, align: tx, baseline: 'bottom', maxW: inner.w, label: '연락처',
      });
    }
  }

  /* ---------- 뒷면 ---------- */

  function drawBack(c, inner, d, p, family) {
    var centered = d.align === 'center';
    var tx = centered ? 'center' : 'left';
    var ax = centered ? inner.x + inner.w / 2 : inner.x;
    var bottom = inner.y + inner.h;
    var qr = qrFor(p.webcardUrl || '');
    var qrSize = qr ? Math.min(px(17), inner.h * 0.4) : 0;
    var qrX = inner.x + inner.w - qrSize;
    var qrY = inner.y;
    var sideW = qr ? inner.w - qrSize - px(4) : inner.w;
    /* 폭이 좀으면 QR을 아래 오른쪽으로 내리고, 글은 위쪽 전체 폭을 쓴다. */
    var qrAtBottom = !!qr && sideW < px(30);
    if (qrAtBottom) {
      qrY = inner.y + inner.h - qrSize;
      qrX = inner.x + inner.w - qrSize;
    }
    if (centered && !qrAtBottom) {
      qrX = inner.x + inner.w - qrSize;
    }
    var textW = qrAtBottom ? inner.w : sideW;
    var bottomW = qrAtBottom ? Math.max(px(18), inner.w - qrSize - px(4)) : textW;
    var bottomY = bottom;

    if (qr) {
      c.fillStyle = '#FFFFFF';
      c.fillRect(qrX, qrY, qrSize, qrSize);
      c.drawImage(qr, qrX, qrY, qrSize, qrSize);
    }

    /* 아래(주소·연락처) 블록을 먼저 잡고, 남는 높이만큼만 소개를 적는다. */
    var urlLines = [];
    if (p.webcardUrl) {
      var shortUrl = stripUrl(String(p.webcardUrl).split('#')[0]);
      var fitUrl = fitSize(c, shortUrl, '400', family, px(2.2), px(1.8), bottomW);
      urlLines = [fitUrl.clipped ? 'QR로 웹 명함 열기' : shortUrl];
    } else {
      noteIssue('웹카드 주소');
    }
    var contactParts = [p.phone, p.email].filter(Boolean);
    var contacts = contactParts.join('   ·   ');
    var urlLineH = px(3);
    var urlTop;
    var contactBase;
    var bodyBottom;
    if (qrAtBottom) {
      /* QR 옆 반자리에 연락처·주소를 세로로 쌓는다. 자리가 좁으면 두 줄로 나눈다. */
      contactBase = qrY + qrSize * 0.22;
      urlTop = contactBase + px(1.2) + (contactParts.length > 1 ? px(3.2) : 0);
      bodyBottom = qrY - px(1.5);
    } else {
      urlTop = bottomY - urlLines.length * urlLineH;
      contactBase = contacts ? urlTop - px(1.2) : urlTop;
      bodyBottom = (contacts ? contactBase - px(3.2) : urlTop) - px(1.5);
    }

    var top = inner.y;
    var name = p.name || '이름 없음';

    var fit = fitSize(c, name, '800', family, px(6.2), px(3.6), textW);
    if (fit.clipped) noteIssue('이름');
    setFont(c, fit.size, '800', family);
    c.fillStyle = d.ink;
    c.textAlign = tx;
    c.textBaseline = 'alphabetic';
    c.fillText(name, ax, top + fit.size * 0.82);
    top += fit.size * 1.16;

    if (text(p.title) || text(p.org)) {
      top = drawRoleBlock(c, p, ax, top, {
        family: family, color: d.accent, align: tx, maxW: textW, weight: '600',
        maxPx: px(3.1), minPx: px(2.3), lineFactor: 1.2, label: '직함·소속',
      });
    }
    top += px(2);

    if (p.intro) {
      setFont(c, px(3), '400', family);
      c.textAlign = tx;
      var room = bodyBottom - top;
      var maxLines = Math.max(0, Math.min(3, Math.floor(room / px(4.4))));
      if (maxLines > 0) {
        var lines = wrap(c, p.intro, textW, maxLines);
        c.fillStyle = d.muted;
        lines.forEach(function (line, i) {
          c.fillText(line, ax, top + px(3) + i * px(4.4));
        });
      } else {
        noteIssue('소개');
      }
    }

    var bottomAx = centered ? inner.x + bottomW / 2 : inner.x;
    if (qrAtBottom && contactParts.length > 1) {
      contactParts.forEach(function (part, i) {
        var f = fitSize(c, part, '400', family, px(2.9), px(2), bottomW);
        drawText(c, part, bottomAx, contactBase + i * px(3.2), {
          size: f.size, family: family, color: d.ink, align: tx, maxW: bottomW, label: '연락처',
        });
      });
    } else if (contacts) {
      var fitContacts = fitSize(c, contacts, '400', family, px(2.9), px(2.1), bottomW);
      drawText(c, contacts, bottomAx, contactBase, {
        size: fitContacts.size, family: family, color: d.ink, align: tx, maxW: bottomW, label: '연락처',
      });
    }
    urlLines.forEach(function (line, i) {
      var f = fitSize(c, line, '400', family, px(2.2), px(1.7), bottomW);
      drawText(c, line, bottomAx, urlTop + px(2.4) + i * urlLineH, {
        size: f.size, family: family, color: d.muted, align: tx, maxW: bottomW, label: '웹카드 주소',
      });
    });
  }

  /* ---------- 안내선 ---------- */

  function drawGuides(c, trim, withBleed) {
    c.save();
    c.setLineDash([px(0.7), px(0.7)]);
    c.lineWidth = Math.max(1, px(0.14));
    c.strokeStyle = '#2563EB';
    c.strokeRect(trim.x, trim.y, trim.w, trim.h);
    c.strokeStyle = '#DC2626';
    c.strokeRect(
      trim.x + px(CARD.safeMm), trim.y + px(CARD.safeMm),
      trim.w - px(CARD.safeMm) * 2, trim.h - px(CARD.safeMm) * 2
    );
    if (withBleed) {
      c.strokeStyle = '#94A3B8';
      c.strokeRect(1, 1, c.canvas.width - 2, c.canvas.height - 2);
    }
    c.restore();
  }

  function drawMarks(c, trim) {
    c.save();
    c.strokeStyle = '#111827';
    c.lineWidth = Math.max(1, px(0.15));
    var arm = px(CARD.bleedMm) * 0.6;
    var corners = [
      [trim.x, trim.y, -1, -1],
      [trim.x + trim.w, trim.y, 1, -1],
      [trim.x, trim.y + trim.h, -1, 1],
      [trim.x + trim.w, trim.y + trim.h, 1, 1],
    ];
    corners.forEach(function (k) {
      c.beginPath();
      c.moveTo(k[0] + k[2] * arm, k[1]);
      c.lineTo(k[0], k[1]);
      c.lineTo(k[0], k[1] + k[3] * arm);
      c.stroke();
    });
    c.restore();
  }

  /* ---------- 카드 그리기 ---------- */

  function drawCard(canvas, p, d, side, opts) {
    opts = opts || {};
    var withBleed = opts.bleed !== false;
    var bleed = withBleed ? px(CARD.bleedMm) : 0;
    var w = Math.round(px(CARD.widthMm) + bleed * 2);
    var h = Math.round(px(CARD.heightMm) + bleed * 2);
    canvas.width = w;
    canvas.height = h;

    var c = canvas.getContext('2d');
    lastIssues = [];
    lastLogoDpi = 0;
    c.fillStyle = d.background;
    c.fillRect(0, 0, w, h);

    var trim = { x: bleed, y: bleed, w: px(CARD.widthMm), h: px(CARD.heightMm) };
    drawMotif(c, trim, d, side, p);

    var pad = px(d.paddingMm);
    var inset = motifInset(d);
    var inner = {
      x: trim.x + pad + inset.left,
      y: trim.y + pad + inset.top,
      w: trim.w - pad * 2 - inset.left - inset.right,
      h: trim.h - pad * 2 - inset.top - inset.bottom,
    };
    var family = FONTS[d.font] || FONTS.sans;
    if (side === 'back') drawBack(c, inner, d, p, family);
    else drawFront(c, inner, d, p, family);

    if (opts.guides) drawGuides(c, trim, withBleed);
    if (opts.marks) drawMarks(c, trim);
    return { width: w, height: h };
  }

  /* ---------- 인쇄 품질 가드 ---------- */

  function guard(p, d) {
    var issues = [];
    var bodyContrast = contrast(d.ink, d.background);
    if (bodyContrast < 4.5) issues.push('본문 대비 ' + bodyContrast.toFixed(1) + ':1');
    var accentContrast = contrast(d.accent, d.background);
    if (accentContrast < 3) issues.push('강조색 대비 ' + accentContrast.toFixed(1) + ':1');
    if (lastLogoDpi && lastLogoDpi < 150) issues.push('로고 해상도 약 ' + lastLogoDpi + 'dpi');
    if (lastIssues.length) issues.push(lastIssues.join('·') + ' 잘림 위험');
    if (!hasName(p)) issues.push('이름을 입력해 주세요');
    return {
      ok: issues.length === 0,
      text: issues.length
        ? '인쇄 품질 주의 — ' + issues.join(' · ')
        : '인쇄 품질 좋음 — 300dpi, 잘림 없음, 대비 ' + bodyContrast.toFixed(1) + ':1',
    };
  }

  /* ---------- 내보내기 ---------- */

  function download(blob, name) {
    var a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = name;
    document.body.appendChild(a);
    a.click();
    a.remove();
    setTimeout(function () { URL.revokeObjectURL(a.href); }, 2000);
  }

  function bytesFromDataUrl(url) {
    var bin = atob(url.split(',')[1]);
    var out = new Uint8Array(bin.length);
    for (var i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
    return out;
  }

  /* 아주 작은 PDF 작성기. 이미지(DCTDecode)만 넣는다. 외부 라이브러리를 쓰지 않는다. */
  function buildPdf(pages) {
    var PT = 72 / 25.4;
    var objs = [];
    var kids = [];
    pages.forEach(function (page, i) {
      var pageNum = 3 + i * 3;
      var pw = (page.widthMm * PT).toFixed(2);
      var ph = (page.heightMm * PT).toFixed(2);
      var content = 'q ' + pw + ' 0 0 ' + ph + ' 0 0 cm /Im0 Do Q';
      objs.push({
        num: pageNum,
        text: '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ' + pw + ' ' + ph + '] ' +
          '/Resources << /XObject << /Im0 ' + (pageNum + 2) + ' 0 R >> >> /Contents ' + (pageNum + 1) + ' 0 R >>',
      });
      objs.push({ num: pageNum + 1, text: '<< /Length ' + content.length + ' >>\nstream\n' + content + '\nendstream' });
      objs.push({ num: pageNum + 2, jpeg: page.jpeg, w: page.pxW, h: page.pxH });
      kids.push(pageNum + ' 0 R');
    });
    objs.push({ num: 1, text: '<< /Type /Catalog /Pages 2 0 R >>' });
    objs.push({ num: 2, text: '<< /Type /Pages /Count ' + pages.length + ' /Kids [' + kids.join(' ') + '] >>' });
    objs.sort(function (a, b) { return a.num - b.num; });

    var chunks = [];
    var offsets = {};
    var pos = 0;
    function push(u8) { chunks.push(u8); pos += u8.length; }
    function pushStr(s) {
      var a = new Uint8Array(s.length);
      for (var i = 0; i < s.length; i++) a[i] = s.charCodeAt(i) & 0xff;
      push(a);
    }

    pushStr('%PDF-1.4\n%\xE2\xE3\xCF\xD3\n');
    objs.forEach(function (o) {
      offsets[o.num] = pos;
      pushStr(o.num + ' 0 obj\n');
      if (o.jpeg) {
        pushStr('<< /Type /XObject /Subtype /Image /Width ' + o.w + ' /Height ' + o.h +
          ' /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length ' + o.jpeg.length + ' >>\nstream\n');
        push(o.jpeg);
        pushStr('\nendstream\nendobj\n');
      } else {
        pushStr(o.text + '\nendobj\n');
      }
    });

    var size = objs.length + 1;
    var startxref = pos;
    var xref = 'xref\n0 ' + size + '\n0000000000 65535 f \n';
    for (var n = 1; n < size; n++) {
      xref += ('0000000000' + offsets[n]).slice(-10) + ' 00000 n \n';
    }
    xref += 'trailer\n<< /Size ' + size + ' /Root 1 0 R >>\nstartxref\n' + startxref + '\n%%EOF\n';
    pushStr(xref);

    var total = chunks.reduce(function (sum, ch) { return sum + ch.length; }, 0);
    var out = new Uint8Array(total);
    var off = 0;
    chunks.forEach(function (ch) { out.set(ch, off); off += ch.length; });
    return out;
  }

  function exportPng() {
    var p = profile();
    if (!hasName(p)) {
      setStatus('이름을 입력해 주세요 — 이름을 입력하면 PNG로 저장할 수 있어요.', true);
      return;
    }
    var d = resolve(p);
    var canvas = document.createElement('canvas');
    drawCard(canvas, p, d, state.side, { bleed: false, guides: false });
    var name = 'card-' + d.id + '-' + (state.side === 'back' ? 'back' : 'front') + '-' + canvas.width + 'x' + canvas.height + '.png';
    canvas.toBlob(function (blob) {
      if (!blob) { setStatus('PNG를 만들지 못했습니다. 브라우저를 바꿔 주세요.', true); return; }
      download(blob, name);
      setStatus('PNG 저장: ' + name + ' (' + canvas.width + '×' + canvas.height + 'px, 300dpi)', false);
    }, 'image/png');
  }

  function exportPdf() {
    var p = profile();
    if (!hasName(p)) {
      setStatus('이름을 입력해 주세요 — 이름을 입력하면 PDF로 저장할 수 있어요.', true);
      return;
    }
    var d = resolve(p);
    var pages = [];
    ['front', 'back'].forEach(function (side) {
      var canvas = document.createElement('canvas');
      drawCard(canvas, p, d, side, { bleed: true, guides: false, marks: true });
      var url = canvas.toDataURL('image/jpeg', 0.95);
      pages.push({
        jpeg: bytesFromDataUrl(url),
        pxW: canvas.width,
        pxH: canvas.height,
        widthMm: CARD.widthMm + CARD.bleedMm * 2,
        heightMm: CARD.heightMm + CARD.bleedMm * 2,
      });
    });
    var bytes = buildPdf(pages);
    download(new Blob([bytes], { type: 'application/pdf' }), 'card-' + d.id + '-print.pdf');
    setStatus('PDF 저장: 앞·뒤 2페이지, ' + pages[0].widthMm + '×' + pages[0].heightMm + 'mm(재단 3mm 포함), ' +
      Math.round(bytes.length / 1024) + 'KB', false);
  }

  /* ---------- 화면 ---------- */

  function bridge() { return window.DualCardBridge || null; }

  /* 프로필 사본 + 웹카드 주소. 원본 프로필에 값을 더하지 않는다(저장 JSON을 바꾸지 않는다). */
  function profile() {
    var b = bridge();
    if (!b) return {};
    var live = b.profile() || {};
    var copy = {};
    Object.keys(live).forEach(function (k) { copy[k] = live[k]; });
    copy.webcardUrl = b.webcard ? b.webcard() : '';
    return copy;
  }

  function setStatus(text, warn) {
    if (!ui.guard) return;
    ui.guard.textContent = text;
    ui.guard.className = 'design-guard ' + (warn ? 'warn' : 'ok');
  }

  function scheduleRender() {
    if (scheduleRender.pending) return;
    scheduleRender.pending = true;
    setTimeout(function () { scheduleRender.pending = false; render(); }, 16);
  }

  function syncChips() {
    if (!ui.chips) return;
    var active = state.preset || resolve(profile()).id;
    Array.prototype.forEach.call(ui.chips.children, function (chip) {
      chip.setAttribute('aria-pressed', chip.dataset.id === active ? 'true' : 'false');
    });
  }

  function syncColors(d) {
    if (!ui.accent) return;
    ui.accent.value = d.accent.toLowerCase();
    ui.accent2.value = d.accent2.toLowerCase();
    ui.align.textContent = d.align === 'center' ? '왼쪽 정렬' : '가운데 정렬';
    ui.side.textContent = state.side === 'back' ? '앞면 보기' : '뒷면 보기';
  }

  function render() {
    if (!ui.canvas) return;
    var p = profile();
    var d = resolve(p);
    drawCard(ui.canvas, p, d, state.side, { guides: state.guides, bleed: true });
    var g = guard(p, d);
    setStatus(g.text, !g.ok);
    var named = hasName(p);
    ui.cap.textContent = (state.side === 'back' ? '뒷면' : '앞면') + ' · ' + d.name +
      ' · 91×55mm' + (state.guides ? ' · 파란 점선=재단, 빨간 점선=안전 여백 4mm' : '');
    if (ui.png) {
      ui.png.textContent = (state.side === 'back' ? '뒷면' : '앞면') + ' PNG 저장';
      ui.png.disabled = !named;
    }
    if (ui.pdf) ui.pdf.disabled = !named;
    syncChips();
    syncColors(d);
  }

  /* 프로필을 전환하거나 편집기 필드를 바꾸면, 별도로 「디자인 만들기」를 누르지 않아도
     그 프로필의 디자인 값으로 맞추고 캔버스를 다시 그린다. */
  function syncFromProfile() {
    var p = profile();
    state.preset = p.designPreset || '';
    state.accent = p.designAccent || '';
    state.accent2 = p.designAccent2 || '';
    state.align = p.designAlign || '';
  }

  function refresh() {
    if (!ui.canvas) return;
    syncFromProfile();
    render();
  }

  function save(fields) {
    var b = bridge();
    if (!b) return;
    b.saveDesign(fields);
  }

  function choosePreset(id) {
    state.preset = id;
    save({ designPreset: id, designAccent: '', designAccent2: '', designAlign: '' });
    render();
  }

  function buildUi() {
    var host = document.getElementById('designApp');
    if (!host) return false;
    host.innerHTML = [
      '<p class="hint">스타일을 고르면 앞면·뒷면 시안을 바로 만듭니다. 지금 입력한 명함 값을 쓰고, 만든 디자인은 명함에 저장되어 목록 카드에도 그대로 보입니다.</p>',
      '<div class="design-chips" id="designChips" role="group" aria-label="디자인 스타일"></div>',
      '<div class="row" style="margin-top:4px">',
      '<button type="button" class="primary" id="designGenerate">디자인 만들기</button>',
      '<button type="button" id="designSide">뒷면 보기</button>',
      '<button type="button" id="designAlign">가운데 정렬</button>',
      '</div>',
      '<div class="design-stage"><canvas id="designCanvas" width="1146" height="721" aria-label="명함 시안"></canvas></div>',
      '<p class="design-cap" id="designCap"></p>',
      '<div class="design-colors">',
      '<label>강조색 <input type="color" id="designAccent" value="#2563eb"></label>',
      '<label>두 번째 색 <input type="color" id="designAccent2" value="#e8eef7"></label>',
      '<label class="design-toggle"><input type="checkbox" id="designGuides" checked> 재단·안전 여백 보기</label>',
      '</div>',
      '<p class="design-guard" id="designGuard" role="status"></p>',
      '<div class="row">',
      '<button type="button" id="designPng" title="지금 보고 있는 면을 1075×650px PNG로 저장">앞면 PNG 저장</button>',
      '<button type="button" id="designPdf">인쇄용 PDF 저장 (앞·뒤)</button>',
      '</div>',
      '<p class="design-print">인쇄할 때는 이 파일을 인쇄소에 주세요. 실제 색·재단 결과는 인쇄소에 확인하세요.</p>',
      '<p class="hint">PNG는 지금 보고 있는 면을 재단선 없는 91×55mm(300dpi, 1075×650px)로 저장하고, PDF는 재단 여백 3mm를 더한 97×61mm 두 페이지(앞·뒤)입니다. 안내선은 화면에만 보이고 저장 파일에는 들어가지 않습니다. PNG·PDF는 이 브라우저에서만 만들어지고 어디에도 올라가지 않습니다.</p>',
    ].join('');

    ui.chips = document.getElementById('designChips');
    ui.canvas = document.getElementById('designCanvas');
    ui.cap = document.getElementById('designCap');
    ui.guard = document.getElementById('designGuard');
    ui.accent = document.getElementById('designAccent');
    ui.accent2 = document.getElementById('designAccent2');
    ui.align = document.getElementById('designAlign');
    ui.side = document.getElementById('designSide');
    ui.png = document.getElementById('designPng');
    ui.pdf = document.getElementById('designPdf');

    presets.forEach(function (p) {
      var chip = document.createElement('button');
      chip.type = 'button';
      chip.className = 'design-chip';
      chip.dataset.id = p.id;
      chip.textContent = p.name;
      chip.setAttribute('aria-pressed', 'false');
      chip.addEventListener('click', function () { choosePreset(p.id); });
      ui.chips.appendChild(chip);
    });

    document.getElementById('designGenerate').addEventListener('click', function () {
      var saved = profile().designPreset;
      choosePreset(state.preset || saved || 'minimal');
      setStatus('디자인을 만들었습니다. 스타일·색·정렬을 바꾸면 바로 반영됩니다.', false);
    });
    ui.side.addEventListener('click', function () {
      state.side = state.side === 'back' ? 'front' : 'back';
      render();
    });
    ui.align.addEventListener('click', function () {
      var next = resolve(profile()).align === 'center' ? 'left' : 'center';
      state.align = next;
      save({ designAlign: next });
      render();
    });
    [ui.accent, ui.accent2].forEach(function (input) {
      input.addEventListener('input', function () {
        save({ designAccent: ui.accent.value, designAccent2: ui.accent2.value });
        render();
      });
    });
    document.getElementById('designGuides').addEventListener('change', function () {
      state.guides = this.checked;
      render();
    });
    document.getElementById('designPng').addEventListener('click', exportPng);
    document.getElementById('designPdf').addEventListener('click', exportPdf);

    return true;
  }

  function init() {
    syncFromProfile();
    state.side = 'front';
    if (buildUi()) render();
    window.addEventListener('resize', scheduleRender);
  }

  window.DualCardDesignStyles = { forProfile: forProfile, presets: function () { return presets; } };
  window.DualCardDesign = { refresh: refresh };

  function start() {
    loadPresets().then(function () {
      var host = document.getElementById('designApp');
      if (!host) return;
      init();
      var b = bridge();
      if (b && b.rerenderList) b.rerenderList();
    });
  }

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', start);
  else start();
})();
