// Generated from a theme file by the com.elovirta.pdf plug-in.
#import "base.typ": *

#let brand-red = rgb(200, 10, 10)
#let brand-sans = ("Verdana", "Arial")

// Space between lines of text.
#let leading = 0.65em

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
  part: (text: (font: brand-sans), draw: it => smallcaps(underline(it)), align: center),
  chapter: (text: (font: brand-sans), draw: it => smallcaps(underline(it)), align: center),
  appendix: (text: (font: brand-sans), draw: it => smallcaps(underline(it)), align: center),
  index: (text: (font: brand-sans), draw: it => smallcaps(underline(it)), align: center),
  topics: (
    (text: (font: brand-sans), draw: it => smallcaps(underline(it)), align: center),
    (:),
    (:),
    (block: (stroke: 2pt + rgb("#0000ff"), inset: (bottom: 0.3em)), indent: 1cm),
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

#let theme(body) = {
  set page(
    paper: "a5",
    flipped: true,
    margin: (top: 1cm, bottom: 2cm, inside: 3cm, outside: 1.5cm),
    columns: 2,
    header-ascent: 0pt,
    header: context {
      let fields = running-fields()
      if calc.odd(counter(page).get().first()) {
        margin-block(top + end, left: 5mm - 3cm, right: 4mm - 1.5cm, block(width: 100%, fill: rgb("#c0c0c0"), stroke: (top: 1pt + rgb("#ff0000")), inset: 3pt, align(end, fields.part-title + " \\\\ \"" + fields.folio + "\"")))
      } else {
        margin-block(horizon + end, top: 4pt, none)
      }
    },
    footer: context {
      let fields = running-fields()
      if calc.odd(counter(page).get().first()) {
        align(center, underline(text(weight: 700, fields.page-number)))
      } else {
        align(center, lower(text(style: "normal", fields.page-count)))
      }
    },
  )
  set columns(gutter: 5mm)

  set text(size: 9pt, fill: brand-red, tracking: 1pt, hyphenate: true)
  set par(spacing: 3pt + leading, justify: false, first-line-indent: (amount: 1em, all: true))
  set align(center)

  set heading(numbering: title-number)
  show heading.where(outlined: true): it => styled-title(heading-style(it), it)
  show <dita:section-title>: set text(size: 10.8pt, fill: rgb("#008000"))

  set outline(indent: 0pt)
  show outline: it => {
    // Lists of topics in a chapter have no title, and their own style
    if it.title == none { return it }
    show heading: styled-title.with((text: (font: brand-sans), draw: it => smallcaps(underline(it)), align: center))
    it
  }

  set list(spacing: 2pt + leading)
  set enum(spacing: 2pt + leading)
  set list(marker: ([\#], [‣], [\-], [•]).map(text.with(fill: rgb("#ff0000"))))
  set enum(full: true, numbering: (..numbers) => {
    let formats = (("(", "I", "a)"), ("", "a", "."), ("", "i", "."), ("", "1", "."))
    let (before, format, after) = formats.at(calc.rem(numbers.pos().len() - 1, 4))
    underline(text(fill: rgb("#ff0000"), before + numbering(format, numbers.pos().last()) + after))
  })

  show <dita:dl>: set par(justify: true)
  show <dita:dl>: indented.with(left: 10pt)
  show <dita:parml>: indented.with(right: 1em)
  show footnote.entry: set text(size: 7pt)

  show <dita:note-label>: underline

  show <dita:pre>: set text(font: "Monaco")

  show figure.where(kind: image): set block(below: 1cm + leading)
  show figure.where(kind: image): it => block(width: 100%, fill: rgb("#f5f5dc"), it)
  show figure.caption.where(kind: image): set par(leading: 0.84em)
  show figure.caption.where(kind: image): set align(right)
  show figure.caption.where(kind: image): it => it.body
  show table: set par(leading: 0.44em)
  set table(inset: 2pt)
  show table.cell: set text(fill: rgb("#000080"))
  show <dita:table-header>: set text(weight: "regular")
  show figure.where(kind: table): set figure.caption(position: top)
  show figure.where(kind: table): set figure(numbering: chapter-figure-number)

  show <dita:tt>: it => { show raw: set text(font: "Menlo", size: 10pt); it }
  show strong: set text(fill: rgb("#ff0000"))
  show emph: set text(weight: "bold")
  show super: set text(fill: rgb("#0000ff"))

  show link: set text(fill: rgb("#0000ff"))
  show link: it => if type(it.dest) == location { it } else { upper(it) }
  show ref: set text(fill: rgb("#0000ff"))
  show ref: upper
  show link: it => if type(it.dest) == str { underline(text(fill: rgb("#ff0000"), it)) } else { it }
  show link: it => if type(it.dest) == str and it.body != [#it.dest] { [#it (#it.dest)] } else { it }

  body
}

#let title-page(title: [], subtitle: none, authors: ()) = page(
  header: none,
  footer: none,
  numbering: none,
  background: place(horizon + right, image("theme/1-logo.svg", width: 5cm, height: 6cm)),
  fill: rgb("#fffff0"),
  {
    set text(font: "Georgia")
    set align(left)
    set text(hyphenate: false)
    v(30%)
    {
      set par(leading: 25.2pt)
      std.title(upper(text(size: 30pt, title)))
    }
    if subtitle != none {
      v(1cm)
      underline(text(size: 16pt, subtitle))
    }
    if authors.len() > 0 {
      v(2em)
      text(size: 13pt, authors.join(", "))
    }
  },
)

#let chapter-toc-styles = (
  part: (
    topics: (
      (text: (style: "italic")),
    ),
  ),
  chapter: (:),
)

#let chapter-introduction(kind: "chapter", body) = {
  body
  let depths = (part: 2, chapter: 3)
  if kind in depths {
    show outline.entry: toc-entry.with(chapter-toc-styles.at(kind))
    block(above: 1em + leading, below: 1em + leading, topics-in-chapter(title: none, depth: depths.at(kind)))
  }
}

#let note = note.with(
  color: type => (tip: rgb("#008000")).at(type, default: note-color(type)),
  stroke: type => (warning: (paint: rgb("#ff0000"), thickness: 1pt, dash: "dashed")).at(type, default: (left: 3pt + rgb("#ff0000"))),
)
#let hazard-statement = hazard-statement.with(note: note)

#let dita-table = dita-table.with(border: (bottom: 1pt + black))

#let document-template = document-template.with(
  theme: theme,
  title-page: title-page,
  chapter-title: it => it.title,
  chapter-prefix: it => none,
  chapter-start: "odd",
  restart-figures: true,
  code-block-font: "Menlo",
)
