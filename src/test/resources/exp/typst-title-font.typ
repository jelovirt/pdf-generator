// Generated from a theme file by the com.elovirta.pdf plug-in.
#import "base.typ": *

// Space between lines of text.
#let leading = 0.65em
// Font of titles, captions, and the title page, if they have no font of their own.
#let title-font = ("Helvetica", "Arial", "Liberation Sans")

// Styles of titles. The styles of topics are by depth in the chapter.
#let heading-styles = (
  topics: (
    (:),
    (text: (font: "Courier New")),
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

#let theme(body) = {
  set text(font: "Times New Roman")

  show heading: set text(font: title-font)
  show figure.caption: set text(font: title-font)
  show heading.where(outlined: true): it => styled-title(heading-style(it), it)

  body
}

#let title-page = (..fields) => {
  set text(font: title-font)
  title-page(..fields)
}

#let document-template = document-template.with(
  theme: theme,
  title-page: title-page,
)
