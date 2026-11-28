// Trial compatibility transform; the canonical Everflow mother template remains untouched.
export function adaptMother(source) {
 const replace=(a,b)=>{
  if(!source.includes(a))throw Error('Original mother template anchor missing: '+a.slice(0,100));
  source=source.replace(a,b);
 };
 replace('"TeX Gyre Termes X"','"TeXGyreTermesX"');
 // CSS choice spacing is a physical gap of 0.45 baseline. Make it a real stack
 // separation, not a collapsing block margin inside a layout callback.
 replace('layout(size => {','context {\n      let size = (width: cfg.content-width - 2.8 * cfg.body-size)');
 replace('block(above: .45 * cfg.baseline, below: 0pt)[','block(above: 0pt, below: 0pt)[');
 replace('    })\n  }\n}\n\n#let everflow-question','    }\n  }\n}\n\n#let everflow-question');
 replace('  let question-body = [\n    #body\n    #if options.len() > 0 { everflow-choices(options, cfg) }\n  ]','  let question-body = if options.len() > 0 {\n    stack(dir: ttb, spacing: .45 * cfg.baseline, body, everflow-choices(options, cfg))\n  } else { body }');
 // Main question numbers must share the first line's baseline, not be a
 // separate right-aligned grid cell. Continuation text uses hanging indent.
 replace('#let everflow-question(', '#let everflow-numbered-line(number, body, cfg) = par(hanging-indent: 2.8 * cfg.body-size)[#box(width: 2.8 * cfg.body-size)[#str(number)#text(".")]#body]\n\n#let everflow-question(');
 replace('  let core = grid(\n    columns: (2.25em, 1fr),\n    column-gutter: .55em,\n    align: (right, top),\n    [#str(number)#text(".")],\n    question-body,\n  )','  let core = question-body');
 replace('stack(dir: ttb, spacing: .45 * cfg.baseline, body, everflow-choices(options, cfg))','stack(dir: ttb, spacing: .45 * cfg.baseline, body, pad(left: 2.8 * cfg.body-size)[#everflow-choices(options, cfg)])');
 // CSS ex units are based on font x-height, not em.
 replace('block(above: 2em, below: 1em, breakable: false, width: 100%)','block(above: 1em, below: .5em, breakable: false, width: 100%)');
 replace('22pt } else { 24.88pt','21.9178pt } else { 24.7871pt');
 replace('dy: 147mm','dy: 148.05mm');
 replace('size: 18.4pt','size: 18.3313pt');
 replace('dx: 18mm, dy: 270.6mm','dx: 19.3mm, dy: 270.55mm');
 replace('size: 9.5pt)[Everflow·彼时流年若水]','size: 9.4645pt)[彼时流年若水 · 做题本]');
 replace('dx: 18mm, dy: 277.2mm','dx: 19.3mm, dy: 277.15mm');
 replace('size: 9pt, fill: red','size: 8.9664pt, fill: if cfg.kind == "book" { rgb("24272b") } else { rgb("d32728") }');
 // CSS footer uses a 4.5mm box at the defined bottom offset.
 replace('place(bottom + center, dy: -cfg.foot-skip)','place(bottom + center, dy: -cfg.foot-skip - 4.5mm + 9pt)');
 return source;
}
