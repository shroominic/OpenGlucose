// The links also work as a single, scrollable guide without JavaScript.
const steps = document.querySelectorAll(".guide > section");
const install = document.getElementById("install");
const back = document.getElementById("back");
const devices = document.querySelectorAll("[data-device]");

function showStep(event) {
  const route = location.hash.slice(1);
  const jump = ["preview", "main", "top"].includes(route);
  if (event && jump) return;

  const sample = route === "sample" || route.startsWith("sample-");
  const platform = route.replace(/^sample-/, "");
  const installing = Array.from(devices).some(link => link.dataset.device === platform);
  const step = installing ? "install" : ["devices", "sample"].includes(route) ? "devices" : "start";

  for (const section of steps) section.hidden = section.id !== step;
  for (const block of document.querySelectorAll("[data-mode]")) {
    block.hidden = block.dataset.mode !== (sample ? "sample" : "connect");
  }
  for (const block of install.querySelectorAll("[data-platform]")) {
    block.hidden = !block.dataset.platform.split(" ").includes(platform);
  }
  for (const link of devices) {
    link.setAttribute("href", (sample ? "#sample-" : "#") + link.dataset.device);
  }
  back.setAttribute("href", sample ? "#sample" : "#devices");

  const heading = document.getElementById(step).querySelector("h1, div:not([hidden]) > h2");
  document.title = step === "start" ? "Get started with OpenGlucose" : heading.textContent + " · OpenGlucose";
  if (!jump && (event || route)) {
    heading.focus({ preventScroll: true });
    window.scrollTo(0, 0);
  }
  if (platform === "ios") checkInvite();
}

// Reuse the public Pages invite. Only show a link to an exact Apple join URL.
async function checkInvite() {
  if (location.protocol === "file:") return;
  const link = document.getElementById("invite");
  const message = document.getElementById("availability");
  link.hidden = true;
  try {
    const response = await fetch("../testflight/invite.txt", { cache: "no-store" });
    if (!response.ok) throw new Error();
    const invite = (await response.text()).trim();
    if (/^https:\/\/testflight\.apple\.com\/join\/[A-Za-z0-9]+$/.test(invite)) {
      link.href = invite;
      link.hidden = false;
      message.textContent = "Open the invitation on your iPhone or iPad. If prompted, install Apple’s TestFlight app first. Then accept the invitation and tap Install.";
    } else {
      message.textContent = "There is no public TestFlight invite yet. If you have a private invitation, open it on your device and follow the steps in TestFlight.";
    }
  } catch {
    message.textContent = "We couldn’t check for a public TestFlight invite. If you have an invitation, open it on your device and follow the steps in TestFlight.";
  }
}

// Keep the current step when jumping within the page.
for (const link of document.querySelectorAll('a[href="#preview"], .skip, a[href="#top"]')) {
  link.addEventListener("click", event => {
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
    event.preventDefault();
    const target = document.querySelector(link.hash);
    let focus = target;
    if (target.id === "preview") {
      focus = target.querySelector(".switch").offsetWidth
        ? target.querySelector("input:checked")
        : target.querySelector(".preview-links a");
    }
    focus.focus({ preventScroll: true });
    target.scrollIntoView({ block: target.id === "preview" ? "center" : "start" });
  });
}

showStep();
document.querySelector(".guide").classList.add("interactive");
window.addEventListener("hashchange", showStep);
