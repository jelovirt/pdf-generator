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

The elements of the tree are in four namespaces:

| Prefix | Namespace | Elements |
|---|---|---|
| `t` | `http://com.elovirta.pdf/typst` | Syntax and values, such as `t:let`, `t:show`, and `t:length` |
| `op` | `http://com.elovirta.pdf/typst/operator` | Operators, such as `op:add` and `op:eq` |
| `std` | `http://com.elovirta.pdf/typst/std` | Calls of functions in the Typst standard library, such as `std:text` |
| `tpl` | `http://com.elovirta.pdf/typst/template` | Calls of functions that `base.typ` or the generated template defines, such as `tpl:note` |

A function name without a call is `t:variable`, and access to a field is `t:field`. For example, this is `show figure.caption: set text(size: 9pt)`:

```xml
<t:show>
  <t:selector>
    <t:field name="caption">
      <t:variable name="figure"/>
    </t:field>
  </t:selector>
  <t:set>
    <std:text>
      <t:arg name="size">
        <t:length>9pt</t:length>
      </t:arg>
    </std:text>
  </t:set>
</t:show>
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
