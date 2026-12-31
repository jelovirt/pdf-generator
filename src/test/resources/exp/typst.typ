// Generated from a theme file by the com.elovirta.pdf plug-in.
#import "base.typ": *

#let brand-color = rgb("#1d365d")
#let brand-font = ("Helvetica", "Arial", "Liberation Sans")

// Space between lines of text.
#let leading = 14pt - 0.66em
// Font of titles, captions, and the title page, if they have no font of their own.
#let title-font = brand-font

// Indent a block. The outer block has only the spacing that rules set, not the background and the borders.
#let indented(..padding, body) = block(
  width: 100%,
  fill: none,
  stroke: none,
  inset: padding.named(),
  body,
)

// Content of a header or a footer. The padding is relative to the text area, so negative values extend it.
#let margin-block(position, ..padding, body) = block(
  width: 100%,
  height: 100%,
  align(position, pad(..padding, body)),
)

// Numbers of topics, only for the levels that have true.
#let title-number(..numbers) = {
  let number = topic-number(..numbers)
  let levels = (true, false, false, false, false, false)
  if number != none and levels.at(number.split(".").len() - 1, default: false) { number }
}

// Styles of titles. The styles of topics are by depth in the chapter.
#let heading-styles = (
  part: (text: (font: brand-font, size: 20pt, fill: brand-color), draw: it => upper(it), block: (stroke: (bottom: (paint: brand-color, thickness: 1pt, dash: "dashed")), inset: (bottom: 4pt + 0.3em))),
  chapter: (text: (font: brand-font, size: 20pt, fill: brand-color), draw: it => upper(it), block: (stroke: (bottom: (paint: brand-color, thickness: 1pt, dash: "dashed")), inset: (bottom: 4pt + 0.3em))),
  appendix: (text: (font: brand-font, size: 20pt, fill: brand-color), draw: it => upper(it), block: (stroke: (bottom: (paint: brand-color, thickness: 1pt, dash: "dashed")), inset: (bottom: 4pt + 0.3em))),
  index: (text: (font: brand-font, size: 20pt, fill: brand-color), draw: it => upper(it), block: (stroke: (bottom: (paint: brand-color, thickness: 1pt, dash: "dashed")), inset: (bottom: 4pt + 0.3em))),
  topics: (
    (text: (font: brand-font, size: 20pt, fill: brand-color), draw: it => upper(it), block: (stroke: (bottom: (paint: brand-color, thickness: 1pt, dash: "dashed")), inset: (bottom: 4pt + 0.3em))),
    (text: (size: 15pt), block: (fill: rgb("#d3d3d3"), inset: 2pt)),
  ),
)

#let heading-style(it) = {
  let (kind, depth) = topic-fields(it)
  if it.at("label", default: none) == <dita:index-title> {
    heading-styles.at("index", default: (:))
  } else if kind == "topic" {
    heading-styles.topics.at(depth - 1, default: (:))
  } else {
    heading-styles.at(kind, default: (:))
  }
}

// Set the style of a title.
#let styled-title(style, it) = block(
  ..style.at("space", default: (:)),
  sticky: true,
  pad(left: style.at("indent", default: 0pt), {
    set text(..style.at("text", default: (:)))
    set align(style.at("align", default: start))
    set block(width: 100%, ..style.at("block", default: (:)))
    (style.at("draw", default: it => it))(it)
  }),
)

// Set the style of an entry in a table of contents.
#let toc-entry(styles, it) = {
  let (kind, depth) = topic-fields(it.element)
  let style = if kind == "topic" {
    let topics = styles.at("topics", default: ((:),))
    topics.at(calc.min(depth, topics.len()) - 1)
  } else {
    styles.at(kind, default: (:))
  }
  set text(..style.at("text", default: (:)))
  set block(..style.at("block", default: (:)))
  pad(left: style.at("indent", default: 0pt), it)
}

#let toc-styles = (
  chapter: (text: (weight: "bold"), block: (above: 6pt + leading, below: leading)),
  topics: (
    (indent: 20pt),
  ),
)

