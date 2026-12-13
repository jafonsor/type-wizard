// The renderer's JS executor (spec section 5; Haskell side: renderer/src/Renderer*).
//
// It owns the WebGL2 context, the canvas backing-store size, the glyph atlas
// and the requestAnimationFrame loop. Haskell owns the scene: once per frame
// this file calls the Haskell frame callback (a `wrapper sync` export, so it
// runs inside this rAF task), and Haskell answers with exactly one call,
// `draw(handle, memory, ptr, count)`, which reads a packed Float32 buffer
// straight out of wasm memory.
//
// Buffer layout (must match Renderer.Internal.packScene):
//   header, 18 floats: world matrix (column-major 3x3), overlay matrix (same).
//   then `count` instances of 13 floats:
//     kind (0 square, 1 triangle, 2 glyph, 3 sprite), glyph or sprite index,
//     space (0 world, 1 overlay), affine a b c d tx ty, colour r g b a
//     (straight, 0..1).
//
// Test and measurement hooks: `TypeWizardRenderer.stats` (frames, draws,
// loops started and stopped, and, with `?bench` in the page URL, the time
// spent inside the frame callback).
(function () {
  "use strict";
  // The dev build (jsaddle) loads this file from its own page and again from
  // the page head Haskell builds; the second run must not replace the first.
  if (window.TypeWizardRenderer) return;

  var HEADER_FLOATS = 18;
  var INSTANCE_FLOATS = 13;
  var STRIDE = INSTANCE_FLOATS * 4;
  // The glyph atlas holds the Spleen 8x16 bitmap font (static/src/js/spleen.js),
  // one cell per printable ASCII character from '!', each cell a glyph of GLYPH_W x
  // GLYPH_H pixels inside a one pixel gutter of transparent pixels, so that the
  // blended edge of a glyph has something to blend with. A glyph is 0.5 units
  // wide and 1 tall for a text height of 1 (Renderer.Internal.glyphAspect).
  var FONT = window.TypeWizardFont;
  var GLYPH_W = FONT.width;
  var GLYPH_H = FONT.height;
  var FIRST_GLYPH = FONT.first; // '!'
  var GLYPH_COUNT = FONT.rows.length; // '!' .. '~'
  var GUTTER = 1;
  var CELL_W = GLYPH_W + 2 * GUTTER;
  var CELL_H = GLYPH_H + 2 * GUTTER;
  var ATLAS_COLS = 16;
  var ATLAS_ROWS = Math.ceil(GLYPH_COUNT / ATLAS_COLS);
  // The sprite atlas: the ships and the Shot, made once at start-up as one image
  // for each of DIRECTIONS directions, in white (alpha is the shape's own, so a
  // dart's tail is fainter) and tinted by the instance's colour. An image is
  // SPRITE_PX game pixels on a side, a game pixel being 1/16 unit; the shapes are
  // in units, +x forward and centred. The order of SHAPES is that of
  // Renderer.Internal.Shape, and the index of an image is shape * DIRECTIONS +
  // direction (Renderer.Internal.spriteIndex); direction d points d/DIRECTIONS of
  // a turn counter-clockwise from +x.
  var DIRECTIONS = 64;
  var SPRITE_PX = 36;
  var SPRITE_CELL = SPRITE_PX + 2 * GUTTER;
  var SPRITE_COLS = 16;
  var UNIT_PX = 16; // game pixels per unit
  function ngon(r, n) {
    var pts = [];
    for (var i = 0; i < n; i++) pts.push([r * Math.cos(2 * Math.PI * i / n), r * Math.sin(2 * Math.PI * i / n)]);
    return pts;
  }
  function scaled(pts, k) { return pts.map(function (p) { return [p[0] * k, p[1] * k]; }); }
  // Each shape: polygons [points, alpha] drawn in order, then holes cleared.
  // Look D of the Space theme prototype: the ship's hull scaled 0.9 (Game.Layout
  // playerHullScale), the dart 0.7 (dartScale), the Shot as the old triangle.
  var SHAPES = [
    { polys: [[scaled([[1.05, 0], [-0.7, -0.8], [-0.3, 0], [-0.7, 0.8]], 0.9), 1]], holes: [scaled(ngon(0.19, 8), 0.9)] },
    { polys: [[scaled([[-0.42, -0.25], [-1, 0], [-0.42, 0.25]], 0.9), 1]], holes: [] },
    { polys: [[scaled([[-0.2, -0.2], [-0.9, 0], [-0.2, 0.2]], 0.7), 0.55],
              [scaled([[1, 0], [-0.55, -0.62], [-0.2, 0], [-0.55, 0.62]], 0.7), 1]], holes: [] },
    { polys: [[[[0.25, 0], [-0.25, -0.15], [-0.25, 0.15]], 1]], holes: [] }
  ];
  function inside(x, y, pts) {
    var r = false;
    for (var i = 0, j = pts.length - 1; i < pts.length; j = i++) {
      var ax = pts[i][0], ay = pts[i][1], bx = pts[j][0], by = pts[j][1];
      if ((ay > y) !== (by > y) && x < (bx - ax) * (y - ay) / (by - ay) + ax) r = !r;
    }
    return r;
  }
  function buildSprites(gl, tex) {
    var n = SHAPES.length * DIRECTIONS;
    var rows = Math.ceil(n / SPRITE_COLS);
    var w = SPRITE_COLS * SPRITE_CELL;
    var h = rows * SPRITE_CELL;
    var data = new Uint8Array(w * h * 4);
    for (var sh = 0; sh < SHAPES.length; sh++) {
      for (var d = 0; d < DIRECTIONS; d++) {
        var idx = sh * DIRECTIONS + d;
        var ox = (idx % SPRITE_COLS) * SPRITE_CELL + GUTTER;
        var oy = Math.floor(idx / SPRITE_COLS) * SPRITE_CELL + GUTTER;
        var ang = d * 2 * Math.PI / DIRECTIONS, c = Math.cos(ang), s = Math.sin(ang);
        for (var j = 0; j < SPRITE_PX; j++) {
          for (var i = 0; i < SPRITE_PX; i++) {
            // the pixel's centre in units, then turned back by the direction
            var px = (i + 0.5 - SPRITE_PX / 2) / UNIT_PX, py = (SPRITE_PX / 2 - j - 0.5) / UNIT_PX;
            var x = px * c + py * s, y = -px * s + py * c;
            var a = 0;
            SHAPES[sh].polys.forEach(function (p) { if (inside(x, y, p[0])) a = p[1]; });
            SHAPES[sh].holes.forEach(function (p) { if (inside(x, y, p)) a = 0; });
            if (a > 0) {
              var o = ((oy + j) * w + ox + i) * 4;
              data[o] = data[o + 1] = data[o + 2] = 255;
              data[o + 3] = Math.round(a * 255);
            }
          }
        }
      }
    }
    gl.bindTexture(gl.TEXTURE_2D, tex);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, w, h, 0, gl.RGBA, gl.UNSIGNED_BYTE, data);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
    return { w: w, h: h };
  }
  var WAIT_FRAMES = 120; // frames a canvas may take to be attached before its loop gives up

  var bench = /[?&]bench\b/.test(window.location.search);
  var stats = { created: 0, started: 0, stopped: 0, frames: 0, draws: 0, errors: 0, callbackMs: 0, drawMs: 0 };
  var states = [];

  var VERT = [
    "#version 300 es",
    "layout(location=0) in vec2 a_corner;",
    "layout(location=1) in vec3 i_kind;",  // kind, glyph, space
    "layout(location=2) in vec4 i_aff;",   // a b c d
    "layout(location=3) in vec2 i_t;",     // tx ty
    "layout(location=4) in vec4 i_col;",
    "uniform mat3 u_world;",
    "uniform mat3 u_overlay;",
    "uniform vec2 u_cell;",                // atlas cell size in texels, with its gutter
    "uniform vec2 u_glyph;",               // glyph size in texels
    "uniform float u_cols;",               // atlas columns
    "uniform vec2 u_scell;",               // the same three for the sprite atlas
    "uniform vec2 u_sglyph;",
    "uniform float u_scols;",
    "out vec2 v_local;",
    "out vec2 v_tex;",
    "out vec4 v_col;",
    "flat out float v_kind;",
    "void main() {",
    "  vec2 c = a_corner;",
    "  if (i_kind.x > 0.5 && i_kind.x < 1.5 && c.x > 0.0) { c.y = 0.0; }",  // triangle: apex on the right edge
    "  bool spr = i_kind.x > 2.5;",
    "  vec2 cell = spr ? u_scell : u_cell;",
    "  vec2 gsz = spr ? u_sglyph : u_glyph;",
    "  float cols = spr ? u_scols : u_cols;",
    "  if (i_kind.x > 1.5) { c = a_corner * cell / gsz; }",                 // glyph or sprite: the quad covers the gutter too
    "  vec2 p = vec2(i_aff.x * c.x + i_aff.z * c.y + i_t.x, i_aff.y * c.x + i_aff.w * c.y + i_t.y);",
    "  mat3 m = i_kind.z > 0.5 ? u_overlay : u_world;",
    "  gl_Position = vec4((m * vec3(p, 1.0)).xy, 0.0, 1.0);",
    "  v_local = a_corner;",
    "  float col = mod(i_kind.y, cols);",
    "  float row = floor(i_kind.y / cols);",
    "  v_tex = (vec2(col, row) + 0.5) * cell + vec2(c.x, -c.y) * gsz;",  // texels, from the atlas's top left
    "  v_col = i_col;",
    "  v_kind = i_kind.x;",
    "}"
  ].join("\n");

  var FRAG = [
    "#version 300 es",
    "precision highp float;",
    "in vec2 v_local;",
    "in vec2 v_tex;",
    "in vec4 v_col;",
    "flat in float v_kind;",
    "uniform sampler2D u_tex;",
    "uniform sampler2D u_stex;",           // the sprite atlas
    "uniform vec2 u_atlasSize;",           // atlas size in texels
    "uniform vec2 u_satlasSize;",
    "out vec4 o;",
    "void main() {",
    "  float cover = 1.0;",
    "  if (v_kind > 1.5) {",
    // Blended pixel edges (ADR 0008): a game pixel is flat except over one
    // screen pixel around each of its edges, where it blends with its neighbour,
    // so pixels look even whatever fraction of a screen pixel they cover.
    "    vec2 fw = max(fwidth(v_tex), 1e-4);",
    "    vec2 seam = floor(v_tex + 0.5);",
    "    vec2 t = seam + clamp((v_tex - seam) / fw, -0.5, 0.5);",
    "    cover = v_kind > 2.5 ? texture(u_stex, t / u_satlasSize).a : texture(u_tex, t / u_atlasSize).a;",
    "  }",
    "  float a = v_col.a * cover;",
    "  o = vec4(v_col.rgb * a, a);",   // premultiplied, as the canvas expects
    "}"
  ].join("\n");

  function compile(gl, type, src) {
    var s = gl.createShader(type);
    gl.shaderSource(s, src);
    gl.compileShader(s);
    if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) {
      throw new Error("shader: " + gl.getShaderInfoLog(s));
    }
    return s;
  }

  function buildProgram(gl) {
    var p = gl.createProgram();
    gl.attachShader(p, compile(gl, gl.VERTEX_SHADER, VERT));
    gl.attachShader(p, compile(gl, gl.FRAGMENT_SHADER, FRAG));
    gl.linkProgram(p);
    if (!gl.getProgramParameter(p, gl.LINK_STATUS)) {
      throw new Error("program: " + gl.getProgramInfoLog(p));
    }
    return p;
  }

  // The glyph atlas: the bitmap font drawn once into a texture, one cell per
  // character, a gutter of clear pixels round each glyph. Linear filtering, no
  // mipmaps: the fragment shader places its samples itself.
  function buildAtlas(gl, tex) {
    var w = ATLAS_COLS * CELL_W;
    var h = ATLAS_ROWS * CELL_H;
    var data = new Uint8Array(w * h * 4);
    for (var i = 0; i < GLYPH_COUNT; i++) {
      var ox = (i % ATLAS_COLS) * CELL_W + GUTTER;
      var oy = Math.floor(i / ATLAS_COLS) * CELL_H + GUTTER;
      var rows = FONT.rows[i];
      for (var y = 0; y < GLYPH_H; y++) {
        var bits = parseInt(rows.substr(y * 2, 2), 16);
        for (var x = 0; x < GLYPH_W; x++) {
          if (bits & (0x80 >> x)) {
            var o = ((oy + y) * w + ox + x) * 4;
            data[o] = data[o + 1] = data[o + 2] = data[o + 3] = 255;
          }
        }
      }
    }
    gl.bindTexture(gl.TEXTURE_2D, tex);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, w, h, 0, gl.RGBA, gl.UNSIGNED_BYTE, data);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
  }

  // Backing store = CSS size x devicePixelRatio. Called every frame because
  // the ratio can change without the CSS size changing (moving the window to
  // another screen, zooming); the resize observer keeps the CSS size.
  function syncSize(s) {
    var dpr = window.devicePixelRatio || 1;
    var w = Math.max(1, Math.round(s.cssW * dpr));
    var h = Math.max(1, Math.round(s.cssH * dpr));
    if (s.canvas.width !== w || s.canvas.height !== h) {
      s.canvas.width = w;
      s.canvas.height = h;
    }
  }

  function create(canvas) {
    try {
      var gl = canvas.getContext("webgl2", { alpha: true, premultipliedAlpha: true, antialias: false });
      if (!gl) {
        return { ok: false, error: "WebGL is not available in this browser, so the game cannot be drawn." };
      }
      var program = buildProgram(gl);
      var vao = gl.createVertexArray();
      gl.bindVertexArray(vao);

      var corners = gl.createBuffer();
      gl.bindBuffer(gl.ARRAY_BUFFER, corners);
      gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-0.5, -0.5, -0.5, 0.5, 0.5, -0.5, 0.5, 0.5]), gl.STATIC_DRAW);
      gl.enableVertexAttribArray(0);
      gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);

      var inst = gl.createBuffer();
      gl.bindBuffer(gl.ARRAY_BUFFER, inst);
      var layout = [[1, 3, 0], [2, 4, 12], [3, 2, 28], [4, 4, 36]]; // location, size, byte offset
      layout.forEach(function (a) {
        gl.enableVertexAttribArray(a[0]);
        gl.vertexAttribPointer(a[0], a[1], gl.FLOAT, false, STRIDE, a[2]);
        gl.vertexAttribDivisor(a[0], 1);
      });

      var atlasTex = gl.createTexture();
      gl.bindTexture(gl.TEXTURE_2D, atlasTex);
      buildAtlas(gl, atlasTex);

      var spriteTex = gl.createTexture();
      var spriteSize = buildSprites(gl, spriteTex);

      var s = {
        spriteTex: spriteTex, spriteW: spriteSize.w, spriteH: spriteSize.h,
        uSCell: gl.getUniformLocation(program, "u_scell"),
        uSGlyph: gl.getUniformLocation(program, "u_sglyph"),
        uSCols: gl.getUniformLocation(program, "u_scols"),
        uSAtlasSize: gl.getUniformLocation(program, "u_satlasSize"),
        uSTex: gl.getUniformLocation(program, "u_stex"),
        canvas: canvas, gl: gl, program: program, vao: vao, inst: inst, atlasTex: atlasTex,
        uWorld: gl.getUniformLocation(program, "u_world"),
        uOverlay: gl.getUniformLocation(program, "u_overlay"),
        uCell: gl.getUniformLocation(program, "u_cell"),
        uGlyph: gl.getUniformLocation(program, "u_glyph"),
        uCols: gl.getUniformLocation(program, "u_cols"),
        uAtlasSize: gl.getUniformLocation(program, "u_atlasSize"),
        uTex: gl.getUniformLocation(program, "u_tex"),
        cssW: canvas.clientWidth, cssH: canvas.clientHeight,
        cb: null, running: false, observer: null
      };
      var rect = canvas.getBoundingClientRect();
      if (!(s.cssW > 0)) s.cssW = rect.width;
      if (!(s.cssH > 0)) s.cssH = rect.height;

      if (typeof ResizeObserver === "function") {
        s.observer = new ResizeObserver(function (entries) {
          var r = entries[entries.length - 1].contentRect;
          s.cssW = r.width;
          s.cssH = r.height;
        });
        s.observer.observe(canvas);
      }
      syncSize(s);

      states.push(s);
      stats.created++;
      return { ok: true, handle: states.length - 1 };
    } catch (e) {
      return { ok: false, error: "The renderer could not start: " + e };
    }
  }

  function viewport(handle) {
    var s = states[handle];
    return { width: s.cssW, height: s.cssH };
  }

  // The rAF loop. It stops itself the first frame the canvas is not in the
  // document, and releases what it holds; entering the page again makes a new
  // canvas, a new `create` and a new loop.
  //
  // Reflex builds a widget in a detached fragment and attaches it a moment
  // later, so the loop can start before the canvas is in the document. A
  // canvas that has not been connected yet is given WAIT_FRAMES frames to
  // arrive; one that never does is dropped like one that left.
  function start(handle, cb, paced) {
    var s = states[handle];
    if (s.running) return;
    s.paced = !!paced;
    s.cb = paced ? function (t, w, h) { cb(t + "," + w + "," + h); } : cb; // dev build over jsaddle: one callback in flight at a time
    s.inflight = false;
    s.running = true;
    s.seenConnected = false;
    s.waited = 0;
    stats.started++;
    function stop() {
      s.running = false;
      s.cb = null;
      if (s.observer) s.observer.disconnect();
      stats.stopped++;
    }
    function frame(ts) {
      if (!s.canvas.isConnected) {
        if (s.seenConnected || ++s.waited > WAIT_FRAMES) return stop();
        requestAnimationFrame(frame);
        return;
      }
      s.seenConnected = true;
      requestAnimationFrame(frame); // before the callback, so a failing frame cannot end the loop
      stats.frames++;
      try {
        if (!(s.cssW > 0) || !(s.cssH > 0)) {
          var r = s.canvas.getBoundingClientRect();
          s.cssW = r.width;
          s.cssH = r.height;
        }
        syncSize(s);
        if (s.paced) {
          if (s.inflight && ts - s.inflightAt < 250) return;
          s.inflight = true;
          s.inflightAt = ts;
        }
        var t0 = bench ? performance.now() : 0;
        s.cb(ts / 1000, s.cssW, s.cssH);
        if (bench) stats.callbackMs += performance.now() - t0;
      } catch (e) {
        stats.errors++;
        console.error("renderer frame failed:", e);
      }
    }
    requestAnimationFrame(frame);
  }

  // The one draw call of a frame. `memory` is wasm memory's current buffer:
  // it is passed fresh on every call because growing memory detaches the old
  // one.
  function draw(handle, memory, ptr, count) {
    drawFloats(handle, new Float32Array(memory, ptr, HEADER_FLOATS + count * INSTANCE_FLOATS), count);
  }

  // The dev build's entry: the same buffer as a plain array, from jsaddle.
  function drawArray(handle, arr, count) {
    states[handle].inflight = false;
    drawFloats(handle, new Float32Array(arr), count);
  }

  function drawFloats(handle, floats, count) {
    var s = states[handle];
    var t0 = bench ? performance.now() : 0;
    var gl = s.gl;
    gl.viewport(0, 0, s.canvas.width, s.canvas.height);
    gl.clearColor(0, 0, 0, 0);
    gl.clear(gl.COLOR_BUFFER_BIT);
    if (count > 0) {
      gl.useProgram(s.program);
      gl.bindVertexArray(s.vao);
      gl.enable(gl.BLEND);
      gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
      gl.uniformMatrix3fv(s.uWorld, false, floats.subarray(0, 9));
      gl.uniformMatrix3fv(s.uOverlay, false, floats.subarray(9, 18));
      gl.uniform2f(s.uCell, CELL_W, CELL_H);
      gl.uniform2f(s.uGlyph, GLYPH_W, GLYPH_H);
      gl.uniform1f(s.uCols, ATLAS_COLS);
      gl.uniform2f(s.uAtlasSize, ATLAS_COLS * CELL_W, ATLAS_ROWS * CELL_H);
      gl.activeTexture(gl.TEXTURE0);
      gl.bindTexture(gl.TEXTURE_2D, s.atlasTex);
      gl.uniform1i(s.uTex, 0);
      gl.uniform2f(s.uSCell, SPRITE_CELL, SPRITE_CELL);
      gl.uniform2f(s.uSGlyph, SPRITE_PX, SPRITE_PX);
      gl.uniform1f(s.uSCols, SPRITE_COLS);
      gl.uniform2f(s.uSAtlasSize, s.spriteW, s.spriteH);
      gl.activeTexture(gl.TEXTURE1);
      gl.bindTexture(gl.TEXTURE_2D, s.spriteTex);
      gl.uniform1i(s.uSTex, 1);
      gl.activeTexture(gl.TEXTURE0);
      gl.bindBuffer(gl.ARRAY_BUFFER, s.inst);
      gl.bufferData(gl.ARRAY_BUFFER, floats.subarray(HEADER_FLOATS), gl.DYNAMIC_DRAW);
      gl.drawArraysInstanced(gl.TRIANGLE_STRIP, 0, 4, count);
    }
    stats.draws++;
    if (bench) stats.drawMs += performance.now() - t0;
  }

  window.TypeWizardRenderer = {
    create: create, viewport: viewport, start: start, draw: draw, drawArray: drawArray, stats: stats
  };

  // Dev-only game state hook for the browser check. With `?hook` in the page
  // URL, Haskell (Frontend.Game) writes a JSON summary of the GameState to
  // `json` on every state change (Game.Debug.stateSummaryText); `state()`
  // parses it, or returns null before the first state. Without `?hook` the
  // summary is never built.
  window.TypeWizardGame = {
    json: null,
    state: function () { return this.json === null ? null : JSON.parse(this.json); }
  };
})();
