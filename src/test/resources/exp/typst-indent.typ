// Generated from a theme file by the com.elovirta.pdf plug-in.
#import "base.typ": *

// Space between lines of text.
#let leading = 0.64em
// Distance of the text from the left page margin. Titles start at the margin.
#let body-indent = 50pt

// Content of a header or a footer. The padding is relative to the text area, so negative values extend it.
#let margin-block(position, ..padding, body) = block(
  width: 100%,
  height: 100%,
  align(position, pad(..padding, body)),
)

// Styles of titles. The styles of topics are by depth in the chapter.
#let heading-styles = (
  part: (space: (above: leading), indent: -50pt),
  chapter: (space: (above: leading), indent: -50pt),
  appendix: (space: (above: leading), indent: -50pt),
  index: (space: (above: leading), indent: -50pt),
  topics: (
    (indent: -50pt),
    (indent: -50pt),
    (indent: -50pt),
    (indent: 10pt),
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
  topics: (
    (indent: 62pt),
  ),
)

#let theme(body) = {
  set page(
    margin: (top: 2.5cm, bottom: 2.5cm, left: 20mm + body-indent, right: 20mm),
    header-ascent: 0pt,
    header: context {
      let fields = running-fields()
      margin-block(horizon + end, left: -10mm - 50pt, right: -10mm, fields.chapter-title)
    },
  )

  set par(leading: leading)

  set heading(numbering: topic-number)
  show heading.where(outlined: true): it => styled-title(heading-style(it), it)

  set outline(indent: 0pt)
  show outline: it => {
    // Lists of topics in a chapter have no title, and their own style
    if it.title == none { return it }
    show outline.entry: toc-entry.with(toc-styles)
    show heading: styled-title.with((indent: -50pt))
    it
  }

  set list(marker: ([•], [‣], [–], [•]).map(text.with(fill: rgb("#6c757d"))))
  set enum(full: true, numbering: (..numbers) => {
    let formats = (("", "1", "."), ("", "a", "."), ("", "i", "."), ("", "1", "."))
    let (before, format, after) = formats.at(calc.rem(numbers.pos().len() - 1, 4))
    text(fill: rgb("#6c757d"), before + numbering(format, numbers.pos().last()) + after)
  })

  show <dita:note>: set block(inset: 6pt)

  show <dita:codeblock>: set text(size: 8pt)
  show <dita:pre>: set text(size: 8pt)

  body
}

#let document-template = document-template.with(
  theme: theme,
)