#let theme(body) = {
  set page(
    paper: "us-letter",
    flipped: true,
    margin: (top: 1in, bottom: 1in, inside: 30mm, outside: 20mm),
    header-ascent: 0pt,
    header: context {
      let fields = running-fields()
      if calc.odd(counter(page).get().first()) {
        margin-block(top + right, block(width: 100%, stroke: (bottom: 1pt + brand-color), inset: (top: 18pt, bottom: 0.3em), align(right, fields.title + " — " + fields.chapter-number)))
      } else {
        margin-block(top + left, top: 18pt, fields.year + " \"" + fields.folio-with-total + "\"")
      }
    },
    footer: context {
      let fields = running-fields()
      align(center, fields.folio)
    },
  )

  set text(font: "Libertinus Serif", size: 10pt, fill: rgb("#333"))
  set par(leading: leading, spacing: 6pt + leading, justify: false)

  show heading: set text(font: title-font)
  show figure.caption: set text(font: title-font)
  set heading(numbering: title-number)
  show heading.where(outlined: true): it => styled-title(heading-style(it), it)

  set outline(depth: 2, indent: 0pt)
  show outline: it => {
    // Lists of topics in a chapter have no title, and their own style
    if it.title == none { return it }
    show outline.entry: toc-entry.with(toc-styles)
    show heading: styled-title.with((text: (font: brand-font, size: 20pt, fill: brand-color), draw: it => upper(it), block: (stroke: (bottom: (paint: brand-color, thickness: 1pt, dash: "dashed")), inset: (bottom: 4pt + 0.3em))))
    it
  }

  show <dita:shortdesc>: set text(style: "italic")
  show <dita:shortdesc>: set block(stroke: (left: 2pt + brand-color), inset: (left: 6pt))
  show <dita:shortdesc>: indented.with(left: 18pt)

  set list(marker: ([\*], [–], [–], [•]))
  set enum(numbering: "A)(1)i.1.")

  show quote.where(block: true): set text(style: "italic")
  show quote.where(block: true): indented.with(left: 30pt, right: 30pt)

  show <dita:note>: set block(inset: 6pt)
  show <dita:note>: indented.with(left: 6pt)
  show <dita:note-label>: upper

  show <dita:codeblock>: set text(size: 1.125em)
  show <dita:codeblock>: set par(leading: 0.54em)
  show <dita:codeblock>: set block(fill: white, stroke: (paint: black, thickness: 1pt, dash: "dotted"), breakable: false)

  show figure.where(kind: image): set align(left)
  show figure.where(kind: image): it => block(width: 100%, stroke: 0.5pt + rgb("#c0c0c0"), inset: 5pt, it)
  show figure.caption.where(kind: image): set text(weight: "bold")
  show figure.where(kind: image): set figure.caption(position: top)
  show figure.where(kind: image): set figure(numbering: chapter-figure-number)
  show table: set text(size: 9pt)
  show <dita:table-header>: set text(fill: white)
  show figure.where(kind: table): set figure.caption(position: bottom)
  show figure.caption.where(kind: table): it => it.body

  show <dita:uicontrol>: set text(weight: "regular")
  show <dita:uicontrol>: underline
  show <dita:codeph>: it => { show raw: set text(size: 1em); it }
  show <dita:filepath>: highlight.with(fill: rgb("#ff0"))
  show <dita:filepath>: it => { show raw: set text(font: "Menlo"); it }

  show link: set text(fill: rgb("#008080"))
  show link: it => if type(it.dest) == location { it } else { underline(it) }
  show ref: set text(fill: rgb("#008080"))
  show ref: underline
  show link: it => if type(it.dest) == str and it.body != [#it.dest] { [#it (#it.dest)] } else { it }

  body
}

#let title-page(title: [], subtitle: none, authors: ()) = page(
  header: none,
  footer: none,
  numbering: none,
  background: place(bottom + center, image("theme/1-logo.svg", width: 10cm)),
  {
    set text(font: title-font)
    set align(center)
    set text(hyphenate: false)
    v(5cm)
    std.title("Guide: " + title)
    v(1cm)
    if subtitle != none {
      text(size: 20pt, fill: rgb("#808080"), subtitle)
    }
    if authors.len() > 0 {
      v(2em)
      text(size: 13pt, authors.join(", "))
    }
  },
)

#let chapter-toc-styles = (
  chapter: (
    topics: (
      (text: (fill: brand-color), indent: 2em),
    ),
  ),
)

#let chapter-introduction(kind: "chapter", body) = {
  body
  let depths = (chapter: 6)
  if kind in depths {
    show outline.entry: toc-entry.with(chapter-toc-styles.at(kind))
    block(above: 1em + leading, below: 1em + leading, topics-in-chapter(title: none, depth: depths.at(kind)))
  }
}

#let note = note.with(
  color: type => (danger: rgb("#ff0000")).at(type, default: brand-color),
  fill: type => (tip: rgb("#f0fff0")).at(type, default: rgb("#eee")),
  stroke: type => (danger: 2pt + rgb("#ff0000")).at(type, default: 1pt + rgb("#808080")),
)
#let hazard-statement = hazard-statement.with(note: note)

#let dita-table = dita-table.with(header-fill: brand-color, border: 1pt + black)

#let menu-separator() = " → "
#let page-reference(..args) = none
#let index-list = index-list.with(columns: 3)

#let document-template = document-template.with(
  theme: theme,
  title-page: title-page,
  chapter-title: it => (part: it.title, chapter: [#it.label #it.title], appendix: chapter-title(it)).at(it.kind),
  chapter-prefix: it => (part: none, chapter: [#it.label ], appendix: chapter-prefix(it)).at(it.kind),
  chapter-start: "odd",
  separate-pages: true,
  restart-figures: true,
  code-font: "Courier New",
  code-block-font: "Courier New",
)
