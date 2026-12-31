// Values
#import "base.typ": *
#let string = "\"a\\b\"\nc"
#let colors = (rgb("#abc"), black, rgb(1, 2, 3))
#let one-item = (1pt,)
#let empty-array = ()
#let empty-dictionary = (:)
#let lines = (
  a: (
    1,
  ),
  b: (:),
)

#let no-parameters() = [#it]
#let parameters(title: [], ..fields) = {
  let local = none
  set text(size: 1em + 2pt)

  if local == none {
    v(1cm)
  } else {
    title
  }
  for i in range(3) {
    [#i]
  }
}

show <dita:note>: underline
show figure.caption: set par(leading: 1em)
show figure.where(kind: table): it => { set table.cell(fill: white); it }

#let total = 1pt + leading
#let by-type = type => (tip: rgb("#fff")).at(type, default: none)
#let page-number = context counter.display()
#let spread = (..args) => none
#let note = note.with(
  inset: 0pt,
)
