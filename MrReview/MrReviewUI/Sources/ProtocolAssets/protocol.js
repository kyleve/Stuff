/* The host supplies bounded graph data and verifies every returned selection. */
(() => {
  const svg = d3.select("svg");
  const tip = svg.append("defs").append("marker").attr("id","arrow")
    .attr("viewBox","0 0 10 10").attr("refX",9).attr("refY",5).attr("markerWidth",6).attr("markerHeight",6).attr("orient","auto");
  tip.append("path").attr("d","M 0 0 L 10 5 L 0 10 z").attr("fill","var(--line)");
  const scene = svg.append("g");
  const edges = scene.append("g");
  const nodes = scene.append("g");
  let rows = [];
  function mount(data) {
    const graph = new dagre.graphlib.Graph().setGraph({rankdir: "LR", ranksep: 36, nodesep: 12, marginx: 12, marginy: 12});
    graph.setDefaultEdgeLabel(() => ({}));
    for (const item of data.nodes) graph.setNode(item.id, {width: 180, height: 48});
    for (const edge of data.edges) {
      if (graph.hasNode(edge.from) && graph.hasNode(edge.to)) graph.setEdge(edge.from, edge.to);
    }
    dagre.layout(graph);
    const size = graph.graph();
    svg.attr("width", Math.max(260, size.width || 0)).attr("height", Math.max(50, size.height || 0));
    edges.selectAll("polyline").data(data.edges.filter(edge => graph.hasEdge(edge.from, edge.to))).join("polyline")
      .attr("points", edge => graph.edge(edge.from, edge.to).points.map(p => [p.x,p.y].join(",")).join(" "))
      .attr("fill","none").attr("stroke","var(--line)").attr("stroke-width",1.5).attr("marker-end","url(#arrow)");
    rows = data.nodes;
    const groups = nodes.selectAll("g").data(rows, n=>n.id).join(enter=>{
      const cell=enter.append("g");
      cell.append("rect").attr("rx",8).attr("width",180).attr("height",48);
      cell.append("text").attr("x",9).attr("y",20).attr("class","name");
      cell.append("text").attr("x",9).attr("y",38).attr("class","kind");
      cell.append("title");
      return cell;
    }).attr("transform", n => {const p=graph.node(n.id); return "translate("+(p.x-90)+","+(p.y-24)+")";})
      .on("click",(_,n)=>window.webkit.messageHandlers.pick.postMessage(n.id));
    groups.select(".name").text(n=>n.name.length>21 ? n.name.slice(0,20)+"…" : n.name);
    groups.select(".kind").text(n=>n.kind);
    groups.select("title").text(n=>n.name);
  }
  let lastSelection;
  function select(id,side,appearance) {
    for (const key of ["ink","paper","line","accent","activeInk"]) document.documentElement.style.setProperty("--"+key,appearance[key]);
    document.documentElement.style.setProperty("--size",appearance.size+"px");
    edges.selectAll("polyline").attr("display", edge => side==="both" || edge.sides.includes(side) ? null : "none");
    nodes.selectAll("g").attr("visibility", n=>side==="both" || n.sides.includes(side) ? null : "hidden");
    nodes.selectAll("rect").attr("fill",n=> n.id===id ? "var(--accent)" : "var(--paper)")
      .attr("stroke",n=>n.id===id?"var(--accent)":"var(--line)");
    nodes.selectAll("text").attr("fill",n=>n.id===id?"var(--activeInk)":"var(--ink)");
    if (id && id !== lastSelection) nodes.selectAll("g").filter(n=>n.id===id).node()?.scrollIntoView({block:"nearest",inline:"nearest",behavior:"instant"});
    lastSelection = id;
  }
  globalThis.protocolMap = {mount,select};
})();
