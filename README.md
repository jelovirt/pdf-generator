# DITA-OT PDF plug-in generator ![Node.js CI] ![Netlify Status]

DITA-OT PDF plug-in generator is a TypeScript program that generates DITA-OT plug-ins that extend the default PDF2 plug-in.

## Development

1.  Install dependencies
    ```sh
    > nvm use
    > npm install
    ```
2.  Start development server
    ```sh
    > npm start
    ```
    Generator UI is available at http://localhost:1234.

### Testing

1.  Run unit-tests
    ```sh
    > npm test
    ```

## Distribution

1.  Install dependencies
    ```sh
    > nvm use
    > npm install
    ```
2.  Run distribution build
    ```sh
    > npm run build
    ```
    Distribution files are available in `dist` directory.

## Theme plug-in

The `com.elovirta.pdf` DITA-OT plug-in reads a theme file during the build and generates the customization for it. The code is in `src/main/java` and `src/generator`:

| Package | Purpose |
|---|---|
| `common` | Reads a theme file, and resolves `extends`, variables, and shorthand properties. |
| `pdf2` | Generates a customization of the PDF2 plug-in. |
| `typst` | Generates a template for the [com.elovirta.typst](https://github.com/jelovirt/com.elovirta.typst) plug-in. |

To run the tests and build the plug-in package in `build/distributions`:

```sh
> ./gradlew test dist
```

### Typst

To use a theme with Typst, install both plug-ins and set `theme`:

```sh
> dita --input=book.ditamap --format=typst --theme=theme.yaml
```

The generated template extends `base.typ` of the Typst plug-in, and contains only what the theme sets. To add the values of the default theme, set `extends: default` in the theme.

As in PDF2 output, the font of the `body` style doesn't apply to titles, captions, and the cover. They are sans-serif unless the theme sets their font.

The generator works in three steps:

1. `template.xsl`, and the stylesheets that it includes, convert the theme to a syntax tree of Typst code: XML elements for syntax, operators, and function calls. The templates write these elements directly, and don't need to check that the theme sets each value.
2. `simplify.xsl` removes arguments and dictionary entries without a value, and rules without arguments.
3. `ast2typ.xsl` converts the tree to Typst code, and describes the elements.

Elements that are also in the syntax tree of the [Typst plug-in](https://github.com/jelovirt/com.elovirta.typst) have the same names, prefixes, and namespaces there. Names are from the [Typst reference](https://typst.app/docs/reference/):

| Prefix | Namespace | Elements |
|---|---|---|
| `code` | `com.elovirta.typst.code` | Code, such as `code:let`, `code:show`, and `code:argument` |
| `type` | `com.elovirta.typst.type` | Values, such as `type:str` and `type:length` |
| `op` | `com.elovirta.typst.operator` | Operators, such as `op:add` and `op:eq` |
| `foundations`, `model`, `text`, `layout`, `visualize`, `introspection` | `com.elovirta.typst.` and the prefix | Calls of functions in the Typst library with the same name, such as `text:text` |
| `tpl` | `com.elovirta.typst.template` | Calls of functions that `base.typ` or the generated template defines, such as `tpl:topic-fields` |

Functions and variables in the stylesheets are not a part of the tree. Those that only this plug-in has are in the `http://com.elovirta.pdf/typst` namespace, with the prefix `t`, such as `t:style()`.

A function name without a call is `code:variable`, and access to a field is `code:field`. For example, this is `show figure.caption: set text(size: 9pt)`:

```xml
<code:show>
  <code:selector>
    <code:field name="caption">
      <code:variable name="figure"/>
    </code:field>
  </code:selector>
  <code:set>
    <text:text>
      <code:argument name="size">
        <type:length>9pt</type:length>
      </code:argument>
    </text:text>
  </code:set>
</code:show>
```

Functions that are the same in all templates are in `functions.xsl`. The tree has no elements for Typst code as text, so add an element to `ast2typ.xsl` if you need syntax that it doesn't have.

The following aren't supported:

- Fields and variables in content that the Typst plug-in doesn't have. The build log has a warning for each.
- Mirrored page margins together with `start-indent` in the `body` style.
- XSL-FO functions in lengths, other than `from-parent()`.

## Donating

Support this project and others by [@jelovirt](https://github.com/jelovirt) via [GitHub Sponsors](https://github.com/sponsors/jelovirt).

## License

DITA-OT PDF plug-in generator is licensed for use under the [Apache License 2.0](http://www.apache.org/licenses/LICENSE-2.0).

[netlify status]: https://api.netlify.com/api/v1/badges/55797fd8-f3be-41c7-b252-c52de60e3917/deploy-status
[node.js ci]: https://github.com/jelovirt/pdf-generator/workflows/Test/badge.svg
