// Filters the static list. Without JavaScript, every sensor stays visible.
const form = document.querySelector("form");
const input = form.querySelector("input");
const status = document.querySelector("[role=status]");
const empty = document.querySelector(".empty");
const sections = [...document.querySelectorAll("[data-list]")];
const main = document.querySelector("main");
const words = text => text.toLowerCase().replace(/[-\s]+/g, " ").trim();

function filter() {
  const query = words(input.value);
  const terms = query.split(" ");
  main.classList.toggle("searching", query !== "");
  let count = 0;
  for (const section of sections) {
    let found = 0;
    for (const item of section.querySelectorAll("[data-find]")) {
      const name = words(item.dataset.find);
      // "libre3" should find "libre 3".
      const match = terms.every(term => name.includes(term)) ||
        name.replaceAll(" ", "").includes(query.replaceAll(" ", ""));
      item.hidden = !match;
      if (match) found++;
    }
    section.hidden = !found;
    count += found;
  }
  empty.hidden = count > 0;
  status.textContent = query ? `${count} ${count === 1 ? "sensor" : "sensors"} found` : "";
}
input.addEventListener("input", filter);
form.addEventListener("submit", event => { event.preventDefault(); input.blur(); });
main.classList.add("filterable");
form.hidden = false;
filter();
