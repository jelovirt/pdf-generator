<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:typ="com.elovirta.typst">

  <!-- Typst functions that are the same in all templates. A template has only those that it uses. -->

  <xsl:variable name="indented-function" as="element(typ:group)">
    <typ:group>
      <typ:verbatim>
// Indent a block. The outer block has only the spacing that rules set, not the background and the borders.
#let indented(..padding, body) = block(
  width: 100%,
  fill: none,
  stroke: none,
  inset: padding.named(),
  body,
)
</typ:verbatim>
    </typ:group>
  </xsl:variable>

  <xsl:variable name="margin-block-function" as="element(typ:group)">
    <typ:group>
      <typ:verbatim>
// Content of a header or a footer. The padding is relative to the text area, so negative values extend it.
#let margin-block(position, ..padding, body) = block(
  width: 100%,
  height: 100%,
  align(position, pad(..padding, body)),
)
</typ:verbatim>
    </typ:group>
  </xsl:variable>

  <!-- Requires the heading-styles variable. -->
  <xsl:variable name="title-functions" as="element(typ:group)+">
    <typ:group>
      <typ:verbatim>
#let heading-style(it) = {
  let (kind, depth) = topic-fields(it)
  if it.at("label", default: none) == &lt;dita:index-title> { heading-styles.at("index", default: (:)) }
  else if kind == "topic" { heading-styles.topics.at(depth - 1, default: (:)) }
  else { heading-styles.at(kind, default: (:)) }
}
</typ:verbatim>
    </typ:group>
    <typ:group>
      <typ:verbatim>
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
</typ:verbatim>
    </typ:group>
  </xsl:variable>

  <xsl:variable name="toc-entry-function" as="element(typ:group)">
    <typ:group>
      <typ:verbatim>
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
</typ:verbatim>
    </typ:group>
  </xsl:variable>

  <!-- Default title page with the font of titles, for a theme that has no styles for the cover. -->
  <xsl:variable name="default-title-page" as="element(typ:group)">
    <typ:group>
      <typ:verbatim>
#let title-page = (..fields) => {
  set text(font: title-font)
  title-page(..fields)
}
</typ:verbatim>
    </typ:group>
  </xsl:variable>

</xsl:stylesheet>
