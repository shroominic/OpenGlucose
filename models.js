// Small, local WebGL 2 product renderer. Both objects are built from section
// profiles, so no 3D assets, tracking libraries or remote requests are needed.
function productRenderer(canvas, images) {
  const gl = canvas.getContext("webgl2", { alpha: true, antialias: true });
  if (!gl) return null;

  const program = gl.createProgram();
  function shader(type, source) {
    const part = gl.createShader(type);
    gl.shaderSource(part, "#version 300 es\nprecision highp float;\n" + source);
    gl.compileShader(part);
    if (!gl.getShaderParameter(part, gl.COMPILE_STATUS)) throw Error(gl.getShaderInfoLog(part));
    gl.attachShader(program, part);
    gl.deleteShader(part);
  }
  shader(gl.VERTEX_SHADER, `
    layout(location=0) in vec3 point;
    layout(location=1) in vec3 normal;
    layout(location=2) in vec2 uv;
    layout(location=3) in vec4 surface;
    uniform vec3 angles;
    uniform vec4 pose;
    out vec3 N;
    out vec3 eye;
    out vec2 coord;
    out vec4 material;
    mat2 rotate(float a) { return mat2(cos(a), sin(a), -sin(a), cos(a)); }
    vec3 orient(vec3 p) {
      p.yz = rotate(angles.x) * p.yz;
      p.xz = rotate(-angles.y) * p.xz;
      p.xy = rotate(angles.z) * p.xy;
      return p;
    }
    void main() {
      vec3 p = orient(point) * pose.w + pose.xyz;
      N = orient(normal);
      eye = vec3(0.,0.,14.) - p;
      coord = uv;
      material = surface;
      gl_Position = vec4(p.xy / 3.08, -p.z / 8., 1. - p.z / 14.);
    }`);
  shader(gl.FRAGMENT_SHADER, `
    in vec3 N;
    in vec3 eye;
    in vec2 coord;
    in vec4 material;
    uniform sampler2D display;
    out vec4 pixel;
    float strip(float t, float edge, float fade) {
      return 1. - smoothstep(edge, edge + fade, abs(t));
    }
    void main() {
      vec3 n = normalize(N);
      vec3 v = normalize(eye);
      vec3 r = reflect(-v,n);
      float fresnel = pow(1. - abs(dot(n,v)), 4.);
      vec3 light = normalize(vec3(-.52,.76,.58));
      float key = dot(n,light);
      float panel = dot(r, vec3(-.36,.89,.27));
      float gloss = strip(panel - .38,.045,.28);
      float rim = strip(panel + .52,.025,.16);
      vec3 color = material.rgb;
      if (material.a > 2.5) {
        // Glass over the app illustration, including a narrow reflected softbox.
        color = texture(display,coord,-.55).rgb;
        color = mix(color,vec3(.96,1.,1.), .08 * gloss + .27 * fresnel);
      } else if (material.a > 1.5) {
        // Matte polymer with warm bounce light and a cool edge.
        color *= .824 + .16 * key + .056 * n.z;
        color += .065 * gloss + .10 * rim;
        color += vec3(.02,.07,.06) * (1. - n.z);
      } else if (material.a > .5) {
        // Brushed frame. A dark studio wall separates two strip lights.
        float bands = .20 + .21 * (r.y+1.) + .68 * gloss + .94 * rim;
        bands += .68 * strip(panel - .75, .036, .085);
        color *= bands;
        color += .16 * fresnel + .14 * strip(r.x + .78,.04,.12);
      } else {
        color += .035 * gloss + .035 * rim + .21 * fresnel;
      }
      pixel = vec4(color,1.);
    }`);
  gl.linkProgram(program);
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) throw Error(gl.getProgramInfoLog(program));
  gl.useProgram(program);
  gl.enable(gl.DEPTH_TEST);
  const pose = gl.getUniformLocation(program, "pose");
  const angles = gl.getUniformLocation(program, "angles");

  function mesh(build) {
    const vertices = [];
    const indices = [];
    // Connect a sequence of rings. Contiguous corners give straight edges
    // on a phone, and a circular cross section when both half-sizes equal r.
    function profile(x, y, rings, segments = 16) {
      const perRing = 4 * (segments + 1);
      rings.forEach(([w, h, r, z, tilt, rgb, finish], row) => {
        const t = tilt * Math.PI / 180;
        const color = [rgb >> 16, (rgb >> 8) & 255, rgb & 255].map(c => c / 255);
        const start = vertices.length / 12;
        for (let k = 0; k < perRing; k++) {
          const corner = Math.floor(k / (segments + 1));
          const a = (corner + (k % (segments + 1)) / segments) * Math.PI / 2;
          const dx = Math.cos(a), dy = Math.sin(a);
          const px = x + (corner === 0 || corner === 3 ? w - r : r - w) + r * dx;
          const py = y + (corner < 2 ? h - r : r - h) + r * dy;
          vertices.push(px, py, z, dx * Math.cos(t), dy * Math.cos(t), Math.sin(t),
            .5 + px / 2.23, (2.13 - py) / 4.505, ...color, finish);
          if (row > 0) {
            const i = start + k, j = start + (k + 1) % perRing;
            indices.push(i - perRing, j - perRing, i, i, j - perRing, j);
          }
        }
      });
    }
    function face(x, y, w, h, r, z, rgb, finish = 0) {
      profile(x, y, [[w,h,r,z,90,rgb,finish], [0,0,0,z,90,rgb,finish]]);
    }
    build(profile, face);
    const vao = gl.createVertexArray();
    gl.bindVertexArray(vao);
    gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
    gl.bufferData(gl.ARRAY_BUFFER, new Float32Array(vertices), gl.STATIC_DRAW);
    gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, gl.createBuffer());
    gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, new Uint16Array(indices), gl.STATIC_DRAW);
    let offset = 0;
    [3,3,2,4].forEach((size, i) => {
      gl.enableVertexAttribArray(i);
      gl.vertexAttribPointer(i, size, gl.FLOAT, false, 48, offset);
      offset += size * 4;
    });
    return (position, rotation) => {
      gl.uniform4fv(pose, position);
      gl.uniform3fv(angles, rotation);
      gl.bindVertexArray(vao);
      gl.drawElements(gl.TRIANGLES, indices.length, gl.UNSIGNED_SHORT, 0);
    };
  }

  const phone = mesh((profile, face) => {
    const alloy = 0x9da8ad;
    profile(0,0, [
      [0,0,0,-.135,-90,0x303939,1],
      [1.126,2.386,.33,-.135,-90,0x53626a,1],
      [1.165,2.425,.369,-.131,-60,alloy,1],
      [1.185,2.445,.389,-.108,-14,alloy,1],
      [1.19,2.45,.394,-.078,0,alloy,1],
      [1.19,2.45,.394,.078,0,alloy,1],
      [1.185,2.445,.389,.108,14,alloy,1],
      [1.17,2.43,.374,.126,56,0xe5edef,1],
      [1.155,2.415,.359,.128,90,0x5f686b,1],
      [1.149,2.409,.353,.129,90,0x010406,0],
      [1.145,2.405,.349,.138,48,0x141719,0],
      [1.122,2.382,.326,.149,90,0x020407,0],
      [1.108,2.368,.312,.149,90,0x020407,0]
    ]);
    face(0,0,1.11,2.37,.314,.150,0xffffff,3);
    face(0,2.23,.307,.085,.085,.154,0x020509);
    face(.211,2.23,.05,.05,.05,.156,0x121721);
    face(.211,2.23,.033,.033,.033,.158,0x111529);
    face(.219,2.24,.012,.012,.012,.159,0x43567d);
    face(0,2.396,.194,.009,.009,.152,0x242a2c);
    for (const [side, y, length] of [[-1,1.53,.115],[-1,1.03,.205],[-1,.50,.205],[1,.73,.32]]) {
      profile(side * 1.188, y, [
        [0,0,0,-.065,-90,0x353b41,1],
        [.029,length,.024,-.052,-55,0x565f65,1],
        [.031,length,.025,.032,10,alloy,1],
        [.025,length,.022,.058,56,0xe5edef,1],
        [0,0,0,.062,90,alloy,1]
      ]);
    }
  });

  const sensor = mesh(profile => {
    // A generic sensor with an adhesive disc, a shell seam and recessed centre.
    const white = 0xf7f8f7;
    const rings = [
      [0,-.119,-90,0xd9dcd9], [.675,-.119,-90,0xe4e9e8], [.69,-.107,0,0xececea],
      [.683,-.096,90,white], [.594,-.096,90,0xb0b1ae], [.585,-.08,18,0xcaceca],
      [.582,-.060,0,0xa1a7a4], [.58,-.05,0,0xe8e8e5], [.584,-.035,0,white],
      [.579,.004,4,0xf2f1ef], [.572,.011,36,0xd6dad8], [.565,.013,80,0x909791],
      [.576,.017,0,white], [.575,.042,8,white], [.566,.078,18,white],
      [.548,.106,38,white], [.524,.129,56,white], [.490,.143,74,white],
      [.46,.148,83,white], [.398,.153,89,white], [.135,.153,90,0xe8e9e6],
      [.102,.152,95,0xe1e2df], [.089,.147,112,0xd0d1ce], [.075,.137,141,0xb6b8b5],
      [.068,.123,157,0x929896], [.065,.114,166,0x8a8e8d], [.056,.112,95,0xe6e8e6],
      [.04,.111,92,0x656b6b], [.034,.105,136,0x21292a], [0,.101,90,0x101616]
    ];
    profile(0,0,rings.map(([radius,z,tilt,rgb]) => [radius,radius,radius,z,tilt,rgb,2]),40);
  });

  const textures = new Map();
  function texture(image) {
    if (!textures.has(image)) {
      const id = gl.createTexture();
      gl.bindTexture(gl.TEXTURE_2D, id);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR);
      gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,gl.RGBA,gl.UNSIGNED_BYTE,image);
      gl.generateMipmap(gl.TEXTURE_2D);
      if (gl.getError() !== gl.NO_ERROR) throw Error("Screen texture unavailable");
      textures.set(image, id);
      // Bound texture memory on phones, including when cycling all previews.
      if (textures.size > 2) {
        const oldest = textures.keys().next().value;
        gl.deleteTexture(textures.get(oldest));
        textures.delete(oldest);
      }
    }
    gl.bindTexture(gl.TEXTURE_2D, textures.get(image));
  }

  return function render(size, screen, body, disc) {
    const resolution = Math.min(1650, Math.round(size * Math.min(Math.max(devicePixelRatio, 1.6), 2)));
    if (canvas.width !== resolution) {
      canvas.width = canvas.height = resolution;
      gl.viewport(0, 0, resolution, resolution);
    }
    gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
    texture(images[screen]);
    phone(body.position, body.angles);
    if (disc.position[3] > 0) sensor(disc.position, disc.angles);
  };
}
