// Compares any two sensors. The page already shows one comparison without it.
const data = JSON.parse(document.getElementById("data").textContent);
const picks = [document.getElementById("a"), document.getElementById("b")];
const pucks = document.querySelectorAll(".arena .puck");
const [head, body] = [document.querySelector("#result thead tr"), document.querySelector("#result tbody")];
const labels = ["Wear time", "Warm-up", "Readings", "Size", "Ages", "Transmitter"];

function cell(tag, content, scope) {
  const node = document.createElement(tag);
  if (scope) node.scope = scope;
  node.append(content);
  return node;
}
function link(name) {
  const a = document.createElement("a");
  a.href = `../${data[name][7]}/`;
  a.textContent = name;
  return a;
}
function row(label, values) {
  const tr = document.createElement("tr");
  tr.append(cell("th", label, "row"), ...values.map(value => cell("td", value)));
  return tr;
}
function draw() {
  const names = picks.map(pick => pick.value);
  names.forEach((name, i) => {
    const size = data[name][6];
    pucks[i].classList.toggle("unknown", !size);
    pucks[i].style.setProperty("--w", size ? size[0] : 26);
    pucks[i].style.setProperty("--h", size ? size[1] : 26);
  });
  head.replaceChildren(cell("th", "Feature", "col"), ...names.map(name => cell("th", link(name), "col")));
  body.replaceChildren(...labels.map((label, i) => row(label, names.map(name => data[name][i]))),
    row("In OpenGlucose", names.map(name => data[name][8])));
}
const query = new URLSearchParams(location.search);
["a", "b"].forEach((key, i) => { if (data[query.get(key)]) picks[i].value = query.get(key); });
for (const pick of picks) pick.addEventListener("change", () => {
  draw();
  history.replaceState(null, "", "?" + new URLSearchParams({ a: picks[0].value, b: picks[1].value }));
});
draw();
