(() => {
  const story = document.getElementById("story");
  const chapters = [...story.querySelectorAll(".chapter")];
  const views = chapters.map(chapter => chapter.querySelector(".view"));
  const canvas = story.querySelector("canvas");
  const model = story.querySelector(".model");
  const shadow = model.querySelector(".shadow");
  const rings = story.querySelector(".rings");
  const light = story.querySelector(".light");
  const ribbons = document.getElementById("ribbons");
  const motion = story.querySelector(".motion");
  const control = motion.querySelector("button");
  const narrow = matchMedia("(max-width: 800px)");
  const quiet = matchMedia("(prefers-reduced-motion: reduce)");
  const screens = ["now", "now", "peak", "trends"];
  const images = {};
  const mix = (a, b, t) => a + t * (b - a);
  const blend = (a, b, t) => a.map((n, i) => mix(n, b[i], t));
  const ease = t => t * t * (3 - 2 * t);
  let renderer, frame, last = 0, clock = 0, turn = 0, active = true;
  let paused = quiet.matches;
  let mouseX = 0, mouseY = 0, pitch = 0, yaw = 0;

  // A family of curves follows the flow of the sample chart.
  for (let i = 0; i < 52; i++) {
    const path = document.createElementNS("http://www.w3.org/2000/svg", "path");
    const t = i / 51;
    path.setAttribute("d", `M-20 ${705 + 270*t}
      C400 ${970 - 332*t} 612 ${680 + 192*t} 790 ${465 + 280*t}
      S1120 ${75 + 640*t} 1480 ${348 - 230*t}`);
    ribbons.append(path);
  }

  function startFrame() {
    if (!frame && active && !document.hidden) frame = requestAnimationFrame(draw);
  }

  function toggle(value) {
    paused = value;
    story.classList.toggle("paused", paused);
    const label = paused ? "Play motion" : "Pause motion";
    control.setAttribute("aria-label", label);
    control.title = label;
    control.querySelector("path").setAttribute("d", paused ? "M8 5l10 7-10 7z" : "M9 6v12m6-12v12");
    if (paused) pitch = yaw = turn = 0;
    invalidate();
  }

  control.onclick = () => toggle(!paused);
  quiet.addEventListener("change", () => toggle(quiet.matches));
  window.addEventListener("pointermove", event => {
    if (event.pointerType !== "mouse" || paused) return;
    mouseX = event.clientX / innerWidth - .5;
    mouseY = event.clientY / innerHeight - .5;
  });

  // Positions are in model space. Each row has the phone and sensor poses,
  // their rotations in radians, and a pair of studio light colours.
  const scenes = [
    [[.18,.07,0,1], [.12,.38,-.17], [-1.28,-1.12,1.54,1.07], [.55,.37,.31], [215,251,152], [115,227,191]],
    [[-.47,.1,-.4,.91], [.12,-.51,.19], [1.15,-.29,1.96,1.33], [.35,-.43,-.2], [185,249,236], [120,206,241]],
    [[.03,.06,0,1.04], [.045,.20,-.068], [2.38,-1.5,1,0], [.9,.48,.6], [255,228,178], [255,170,125]],
    [[0,.05,0,1.04], [.04,-.23,.065], [2.38,-1.5,1,0], [.9,.48,.6], [217,212,255], [160,155,248]]
  ];

  // On wide displays the model crosses the stage as each chapter arrives.
  // On a phone it travels with the figure, leaving the text unobstructed.
  function layout() {
    const bounds = chapters.map(el => el.getBoundingClientRect());
    let index = 0;
    let progress = 0;
    if (narrow.matches) {
      const distance = views.map(el => {
        const r = el.getBoundingClientRect();
        return Math.abs(r.top + r.height / 2 - innerHeight / 2);
      });
      index = distance.indexOf(Math.min(...distance));
    } else {
      while (index < bounds.length - 1 && bounds[index + 1].top <= 0) index++;
      if (index < bounds.length - 1) {
        const t = -bounds[index].top / bounds[index].height;
        progress = paused ? Number(t > .5) : ease(Math.max(0, Math.min(1, (t - .18) / .64)));
      }
    }
    const next = Math.min(index + 1, chapters.length - 1);
    const current = progress < .5 ? index : next;
    const a = views[index].getBoundingClientRect(), b = views[next].getBoundingClientRect();
    const size = Math.min(a.height * 1.01, a.width * 1.46);
    const x = mix(a.left, b.left, progress) + a.width / 2;
    const y = narrow.matches ? a.top + a.height / 2
      : a.top - bounds[index].top + a.height / 2 + Math.min(0, bounds.at(-1).top);
    const stage = model.parentElement.getBoundingClientRect();
    model.style.width = model.style.height = size + "px";
    model.style.transform = `translate3d(${x - size/2 - stage.left}px,${y - size/2 - stage.top}px,0)`;
    const scene = scenes[index].map((values, i) => blend(values, scenes[next][i], progress));
    story.style.setProperty("--lime", "rgb(" + scene[4].join(",") + ")");
    story.style.setProperty("--pool", "rgb(" + scene[5].join(",") + ")");
    const side = narrow.matches ? 1 : (x / innerWidth - .5) * 4.65;
    light.style.setProperty("--spot", (narrow.matches ? 57 : 50 + 31 * side) + "%");
    ribbons.style.scale = side < 0 ? "-1 1" : "1 1";
    ribbons.style.opacity = .29 * Math.min(1, Math.abs(side) * 1.8);
    return { scene, size, current, progress };
  }

  let composition;
  function draw(now) {
    frame = 0;
    const dt = Math.min(.05, (now - last) / 1000);
    last = now;
    if (!paused) {
      clock += dt;
      pitch += (mouseY * .26 - pitch) * dt * 4;
      yaw += (mouseX * .34 - yaw) * dt * 4;
      turn = Math.max(0, turn - dt * 2.1);
    }
    if (!composition) composition = layout();
    const { scene, size, current, progress } = composition;
    const [position, angles, centre, rotation] = scene.map(row => row.slice());
    const float = paused ? 0 : Math.sin(clock * 1.29);
    const cross = Math.sin(progress * Math.PI);
    shadow.style.opacity = 1 - cross;
    position[1] += float * .042;
    position[3] -= cross * .18;
    angles[0] += pitch + .035 * float;
    angles[1] += yaw + cross * 1.25 + Math.sin(turn * Math.PI) * .55;
    centre[1] -= float * .082;
    rotation[0] += pitch + .12 * float;
    rotation[1] -= yaw + .12 * float + cross * 1.5;
    rings.style.opacity = current === 1 ? 1 - cross : 0;
    if (current === 1) {
      [...rings.children].forEach((el, i) => {
        const t = (clock * .42 + i / 3) % 1;
        el.style.opacity = (1 - t) * .7;
        el.style.transform = "scale(" + (1 + t * 2) + ")";
      });
    }
    ribbons.style.transform = `translateY(${float * 1.3}%)`;
    if (renderer) {
      try {
        renderer(size, screens[current], { position, angles }, { position: centre, angles: rotation });
        story.classList.add("live");
      } catch {
        fallback();
      }
    }
    if (!paused && renderer) startFrame();
  }

  function invalidate() {
    composition = null;
    startFrame();
  }
  function fallback() {
    story.classList.remove("live");
    motion.hidden = true;
    renderer = null;
  }
  canvas.addEventListener("webglcontextlost", fallback);
  window.addEventListener("scroll", invalidate, { passive: true });
  window.addEventListener("resize", invalidate);
  document.addEventListener("visibilitychange", invalidate);
  new IntersectionObserver(([entry]) => {
    active = entry.isIntersecting;
    invalidate();
  }).observe(story);

  async function load() {
    for (const name of ["now","peak","meal","trends","recap"]) {
      const image = new Image();
      image.src = "./assets/" + name + ".png";
      images[name] = image;
    }
    await Promise.all(Object.values(images).map(image => image.decode()));
    for (const [index, chapter] of chapters.entries()) {
      const options = chapter.querySelector(".options");
      if (!options) continue;
      options.hidden = false;
      const still = chapter.querySelector(".still img");
      const original = still.alt;
      for (const button of options.children) {
        button.onclick = () => {
          const name = button.dataset.screen;
          if (name === screens[index]) return;
          screens[index] = name;
          for (const item of options.children) item.setAttribute("aria-pressed", String(item === button));
          still.src = images[name].src;
          still.alt = name === "meal" ? "A meal log compares sample readings before and after a meal."
            : name === "recap" ? "A weekly recap shows sample coverage and time in range." : original;
          if (!paused) turn = 1;
          invalidate();
        };
      }
    }
    renderer = productRenderer(canvas, images);
    if (renderer) {
      motion.hidden = false;
      toggle(paused);
    }
    invalidate();
  }
  load().catch(fallback);
})();
