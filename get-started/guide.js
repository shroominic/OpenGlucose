// Links remain a scrollable setup guide without JavaScript.
const steps = Array.from(document.querySelectorAll(".guide > section"));

function showStep(event) {
  const route = location.hash.slice(1);
  const jump = ["preview", "main", "top"].includes(route);
  if (event && jump) return;

  // Old platform bookmarks go to the app question or the sample instructions.
  const target = route.startsWith("sample-") ? "sample" : route;
  const current = steps.find(step => step.id === target) || steps[0];
  for (const step of steps) step.hidden = step !== current;

  const heading = current.querySelector("h1, h2");
  document.title = current === steps[0] ? "Get started with OpenGlucose" : heading.textContent + " · OpenGlucose";
  if (!jump && (event || route)) {
    heading.focus({ preventScroll: true });
    window.scrollTo(0, 0);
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
