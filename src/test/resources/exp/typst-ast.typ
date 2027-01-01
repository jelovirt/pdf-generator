// Values
#import "base.typ": *
#let string = "\"a\\b\"\nc"
#let colors = (rgb("#abc"), black, rgb(1, 2, 3))
#let cmyk = cmyk(10%, 0.5)
#let inset = 10mm + 20%
#let markup = [\- \*a\* \[b\]]
#let default = auto
#let one-item = (1pt,)
#let empty-array = ()
#let empty-dictionary = (:)
#let lines = (
  a: (
    1,
  ),
  b: (:),
)

#let no-parameters() = [#it (#it.dest)]
#let parameters(title: [], ..fields) = {
  let local = none
  set text(size: 1em + 2pt)

  if local == none {
    v(1cm)
  } else {
    title
  }
  if "a" in fields {
    1
  } else if count > 0 {
    2
  }
  if local != none and enabled { return title }
}

show <dita:note>: underline
show figure.caption: set par(leading: 1em)
show figure.where(kind: table): it => { set table.cell(fill: white); it }

#let total = 1pt + leading
#let nested = a + b - (c + d)
#let is-sum-zero = (a and b) == c + d
#let (first, second) = calc.min(..numbers)
#let length = (a + b).len()
#let drawn = (style.at("draw"))(it)
#let by-type = type => (tip: rgb("#fff")).at(type, default: none)
#let page-number = context counter.display()
#let spread = (..args) => none
#let note = note.with(
  inset: 0pt,
)
