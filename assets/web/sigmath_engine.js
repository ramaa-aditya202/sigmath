/**
 * Sigmath Deterministic GSAP + KaTeX + SVG Storyboard Renderer v1.
 * All visual & equation primitives are built from declarative JSON (no eval).
 */
(function (global) {
  const SVG_NS = 'http://www.w3.org/2000/svg';
  const SVG_W = 600;
  const SVG_H = 300;
  const PAD = 34;

  let masterTimeline = null;
  let sceneStarts = [];
  let sceneEnds = [];
  let sceneMeta = [];
  let currentSceneIdx = 0;
  let lastEmitMs = 0;

  // Shared coordinate state for SVG axes or 2D geometry
  let coordState = {
    xMin: -5,
    xMax: 5,
    yMin: -4,
    yMax: 4,
    isGeo: false,
  };

  function el(id) {
    return document.getElementById(id);
  }

  function callFlutter(handlerName, payload) {
    try {
      if (
        global.SigmathBridge &&
        typeof global.SigmathBridge.postMessage === 'function'
      ) {
        global.SigmathBridge.postMessage(
          JSON.stringify({ event: handlerName, payload: payload })
        );
      }
    } catch (_) {
      // Ignore outside Flutter WebView
    }
  }

  function svgCreate(tag, attrs) {
    const node = document.createElementNS(SVG_NS, tag);
    if (attrs) {
      for (const key of Object.keys(attrs)) {
        node.setAttribute(key, String(attrs[key]));
      }
    }
    return node;
  }

  function toSvgX(x) {
    const span = coordState.xMax - coordState.xMin || 1;
    return PAD + ((x - coordState.xMin) / span) * (SVG_W - PAD * 2);
  }

  function toSvgY(y) {
    const span = coordState.yMax - coordState.yMin || 1;
    return SVG_H - PAD - ((y - coordState.yMin) / span) * (SVG_H - PAD * 2);
  }

  function renderLatex(container, latexText) {
    if (global.katex && typeof global.katex.render === 'function') {
      global.katex.render(String(latexText || ''), container, {
        displayMode: true,
        throwOnError: false,
        strict: false,
      });
    } else {
      container.textContent = String(latexText || '');
    }
  }

  function computeSceneIndex(timeSec) {
    if (sceneStarts.length === 0) return 0;
    for (let i = sceneStarts.length - 1; i >= 0; i--) {
      if (timeSec >= sceneStarts[i] - 0.02) {
        return i;
      }
    }
    return 0;
  }

  function updateHeaderForScene(idx) {
    const meta = sceneMeta[idx];
    if (!meta) return;
    const pill = el('scene-pill');
    const title = el('scene-title');
    if (pill) pill.textContent = `${meta.label || 'Adegan'} ${idx + 1}/${sceneMeta.length}`;
    if (title) title.textContent = meta.title || '';
  }

  function emitTimelineUpdate(force) {
    if (!masterTimeline) return;
    const now = performance.now();
    if (!force && now - lastEmitMs < 40) return;
    lastEmitMs = now;

    const total = masterTimeline.duration() || 1;
    const current = masterTimeline.time();
    const progress = masterTimeline.progress();
    const idx = computeSceneIndex(current);

    if (idx !== currentSceneIdx) {
      currentSceneIdx = idx;
      updateHeaderForScene(idx);
      callFlutter('onSceneChange', { sceneIndex: idx });
    }

    callFlutter('onTimelineUpdate', {
      progress: progress,
      currentTime: current,
      totalDuration: total,
      sceneIndex: idx,
      isPlaying: masterTimeline.isActive() && !masterTimeline.paused(),
    });
  }

  function animateStrokeDraw(tl, pathEl, startTime, duration) {
    let length = 400;
    try {
      if (typeof pathEl.getTotalLength === 'function') {
        length = Math.max(20, pathEl.getTotalLength());
      }
    } catch (_) {}
    gsap.set(pathEl, {
      strokeDasharray: length,
      strokeDashoffset: length,
      opacity: 1,
    });
    tl.to(
      pathEl,
      { strokeDashoffset: 0, duration: Math.max(0.25, duration), ease: 'power2.out' },
      startTime
    );
  }

  function clearVisualSvg() {
    const svg = el('visual-svg');
    if (svg) svg.innerHTML = '';
  }

  function hasAnyVisualAction(storyboard) {
    const visualTypes = new Set([
      'draw_axes',
      'plot_function',
      'plot_point',
      'shade_area',
      'annotate_tangent',
      'number_line',
      'draw_polygon',
      'draw_circle',
      'draw_segment',
      'mark_angle',
      'label_side',
    ]);
    for (const s of storyboard.scenes || []) {
      for (const a of s.actions || []) {
        if (visualTypes.has(a.type)) return true;
      }
    }
    return false;
  }

  function applyGeometryBounds(actions) {
    const xs = [];
    const ys = [];
    for (const a of actions) {
      if (Array.isArray(a.points)) {
        for (const p of a.points) {
          if (typeof p.x === 'number' && typeof p.y === 'number') {
            xs.push(p.x);
            ys.push(p.y);
          }
        }
      }
      for (const k of ['from', 'to', 'vertex', 'center']) {
        if (a[k] && typeof a[k].x === 'number' && typeof a[k].y === 'number') {
          xs.push(a[k].x);
          ys.push(a[k].y);
        }
      }
      if (a.type === 'draw_circle' && a.center && typeof a.r === 'number') {
        xs.push(a.center.x - a.r, a.center.x + a.r);
        ys.push(a.center.y - a.r, a.center.y + a.r);
      }
    }
    if (xs.length >= 2 && ys.length >= 2) {
      const minX = Math.min(...xs);
      const maxX = Math.max(...xs);
      const minY = Math.min(...ys);
      const maxY = Math.max(...ys);
      const padX = Math.max(0.8, (maxX - minX) * 0.25);
      const padY = Math.max(0.8, (maxY - minY) * 0.25);
      coordState = {
        xMin: minX - padX,
        xMax: maxX + padX,
        yMin: minY - padY,
        yMax: maxY + padY,
        isGeo: true,
      };
    }
  }

  function buildAction(tl, action, startTime, actionDur, eqZone, svg, eqRegistry) {
    const type = action.type;
    const accent = action.accent || 'white';

    if (type === 'show_equation' || type === 'transform_equation') {
      const card = document.createElement('div');
      card.className = `eq-card accent-${accent}`;
      if (action.id) eqRegistry[action.id] = card;
      renderLatex(card, action.latex || '');
      eqZone.appendChild(card);

      gsap.set(card, { opacity: 0, y: 14, scale: 0.97 });
      tl.to(
        card,
        {
          opacity: 1,
          y: 0,
          scale: 1,
          duration: Math.min(0.65, actionDur),
          ease: 'power2.out',
          onStart: () => {
            eqZone.scrollTop = eqZone.scrollHeight;
          },
        },
        startTime
      );
      return;
    }

    if (type === 'highlight_term') {
      const target = action.targetId ? eqRegistry[action.targetId] : eqZone.lastElementChild;
      if (target) {
        tl.to(
          target,
          {
            boxShadow: '0 0 24px rgba(255, 121, 102, 0.45)',
            borderColor: '#ff7966',
            scale: 1.02,
            duration: 0.35,
            yoyo: true,
            repeat: 1,
          },
          startTime
        );
      }
      return;
    }

    if (type === 'step_note') {
      const note = document.createElement('div');
      note.className = 'step-note';
      note.textContent = action.text || '';
      eqZone.appendChild(note);
      gsap.set(note, { opacity: 0, x: -10 });
      tl.to(
        note,
        {
          opacity: 1,
          x: 0,
          duration: Math.min(0.45, actionDur),
          onStart: () => {
            eqZone.scrollTop = eqZone.scrollHeight;
          },
        },
        startTime
      );
      return;
    }

    if (type === 'final_answer') {
      const box = document.createElement('div');
      box.className = 'final-answer-card';
      const badge = document.createElement('div');
      badge.className = 'final-badge';
      badge.textContent = action.label || 'Hasil Akhir';
      const mathDiv = document.createElement('div');
      renderLatex(mathDiv, action.latex || '');
      box.appendChild(badge);
      box.appendChild(mathDiv);
      eqZone.appendChild(box);
      gsap.set(box, { opacity: 0, scale: 0.92 });
      tl.to(
        box,
        {
          opacity: 1,
          scale: 1,
          duration: Math.min(0.65, actionDur),
          ease: 'back.out(1.4)',
          onStart: () => {
            eqZone.scrollTop = eqZone.scrollHeight;
          },
        },
        startTime
      );
      return;
    }

    if (type === 'clear_visual') {
      const g = svgCreate('g');
      svg.appendChild(g);
      tl.call(() => clearVisualSvg(), null, startTime);
      return;
    }

    if (type === 'draw_axes') {
      const xr = Array.isArray(action.xRange) ? action.xRange : [-5, 5];
      const yr = Array.isArray(action.yRange) ? action.yRange : [-4, 4];
      coordState = {
        xMin: Number(xr[0]),
        xMax: Number(xr[1]),
        yMin: Number(yr[0]),
        yMax: Number(yr[1]),
        isGeo: false,
      };

      const g = svgCreate('g', { opacity: 0 });
      // Grid lines
      const xStep = Math.max(1, Math.round((coordState.xMax - coordState.xMin) / 8));
      for (let x = Math.ceil(coordState.xMin); x <= coordState.xMax; x += xStep) {
        const sx = toSvgX(x);
        g.appendChild(
          svgCreate('line', {
            x1: sx,
            y1: PAD,
            x2: sx,
            y2: SVG_H - PAD,
            stroke: 'rgba(255,255,255,0.06)',
            'stroke-width': 1,
          })
        );
        if (x !== 0) {
          const t = svgCreate('text', {
            x: sx,
            y: Math.min(SVG_H - 12, Math.max(20, toSvgY(0) + 14)),
            'text-anchor': 'middle',
            class: 'svg-axis-label',
          });
          t.textContent = String(x);
          g.appendChild(t);
        }
      }

      const yStep = Math.max(1, Math.round((coordState.yMax - coordState.yMin) / 6));
      for (let y = Math.ceil(coordState.yMin); y <= coordState.yMax; y += yStep) {
        const sy = toSvgY(y);
        g.appendChild(
          svgCreate('line', {
            x1: PAD,
            y1: sy,
            x2: SVG_W - PAD,
            y2: sy,
            stroke: 'rgba(255,255,255,0.06)',
            'stroke-width': 1,
          })
        );
        if (y !== 0) {
          const t = svgCreate('text', {
            x: Math.max(16, Math.min(SVG_W - 20, toSvgX(0) - 10)),
            y: sy + 3,
            'text-anchor': 'end',
            class: 'svg-axis-label',
          });
          t.textContent = String(y);
          g.appendChild(t);
        }
      }

      // X and Y main axes
      const y0 = Math.min(SVG_H - PAD, Math.max(PAD, toSvgY(0)));
      const x0 = Math.min(SVG_W - PAD, Math.max(PAD, toSvgX(0)));
      g.appendChild(
        svgCreate('line', {
          x1: PAD,
          y1: y0,
          x2: SVG_W - PAD,
          y2: y0,
          stroke: '#666680',
          'stroke-width': 1.6,
        })
      );
      g.appendChild(
        svgCreate('line', {
          x1: x0,
          y1: PAD,
          x2: x0,
          y2: SVG_H - PAD,
          stroke: '#666680',
          'stroke-width': 1.6,
        })
      );
      svg.appendChild(g);
      tl.to(g, { opacity: 1, duration: Math.min(0.6, actionDur) }, startTime);
      return;
    }

    if (type === 'plot_function') {
      const fn = global.SigmathExpr.compile(action.expr || 'x');
      const samples = 140;
      let d = '';
      let penDown = false;
      for (let i = 0; i <= samples; i++) {
        const x = coordState.xMin + (i / samples) * (coordState.xMax - coordState.xMin);
        const y = fn(x);
        if (!Number.isFinite(y) || y < coordState.yMin - 3 || y > coordState.yMax + 3) {
          penDown = false;
          continue;
        }
        const sx = toSvgX(x).toFixed(2);
        const sy = Math.min(SVG_H - 6, Math.max(6, toSvgY(y))).toFixed(2);
        d += penDown ? ` L ${sx} ${sy}` : ` M ${sx} ${sy}`;
        penDown = true;
      }

      const color = action.color || '#00FAD9';
      const path = svgCreate('path', {
        d: d.trim(),
        fill: 'none',
        stroke: color,
        'stroke-width': 3,
        'stroke-linecap': 'round',
        opacity: 0,
      });
      svg.appendChild(path);
      animateStrokeDraw(tl, path, startTime, Math.min(1.1, actionDur));

      if (action.label) {
        const lbl = svgCreate('text', {
          x: SVG_W - PAD - 6,
          y: PAD + 14,
          'text-anchor': 'end',
          fill: color,
          class: 'svg-label',
          opacity: 0,
        });
        lbl.textContent = action.label;
        svg.appendChild(lbl);
        tl.to(lbl, { opacity: 1, duration: 0.35 }, startTime + 0.3);
      }
      return;
    }

    if (type === 'shade_area') {
      const fn = global.SigmathExpr.compile(action.expr || 'x');
      const fromX = typeof action.from === 'number' ? action.from : coordState.xMin;
      const toX = typeof action.to === 'number' ? action.to : coordState.xMax;
      const yBase = toSvgY(0);
      const steps = 60;
      let d = `M ${toSvgX(fromX).toFixed(2)} ${yBase.toFixed(2)}`;
      for (let i = 0; i <= steps; i++) {
        const x = fromX + (i / steps) * (toX - fromX);
        const y = fn(x);
        if (Number.isFinite(y)) {
          d += ` L ${toSvgX(x).toFixed(2)} ${toSvgY(y).toFixed(2)}`;
        }
      }
      d += ` L ${toSvgX(toX).toFixed(2)} ${yBase.toFixed(2)} Z`;
      const area = svgCreate('path', {
        d,
        fill: action.color || 'rgba(0, 250, 217, 0.22)',
        stroke: 'none',
        opacity: 0,
      });
      svg.appendChild(area);
      tl.to(area, { opacity: 0.75, duration: Math.min(0.6, actionDur) }, startTime);
      return;
    }

    if (type === 'annotate_tangent') {
      const fn = global.SigmathExpr.compile(action.expr || 'x');
      const x0 = Number(action.x || 0);
      const h = 0.001;
      const y0 = fn(x0);
      const slope = (fn(x0 + h) - fn(x0 - h)) / (2 * h);
      const x1 = coordState.xMin;
      const x2 = coordState.xMax;
      const y1 = y0 + slope * (x1 - x0);
      const y2 = y0 + slope * (x2 - x0);
      const line = svgCreate('line', {
        x1: toSvgX(x1),
        y1: toSvgY(y1),
        x2: toSvgX(x2),
        y2: toSvgY(y2),
        stroke: action.color || '#FF7966',
        'stroke-width': 2.2,
        'stroke-dasharray': '6 4',
        opacity: 0,
      });
      svg.appendChild(line);
      tl.to(line, { opacity: 1, duration: 0.5 }, startTime);
      return;
    }

    if (type === 'plot_point') {
      const sx = toSvgX(Number(action.x || 0));
      const sy = toSvgY(Number(action.y || 0));
      const color = action.color || '#FF7966';
      const g = svgCreate('g', { opacity: 0 });
      g.appendChild(
        svgCreate('circle', {
          cx: sx,
          cy: sy,
          r: 10,
          fill: color,
          opacity: 0.22,
        })
      );
      g.appendChild(
        svgCreate('circle', {
          cx: sx,
          cy: sy,
          r: 5,
          fill: color,
          stroke: '#FFFFFF',
          'stroke-width': 1.5,
        })
      );
      if (action.label) {
        const txt = svgCreate('text', {
          x: sx,
          y: sy - 13,
          'text-anchor': 'middle',
          class: 'svg-label',
        });
        txt.textContent = action.label;
        g.appendChild(txt);
      }
      svg.appendChild(g);
      tl.to(g, { opacity: 1, duration: 0.45, ease: 'back.out(1.6)' }, startTime);
      return;
    }

    if (type === 'number_line') {
      const minV = typeof action.min === 'number' ? action.min : -5;
      const maxV = typeof action.max === 'number' ? action.max : 5;
      const mapX = (v) => PAD + ((v - minV) / (maxV - minV || 1)) * (SVG_W - PAD * 2);
      const cy = SVG_H * 0.55;

      const g = svgCreate('g', { opacity: 0 });
      // Main line
      g.appendChild(
        svgCreate('line', {
          x1: PAD - 10,
          y1: cy,
          x2: SVG_W - PAD + 10,
          y2: cy,
          stroke: '#83839C',
          'stroke-width': 2.5,
        })
      );
      // Ticks
      for (let v = Math.ceil(minV); v <= maxV; v++) {
        const tx = mapX(v);
        g.appendChild(
          svgCreate('line', {
            x1: tx,
            y1: cy - 7,
            x2: tx,
            y2: cy + 7,
            stroke: '#83839C',
            'stroke-width': 1.5,
          })
        );
        const lbl = svgCreate('text', {
          x: tx,
          y: cy + 24,
          'text-anchor': 'middle',
          class: 'svg-axis-label',
        });
        lbl.textContent = String(v);
        g.appendChild(lbl);
      }
      svg.appendChild(g);
      tl.to(g, { opacity: 1, duration: 0.45 }, startTime);

      const intervals = Array.isArray(action.intervals) ? action.intervals : [];
      intervals.forEach((iv) => {
        const fromV = typeof iv.from === 'number' ? iv.from : minV;
        const toV = typeof iv.to === 'number' ? iv.to : maxV;
        const color = iv.color || '#00FAD9';
        const sx1 = mapX(fromV);
        const sx2 = iv.to == null ? SVG_W - PAD + 8 : mapX(toV);

        const ray = svgCreate('line', {
          x1: sx1,
          y1: cy,
          x2: sx2,
          y2: cy,
          stroke: color,
          'stroke-width': 5,
          'stroke-linecap': 'round',
          opacity: 0,
        });
        svg.appendChild(ray);
        animateStrokeDraw(tl, ray, startTime + 0.2, 0.65);

        if (typeof iv.from === 'number') {
          const dot = svgCreate('circle', {
            cx: sx1,
            cy: cy,
            r: 7,
            fill: iv.inclusiveFrom ? color : '#1C1C23',
            stroke: color,
            'stroke-width': 3,
            opacity: 0,
          });
          svg.appendChild(dot);
          tl.to(dot, { opacity: 1, duration: 0.35 }, startTime + 0.25);
        }
        if (iv.label) {
          const lbl = svgCreate('text', {
            x: (sx1 + sx2) / 2,
            y: cy - 22,
            'text-anchor': 'middle',
            fill: color,
            class: 'svg-label',
            opacity: 0,
          });
          lbl.textContent = iv.label;
          svg.appendChild(lbl);
          tl.to(lbl, { opacity: 1, duration: 0.35 }, startTime + 0.4);
        }
      });
      return;
    }

    if (type === 'draw_polygon') {
      const pts = Array.isArray(action.points) ? action.points : [];
      if (pts.length < 2) return;
      const color = action.color || '#00FAD9';
      let d = '';
      pts.forEach((p, idx) => {
        const sx = toSvgX(p.x).toFixed(2);
        const sy = toSvgY(p.y).toFixed(2);
        d += idx === 0 ? `M ${sx} ${sy}` : ` L ${sx} ${sy}`;
      });
      d += ' Z';

      const poly = svgCreate('path', {
        d,
        fill: 'rgba(0, 250, 217, 0.08)',
        stroke: color,
        'stroke-width': 3,
        'stroke-linejoin': 'round',
        opacity: 0,
      });
      svg.appendChild(poly);
      animateStrokeDraw(tl, poly, startTime, Math.min(0.9, actionDur));

      pts.forEach((p) => {
        if (!p.label) return;
        const sx = toSvgX(p.x);
        const sy = toSvgY(p.y);
        const lbl = svgCreate('text', {
          x: sx - 10,
          y: sy - 8,
          class: 'svg-label',
          opacity: 0,
        });
        lbl.textContent = p.label;
        svg.appendChild(lbl);
        tl.to(lbl, { opacity: 1, duration: 0.35 }, startTime + 0.3);
      });
      return;
    }

    if (type === 'draw_circle') {
      const c = action.center || { x: 0, y: 0 };
      const sx = toSvgX(c.x);
      const sy = toSvgY(c.y);
      const rx = Math.abs(toSvgX(c.x + Number(action.r || 1)) - sx);
      const circle = svgCreate('circle', {
        cx: sx,
        cy: sy,
        r: rx,
        fill: 'rgba(173, 123, 255, 0.08)',
        stroke: action.color || '#AD7BFF',
        'stroke-width': 2.8,
        opacity: 0,
      });
      svg.appendChild(circle);
      animateStrokeDraw(tl, circle, startTime, 0.8);
      return;
    }

    if (type === 'draw_segment') {
      const from = action.from || { x: 0, y: 0 };
      const to = action.to || { x: 1, y: 1 };
      const seg = svgCreate('line', {
        x1: toSvgX(from.x),
        y1: toSvgY(from.y),
        x2: toSvgX(to.x),
        y2: toSvgY(to.y),
        stroke: action.color || '#FF7966',
        'stroke-width': 2.6,
        opacity: 0,
      });
      svg.appendChild(seg);
      animateStrokeDraw(tl, seg, startTime, 0.6);
      return;
    }

    if (type === 'mark_angle') {
      const v = action.vertex || { x: 0, y: 0 };
      const sx = toSvgX(v.x);
      const sy = toSvgY(v.y);
      const color = action.color || '#FF7966';
      const mark = action.rightAngle
        ? svgCreate('path', {
            d: `M ${sx} ${sy - 18} L ${sx + 18} ${sy - 18} L ${sx + 18} ${sy}`,
            fill: 'none',
            stroke: color,
            'stroke-width': 2.2,
            opacity: 0,
          })
        : svgCreate('circle', {
            cx: sx,
            cy: sy,
            r: 14,
            fill: 'none',
            stroke: color,
            'stroke-width': 2,
            opacity: 0,
          });
      svg.appendChild(mark);
      tl.to(mark, { opacity: 1, duration: 0.4 }, startTime);
      return;
    }

    if (type === 'label_side') {
      const from = action.from || { x: 0, y: 0 };
      const to = action.to || { x: 1, y: 1 };
      const mx = (toSvgX(from.x) + toSvgX(to.x)) / 2;
      const my = (toSvgY(from.y) + toSvgY(to.y)) / 2;
      const off = Array.isArray(action.offset) ? action.offset : [0, -10];
      const txt = svgCreate('text', {
        x: mx + Number(off[0] || 0),
        y: my + Number(off[1] || 0),
        'text-anchor': 'middle',
        fill: action.color || '#FFA699',
        class: 'svg-label',
        opacity: 0,
      });
      txt.textContent = action.label || '';
      svg.appendChild(txt);
      tl.to(txt, { opacity: 1, duration: 0.4 }, startTime);
    }
  }

  function loadStoryboard(storyboard, sceneDurationsSec) {
    if (masterTimeline) {
      masterTimeline.kill();
      masterTimeline = null;
    }

    const eqZone = el('equation-zone');
    const visualZone = el('visual-zone');
    const svg = el('visual-svg');

    eqZone.innerHTML = '';
    clearVisualSvg();

    const showVisual =
      storyboard.layout !== 'equation_only' && hasAnyVisualAction(storyboard);
    if (showVisual) {
      visualZone.classList.remove('hidden');
    } else {
      visualZone.classList.add('hidden');
    }

    // Collect geometry actions to auto-fit coordinate bounds before building
    const allActions = [];
    for (const s of storyboard.scenes || []) {
      for (const a of s.actions || []) allActions.push(a);
    }
    const hasAxes = allActions.some((a) => a.type === 'draw_axes');
    if (!hasAxes) {
      applyGeometryBounds(allActions);
    }

    masterTimeline = gsap.timeline({
      paused: true,
      onUpdate: () => emitTimelineUpdate(false),
      onComplete: () => {
        emitTimelineUpdate(true);
        callFlutter('onTimelineComplete', {});
      },
    });

    sceneStarts = [];
    sceneEnds = [];
    sceneMeta = [];
    currentSceneIdx = 0;

    const eqRegistry = {};
    let cursor = 0;
    const scenes = storyboard.scenes || [];
    const sceneLabelWord = storyboard.language === 'en' ? 'Scene' : 'Adegan';

    scenes.forEach((scene, sIdx) => {
      const rawDur =
        Array.isArray(sceneDurationsSec) && typeof sceneDurationsSec[sIdx] === 'number'
          ? sceneDurationsSec[sIdx]
          : 4.5;
      const dur = Math.max(1.8, rawDur);
      const start = cursor;
      const end = start + dur;

      sceneStarts.push(start);
      sceneEnds.push(end);
      sceneMeta.push({ title: scene.title || '', label: sceneLabelWord });

      const actions = Array.isArray(scene.actions) ? scene.actions : [];
      const count = Math.max(1, actions.length);
      const slot = Math.min(0.85, (dur * 0.72) / count);

      actions.forEach((action, aIdx) => {
        try {
          buildAction(
            masterTimeline,
            action,
            start + aIdx * slot,
            Math.max(0.4, slot),
            eqZone,
            svg,
            eqRegistry
          );
        } catch (err) {
          const fallback = document.createElement('div');
          fallback.className = 'step-note';
          fallback.textContent = scene.display_caption || scene.title || 'Step';
          eqZone.appendChild(fallback);
        }
      });

      // Ensure timeline spans full exact audio duration for this scene
      masterTimeline.to({}, { duration: 0.01 }, end - 0.01);
      cursor = end;
    });

    updateHeaderForScene(0);
    masterTimeline.seek(0, false);
    emitTimelineUpdate(true);
  }

  global.SigmathEngine = {
    loadStoryboard,
    play() {
      if (masterTimeline) {
        masterTimeline.play();
        emitTimelineUpdate(true);
      }
    },
    pause() {
      if (masterTimeline) {
        masterTimeline.pause();
        emitTimelineUpdate(true);
      }
    },
    seekProgress(p) {
      if (!masterTimeline) return;
      const clamped = Math.max(0, Math.min(1, Number(p) || 0));
      masterTimeline.progress(clamped, false);
      emitTimelineUpdate(true);
    },
    seekTime(sec) {
      if (!masterTimeline) return;
      const dur = masterTimeline.duration() || 0;
      const clamped = Math.max(0, Math.min(dur, Number(sec) || 0));
      masterTimeline.seek(clamped, false);
      emitTimelineUpdate(true);
    },
    jumpToScene(index) {
      if (!masterTimeline || index < 0 || index >= sceneStarts.length) return;
      masterTimeline.seek(sceneStarts[index], false);
      emitTimelineUpdate(true);
    },
    setTimeScale(rate) {
      if (!masterTimeline) return;
      masterTimeline.timeScale(Math.max(0.25, Math.min(3.0, Number(rate) || 1)));
    },
    setExportMode(enabled) {
      document.body.classList.toggle('export-mode', Boolean(enabled));
    },
    getState() {
      if (!masterTimeline) {
        return { progress: 0, currentTime: 0, totalDuration: 0, sceneIndex: 0 };
      }
      return {
        progress: masterTimeline.progress(),
        currentTime: masterTimeline.time(),
        totalDuration: masterTimeline.duration(),
        sceneIndex: currentSceneIdx,
      };
    },
  };

  if (document.readyState === 'loading') {
    global.addEventListener('DOMContentLoaded', () => {
      setTimeout(() => callFlutter('onEngineReady', { ok: true }), 50);
    });
  } else {
    setTimeout(() => callFlutter('onEngineReady', { ok: true }), 50);
  }
})(window);
