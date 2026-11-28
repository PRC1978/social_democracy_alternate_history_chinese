(() => {
  "use strict";

  const names = {
    SPD: "社民党",
    KPD: "共产党",
    Z: "中央党",
    BVP: "巴伐利亚人民党",
    "Z+BVP": "中央党＋巴伐利亚人民党",
    DDP: "民主党",
    DSTP: "国家党",
    DVP: "人民党",
    DNVP: "国家人民党",
    NSDAP: "纳粹党",
    SAPD: "社会主义工人党",
    SRPD: "社会共和党"
  };
  const labelPattern = /\b(Z\s*\+\s*BVP|NSDAP|DNVP|SAPD|SRPD|DStP|SPD|KPD|BVP|DDP|DVP|Z)(?=\s*[:：])/gi;
  const preferenceKey = "SocialDemocracyAnAlternateHistory_party_names_zh";
  const sidebar = document.getElementById("qualities");
  const checkbox = document.getElementById("party-names-zh");
  const root = document.documentElement;

  function createNote(abbreviation) {
    const key = abbreviation.replace(/\s/g, "").toUpperCase();
    if (!Object.hasOwn(names, key)) return null;
    const note = document.createElement("span");
    note.className = "party-name-zh";
    note.textContent = "（" + names[key] + "）";
    return note;
  }

  function annotateSidebar() {
    if (root.lang !== "zh-CN") return;

    const walker = document.createTreeWalker(sidebar, NodeFilter.SHOW_TEXT, {
      acceptNode(node) {
        return node.parentElement.closest(".tooltip-text, .party-name-zh")
          ? NodeFilter.FILTER_REJECT
          : NodeFilter.FILTER_ACCEPT;
      }
    });
    const plainLabels = [];
    while (walker.nextNode()) plainLabels.push(walker.currentNode);
    for (const node of plainLabels) {
      const matches = node.data.matchAll(labelPattern);
      const fragment = document.createDocumentFragment();
      let offset = 0;
      for (const match of matches) {
        const note = createNote(match[0]);
        if (!note) continue;
        const end = match.index + match[0].length;
        fragment.append(node.data.slice(offset, end), note);
        offset = end;
      }
      if (offset) {
        fragment.append(node.data.slice(offset));
        node.replaceWith(fragment);
      }
    }

    for (const tooltip of sidebar.querySelectorAll(".tooltip-text")) {
      const note = createNote(tooltip.textContent);
      if (note) tooltip.after(note);
    }
  }

  checkbox.checked = localStorage.getItem(preferenceKey) !== "off";
  function applyPreference() {
    root.toggleAttribute("data-party-names-zh", checkbox.checked);
  }
  applyPreference();
  checkbox.addEventListener("change", () => {
    localStorage.setItem(preferenceKey, checkbox.checked ? "on" : "off");
    applyPreference();
  });

  const updateSidebar = window.updateSidebar;
  window.updateSidebar = function () {
    updateSidebar();
    annotateSidebar();
  };
})();
