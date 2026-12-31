<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:map="http://www.w3.org/2005/xpath-functions/map"
                xmlns:array="http://www.w3.org/2005/xpath-functions/array"
                xmlns:t="http://com.elovirta.pdf/typst"
                exclude-result-prefixes="xs map array t"
                expand-text="yes">

  <!--
    Generates a template for the com.elovirta.typst plug-in.

    The template extends base.typ, which the plug-in puts in the same directory, and has only the rules for values that
    the theme sets. Functions here return lines of Typst code.
  -->

  <xsl:import href="../common/properties.xsl"/>
  <xsl:import href="values.xsl"/>

  <xsl:output method="text" encoding="UTF-8"/>

  <!-- The theme, with numbers as strings, because most properties can have both. -->
  <xsl:variable name="theme" as="map(*)"
                select="map:for-each(., function($key, $value) {
                          map{ $key: if ($value instance of xs:numeric) then string($value) else $value }
                        }) => map:merge()"/>

  <!-- Properties without the suffix of keeps and spaces, such as ".within-page". -->
  <xsl:variable name="style-properties" as="xs:string*"
                select="distinct-values(($allProperties ! replace(., '\..+$', ''), 'padding'))"/>

  <xsl:template match=".[. instance of map(*)]">
    <xsl:value-of select="$lines" separator="&#xA;"/>
    <xsl:text>&#xA;</xsl:text>
  </xsl:template>

  <!-- ===== Theme values ===== -->

  <!-- Get the properties that start with a prefix, such as "style-note". -->
  <xsl:function name="t:properties" as="map(*)">
    <xsl:param name="prefix" as="xs:string"/>
    <xsl:map>
      <xsl:for-each-group select="map:keys($theme)[starts-with(., $prefix || '-')]"
                          group-by="replace(substring-after(., $prefix || '-'), '\.(within-\w+|optimum)$', '')">
        <xsl:if test="current-grouping-key() = $style-properties and exists($theme(current-group()[1]))">
          <xsl:map-entry key="current-grouping-key()" select="string($theme(current-group()[1]))"/>
        </xsl:if>
      </xsl:for-each-group>
    </xsl:map>
  </xsl:function>

  <!-- Get a style with the properties of the style that it extends. -->
  <xsl:function name="t:style" as="map(*)">
    <xsl:param name="name" as="xs:string"/>
    <xsl:variable name="extends" select="$theme('style-' || $name || '-extends')" as="xs:string?"/>
    <xsl:sequence select="map:merge((t:properties('style-' || $name), $extends[. ne $name] ! t:style(.)))"/>
  </xsl:function>

  <xsl:function name="t:has-style" as="xs:boolean">
    <xsl:param name="names" as="xs:string*"/>
    <xsl:sequence select="some $name in $names satisfies map:size(t:style($name)) gt 0"/>
  </xsl:function>

  <!-- Convert the content of a header, a label, or a separator to an expression. -->
  <xsl:function name="t:content" as="xs:string">
    <xsl:param name="content" as="array(*)"/>
    <xsl:param name="fields" as="map(xs:string, xs:string)"/>
    <xsl:variable name="terms" as="xs:string*">
      <xsl:for-each select="$content?*">
        <xsl:choose>
          <xsl:when test=".?kind eq 'text'">
            <xsl:sequence select="t:string(.?value)"/>
          </xsl:when>
          <xsl:when test=".?kind eq 'field' and map:contains($fields, .?value)">
            <xsl:sequence select="$fields(.?value)"/>
          </xsl:when>
          <xsl:otherwise>
            <xsl:message>Content {.?kind} '{.?value}' is not supported</xsl:message>
          </xsl:otherwise>
        </xsl:choose>
      </xsl:for-each>
    </xsl:variable>
    <xsl:sequence select="if (exists($terms)) then string-join($terms, ' + ') else 'none'"/>
  </xsl:function>

  <xsl:variable name="running-fields" as="map(xs:string, xs:string)">
    <xsl:map>
      <xsl:for-each select="'title', 'chapter', 'chapter-title', 'chapter-number', 'appendix', 'appendix-title',
                            'appendix-number', 'part', 'part-title', 'part-number', 'chapter-or-part-or-appendix',
                            'folio', 'page-number', 'page-count', 'folio-with-total', 'year'">
        <xsl:map-entry key="." select="'fields.' || ."/>
      </xsl:for-each>
    </xsl:map>
  </xsl:variable>

  <xsl:variable name="body" select="t:style('body')" as="map(*)"/>
  <!-- In the PDF plug-in, the font of the body text doesn't apply to titles, captions, and the cover. -->
  <xsl:variable name="title-font" select="$body ?font-family ! t:font('sans-serif')" as="xs:string?"/>
  <xsl:variable name="body-size" as="map(*)"
                select="(t:parse-length($body ?font-size)[empty(.('em')) and empty(.('%'))], map{ 'pt': 11 })[1]"/>
  <!-- Distance of the body text from the page margin. Titles are not indented. -->
  <xsl:variable name="body-indent" select="(t:length-value($body ?start-indent), $t:zero)[1]" as="map(*)"/>
  <xsl:variable name="has-indent" select="not(t:is-zero($body-indent))" as="xs:boolean"/>

  <!-- ===== Code helpers ===== -->

  <xsl:function name="t:indent" as="xs:string*">
    <xsl:param name="lines" as="xs:string*"/>
    <xsl:sequence select="$lines ! (if (.) then '  ' || . else .)"/>
  </xsl:function>

  <!-- Section of the template that starts with an empty line, if it has any lines. -->
  <xsl:function name="t:section" as="xs:string*">
    <xsl:param name="lines" as="xs:string*"/>
    <xsl:sequence select="if (exists($lines)) then ('', $lines) else ()"/>
  </xsl:function>

  <xsl:function name="t:call" as="xs:string">
    <xsl:param name="name" as="xs:string"/>
    <xsl:param name="arguments" as="xs:string*"/>
    <xsl:sequence select="$name || '(' || string-join($arguments, ', ') || ')'"/>
  </xsl:function>

  <!-- Call with each argument on its own line. -->
  <xsl:function name="t:long-call" as="xs:string*">
    <xsl:param name="name" as="xs:string"/>
    <xsl:param name="arguments" as="xs:string*"/>
    <xsl:sequence select="$name || '(', t:indent($arguments ! (. || ',')), ')'"/>
  </xsl:function>

  <xsl:function name="t:set" as="xs:string*">
    <xsl:param name="selector" as="xs:string?"/>
    <xsl:param name="element" as="xs:string"/>
    <xsl:param name="arguments" as="xs:string*"/>
    <xsl:sequence select="if (exists($arguments))
                          then ($selector ! ('show ' || . || ': ')) || 'set ' || t:call($element, $arguments)
                          else ()"/>
  </xsl:function>

  <!-- Apply text properties to an expression. -->
  <xsl:function name="t:styled" as="xs:string">
    <xsl:param name="style" as="map(*)"/>
    <xsl:param name="expression" as="xs:string"/>
    <xsl:variable name="arguments" select="t:text-arguments($style)" as="xs:string*"/>
    <xsl:variable name="text" as="xs:string"
                  select="if (exists($arguments)) then t:call('text', ($arguments, $expression)) else $expression"/>
    <xsl:sequence select="t:drawn($style, $text)"/>
  </xsl:function>

  <!-- Apply the functions that change text, such as underline, to an expression. -->
  <xsl:function name="t:drawn" as="xs:string">
    <xsl:param name="style" as="map(*)"/>
    <xsl:param name="expression" as="xs:string"/>
    <xsl:sequence select="fold-left(t:text-functions($style), $expression, function($a, $b) { t:call($b, $a) })"/>
  </xsl:function>

  <!-- ===== Rules for elements ===== -->

  <!-- Rules for text in a line. -->
  <xsl:function name="t:inline-rules" as="xs:string*">
    <xsl:param name="selector" as="xs:string"/>
    <xsl:param name="style" as="map(*)"/>
    <xsl:sequence select="
      t:set($selector, 'text', t:text-arguments($style)),
      t:text-functions($style) ! ('show ' || $selector || ': ' || .),
      t:color($style ?background-color) ! ('show ' || $selector || ': highlight.with(fill: ' || . || ')')
      "/>
  </xsl:function>

  <!-- Rules for blocks. For $parent-size, see t:font-size. -->
  <xsl:function name="t:block-rules" as="xs:string*">
    <xsl:param name="selector" as="xs:string"/>
    <xsl:param name="style" as="map(*)"/>
    <xsl:param name="parent-size" as="map(*)?"/>
    <xsl:variable name="indentation" select="t:indentation($style)" as="xs:string*"/>
    <xsl:sequence select="
      t:set($selector, 'text', t:text-arguments($style, $parent-size)),
      t:text-functions($style) ! ('show ' || $selector || ': ' || .),
      t:leading($style) ! t:set($selector, 'par', 'leading: ' || .),
      t:alignment($style) ! t:set($selector, 'align', .),
      ($style ?text-align)[. = 'justify'] ! t:set($selector, 'par', 'justify: true'),
      t:set($selector, 'block', t:block-arguments($style)),
      (if (exists($indentation)) then 'show ' || $selector || ': ' || t:call('indented.with', $indentation) else ())
      "/>
  </xsl:function>

  <xsl:function name="t:block-rules" as="xs:string*">
    <xsl:param name="selector" as="xs:string"/>
    <xsl:param name="style" as="map(*)"/>
    <xsl:sequence select="t:block-rules($selector, $style, ())"/>
  </xsl:function>

  <xsl:variable name="indented" as="xs:string*" select="
    '// Indent a block. The outer block has only the spacing that rules set, not the background and the borders.',
    '#let indented(..padding, body) = block(',
    '  width: 100%,',
    '  fill: none,',
    '  stroke: none,',
    '  inset: padding.named(),',
    '  body,',
    ')'"/>

  <!--
    Arguments of the pad function for the indentation of a block. In XSL-FO, the indentation is the distance to the
    content, and padding is outside of it. An absolute start-indent includes the indentation of the body text.
  -->
  <xsl:function name="t:indentation" as="xs:string*">
    <xsl:param name="style" as="map(*)"/>
    <xsl:for-each select="('start', 'end')">
      <xsl:variable name="value" select="$style(. || '-indent')" as="item()?"/>
      <xsl:variable name="indent" select="t:length-value($value)" as="map(*)?"/>
      <xsl:if test="exists($indent)">
        <xsl:variable name="parent" as="map(*)"
                      select="if (. eq 'start' and not(contains(string($value), 'from-parent')))
                              then $body-indent
                              else $t:zero"/>
        <xsl:variable name="pad" as="map(*)"
                      select="t:subtract(t:subtract($indent, $parent), (t:padding($style, .), $t:zero)[1])"/>
        <xsl:if test="not(t:is-zero($pad))">
          <xsl:sequence select="$t:sides(.) || ': ' || t:format-length($pad)"/>
        </xsl:if>
      </xsl:if>
    </xsl:for-each>
  </xsl:function>

  <!-- Remove properties that have the same effect as the default of the element. -->
  <xsl:function name="t:without-defaults" as="map(*)">
    <xsl:param name="style" as="map(*)"/>
    <xsl:param name="defaults" as="map(*)"/>
    <xsl:sequence select="map:remove($style, map:keys($defaults)[$style(.) = $defaults(.)])"/>
  </xsl:function>

  <!-- ===== Page ===== -->

  <xsl:variable name="default-margin" select="map{ 'cm': 2.5 }" as="map(*)"/>
  <xsl:variable name="margins" as="map(xs:string, map(*))">
    <xsl:map>
      <xsl:for-each select="'top', 'bottom', 'inside', 'outside'">
        <xsl:map-entry key="." select="(t:length-value($theme('page-' || .)), $default-margin)[1]"/>
      </xsl:for-each>
    </xsl:map>
  </xsl:variable>
  <xsl:variable name="is-two-sided" select="boolean($theme ?page-mirror-margins)" as="xs:boolean"/>
  <xsl:variable name="has-mirrored-margins" as="xs:boolean"
                select="$is-two-sided and not($has-indent) and not(deep-equal($margins ?inside, $margins ?outside))"/>
  <xsl:variable name="has-margins" as="xs:boolean"
                select="$has-indent or (map:keys($margins) ! ('page-' || .)) = map:keys($theme)"/>

  <xsl:variable name="paper-names" as="map(xs:string, xs:string)" select="map{
    '297mm 420mm': 'a3',
    '210mm 297mm': 'a4',
    '148mm 210mm': 'a5',
    '184.1mm 266.7mm': 'us-executive',
    '182mm 257mm': 'jis-b5',
    '8.5in 14in': 'us-legal',
    '8.5in 11in': 'us-letter'
    }"/>

  <xsl:function name="t:page-size" as="xs:string*">
    <xsl:variable name="width" select="t:length($theme ?page-width)" as="xs:string?"/>
    <xsl:variable name="height" select="t:length($theme ?page-height)" as="xs:string?"/>
    <xsl:variable name="portrait" select="$paper-names($width || ' ' || $height)" as="xs:string?"/>
    <xsl:variable name="landscape" select="$paper-names($height || ' ' || $width)" as="xs:string?"/>
    <xsl:sequence select="if (exists($portrait)) then 'paper: ' || t:string($portrait)
                          else if (exists($landscape)) then ('paper: ' || t:string($landscape), 'flipped: true')
                          else ($width ! ('width: ' || .), $height ! ('height: ' || .))"/>
  </xsl:function>

  <xsl:function name="t:page-margin" as="xs:string">
    <xsl:param name="with-indent" as="xs:boolean"/>
    <xsl:variable name="m" select="map:merge(map:keys($margins) ! map{ .: t:format-length($margins(.)) })" as="map(*)"/>
    <xsl:variable name="left" as="xs:string"
                  select="if (not($with-indent)) then $m ?inside
                          else if (t:is-zero($margins ?inside)) then 'body-indent'
                          else $m ?inside || ' + body-indent'"/>
    <xsl:sequence select="if ($has-mirrored-margins)
                          then t:dictionary(('top', 'bottom', 'inside', 'outside') ! (. || ': ' || $m(.)))
                          else if (count(distinct-values(($m?*, $left))) eq 1)
                          then $left
                          else t:dictionary(('top: ' || $m ?top, 'bottom: ' || $m ?bottom,
                                             'left: ' || $left, 'right: ' || $m ?outside))"/>
  </xsl:function>

  <!-- Properties that need the exact position of a header or a footer in the page margin. -->
  <xsl:variable name="position-properties" as="xs:string+"
                select="'start-indent', 'end-indent', 'padding-before', 'padding-after', 'padding-start', 'padding-end',
                        'padding', 'display-align'"/>

  <!-- Header or footer of odd or even pages. -->
  <xsl:function name="t:running-content" as="xs:string">
    <xsl:param name="area" as="xs:string"/>
    <xsl:param name="side" as="xs:string"/>
    <xsl:variable name="style" select="t:properties($area || '-' || $side)" as="map(*)"/>
    <xsl:variable name="content" select="$theme($area || '-' || $side || '-content')" as="array(*)?"/>
    <xsl:variable name="expression" as="xs:string"
                  select="if (exists($content)) then t:content($content, $running-fields)
                          else if ($area eq 'header') then 'fields.title' else 'fields.folio'"/>
    <xsl:variable name="text" select="t:styled($style, $expression)" as="xs:string"/>
    <xsl:variable name="horizontal" as="xs:string"
                  select="(t:alignment($style), if ($area eq 'header') then 'end' else 'center')[1]"/>
    <xsl:variable name="stroke" select="t:stroke($style)[. ne 'none']" as="xs:string?"/>
    <xsl:variable name="fill" select="t:color($style ?background-color)" as="xs:string?"/>
    <xsl:choose>
      <xsl:when test="$position-properties = map:keys($style) or exists(($stroke, $fill))">
        <xsl:variable name="vertical" as="xs:string"
                      select="(map{ 'before': 'top', 'center': 'horizon', 'after': 'bottom' }(string($style ?display-align)),
                               if (empty(($style('padding-before'), $style('padding-after'), $style ?padding))) then 'horizon'
                               else if ($area eq 'header') then 'top'
                               else 'bottom')[1]"/>
        <xsl:variable name="left-margin" as="map(*)"
                      select="t:add($margins(if ($has-mirrored-margins and $side eq 'even') then 'outside' else 'inside'),
                                    $body-indent)"/>
        <xsl:variable name="right-margin" as="map(*)"
                      select="$margins(if ($has-mirrored-margins and $side eq 'even') then 'inside' else 'outside')"/>
        <xsl:variable name="indents" as="xs:string*">
          <xsl:if test="exists($style ?start-indent)">left: {t:format-length(t:subtract(t:length-value($style ?start-indent), $left-margin))}</xsl:if>
          <xsl:if test="exists($style ?end-indent)">right: {t:format-length(t:subtract(t:length-value($style ?end-indent), $right-margin))}</xsl:if>
        </xsl:variable>
        <xsl:variable name="paddings" as="xs:string*"
                      select="('before', 'after') ! (let $side := . return
                              t:padding($style, .)[not(t:is-zero(.))] ! ($t:sides($side) || ': ' || t:format-length(.)))"/>
        <xsl:variable name="box" as="xs:string"
                      select="if (exists(($stroke, $fill)))
                              then t:call('block', ('width: 100%', t:box-arguments(t:with-descender($style)),
                                                    t:call('align', ($horizontal, $text))))
                              else $text"/>
        <xsl:variable name="pads" as="xs:string*"
                      select="$indents, if (exists(($stroke, $fill))) then () else $paddings"/>
        <xsl:sequence select="t:call('margin-block', ($vertical || ' + ' || $horizontal, $pads, $box))"/>
      </xsl:when>
      <xsl:otherwise>
        <xsl:sequence select="t:call('align', ($horizontal, $text))"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:function>

  <xsl:function name="t:running-area" as="xs:string*">
    <xsl:param name="area" as="xs:string"/>
    <xsl:if test="some $key in map:keys($theme) satisfies matches($key, '^' || $area || '-(odd|even)-')">
      <xsl:variable name="odd" select="t:running-content($area, 'odd')" as="xs:string"/>
      <xsl:variable name="even" select="if ($is-two-sided) then t:running-content($area, 'even') else $odd"
                    as="xs:string"/>
      <xsl:sequence select="
        (if (contains($odd || $even, 'margin-block('))
         then (if ($area eq 'header') then 'header-ascent: 0pt,' else 'footer-descent: 0pt,')
         else ()),
        $area || ': context {',
        t:indent((
          'let fields = running-fields()'[contains($odd || $even, 'fields.')],
          if ($odd eq $even) then $odd
          else ('if calc.odd(counter(page).get().first()) {', t:indent($odd), '} else {', t:indent($even), '}')
        )),
        '},'
        "/>
    </xsl:if>
  </xsl:function>

  <xsl:variable name="margin-block" as="xs:string*" select="
    '// Content of a header or a footer. The padding is relative to the text area, so negative values extend it.',
    '#let margin-block(position, ..padding, body) = block(',
    '  width: 100%,',
    '  height: 100%,',
    '  align(position, pad(..padding, body)),',
    ')'"/>

  <xsl:function name="t:page-rules" as="xs:string*">
    <xsl:if test="$is-two-sided and $has-indent and not(deep-equal($margins ?inside, $margins ?outside))">
      <xsl:message>Mirrored page margins are not supported when the body text has a start-indent</xsl:message>
    </xsl:if>
    <xsl:variable name="arguments" as="xs:string*"
                  select="t:page-size() ! (. || ','),
                          ('margin: ' || t:page-margin($has-indent) || ',')[$has-margins],
                          ('columns: ' || $theme ?body-column-count || ',')[$theme ?body-column-count],
                          t:running-area('header'),
                          t:running-area('footer')"/>
    <xsl:sequence select="if (exists($arguments)) then ('set page(', t:indent($arguments), ')') else (),
                          t:length($theme ?column-gap) ! ('set columns(gutter: ' || . || ')')"/>
  </xsl:function>

  <!-- ===== Body text ===== -->

  <xsl:variable name="leading" select="t:leading($body)" as="xs:string?"/>

  <xsl:function name="t:body-rules" as="xs:string*">
    <!-- Paragraphs have the same space before and after. -->
    <xsl:variable name="spaces" as="map(*)*"
                  select="($body ?space-after, $body ?space-before) ! t:length-value(.)"/>
    <xsl:variable name="spacing" select="($spaces[not(t:is-zero(.))], $spaces)[1]" as="map(*)?"/>
    <xsl:variable name="text-align" select="string($body ?text-align)" as="xs:string"/>
    <xsl:variable name="first-line" as="map(*)?"
                  select="t:length-value($body ?text-indent)[not(t:is-zero(.))]"/>
    <xsl:sequence select="
      t:set((), 'text', t:text-arguments($body)),
      t:set((), 'par', (
        'leading: leading'[exists($leading)],
        $spacing ! ('spacing: ' || t:space(t:format-length(.))),
        (if ($text-align eq 'justify') then 'justify: true' else if ($text-align) then 'justify: false' else ()),
        $first-line ! ('first-line-indent: (amount: ' || t:format-length(.) || ', all: true)')
      )),
      t:alignment($body)[. = ('center', 'end', 'right')] ! t:set((), 'align', .)
      "/>
  </xsl:function>

  <!-- ===== Titles ===== -->

  <xsl:variable name="topic-styles" as="xs:string+"
                select="(1 to 6) ! string-join((1 to .) ! 'topic', '-')"/>
  <xsl:variable name="chapter-kinds" select="'part', 'chapter', 'appendix'" as="xs:string+"/>
  <xsl:variable name="has-title-styles" as="xs:boolean"
                select="$has-indent or t:has-style(($topic-styles, $chapter-kinds, 'index'))"/>

  <!-- Entry of heading-styles: arguments for text, for the space around the title, and for the block. -->
  <xsl:function name="t:title-style" as="xs:string">
    <xsl:param name="style" as="map(*)"/>
    <xsl:param name="is-outdented" as="xs:boolean"/>
    <xsl:variable name="indent" as="map(*)?"
                  select="(t:length-value($style ?start-indent), $t:zero[$is-outdented])[1]"/>
    <xsl:variable name="pad" select="$indent ! t:subtract(., $body-indent)" as="map(*)?"/>
    <xsl:variable name="box" as="xs:string*"
                  select="t:box-arguments(t:with-descender(t:without-zero-padding($style)))[. ne 'stroke: none']"/>
    <xsl:sequence select="t:dictionary((
      t:text-arguments($style, $body-size)[1] ! ('text: ' || t:dictionary(t:text-arguments($style, $body-size))),
      t:text-functions($style)[1] ! ('draw: it => ' || t:drawn($style, 'it')),
      t:alignment($style) ! ('align: ' || .),
      t:spacing-arguments($style)[1] ! ('space: ' || t:dictionary(t:spacing-arguments($style))),
      $box[1] ! ('block: ' || t:dictionary($box)),
      $pad[not(t:is-zero(.))] ! ('indent: ' || t:format-length(.))
      ))"/>
  </xsl:function>

  <xsl:function name="t:without-zero-padding" as="map(*)">
    <xsl:param name="style" as="map(*)"/>
    <xsl:sequence select="map:remove($style, map:keys($style)[starts-with(., 'padding')]
                                                             [t:parse-length($style(.)) ! t:is-zero(.)])"/>
  </xsl:function>

  <!-- Add the space for letters below the baseline, which Typst doesn't have, before a border below the title. -->
  <xsl:function name="t:with-descender" as="map(*)">
    <xsl:param name="style" as="map(*)"/>
    <xsl:variable name="line" select="string($style ?border-after-style)" as="xs:string"/>
    <xsl:sequence select="if ($line and not($line = ('none', 'hidden')))
                          then map:put($style, 'padding-after',
                                       t:format-length(t:add((t:padding($style, 'after'), $t:zero)[1], map{ 'em': 0.3 })))
                          else $style"/>
  </xsl:function>

  <xsl:function name="t:without-zero-space-before" as="map(*)">
    <xsl:param name="style" as="map(*)"/>
    <xsl:sequence select="if (t:parse-length($style ?space-before) ! t:is-zero(.))
                          then map:remove($style, 'space-before')
                          else $style"/>
  </xsl:function>

  <!-- Remove empty styles from the end. -->
  <xsl:function name="t:trim-styles" as="xs:string*">
    <xsl:param name="styles" as="xs:string*"/>
    <xsl:sequence select="$styles[position() le max((0, index-of($styles ! (. ne '(:)'), true())))]"/>
  </xsl:function>

  <xsl:variable name="title-styles" as="xs:string*">
    <xsl:if test="$has-title-styles">
      <xsl:variable name="first" select="t:style('topic')" as="map(*)"/>
      <xsl:variable name="chapters" as="map(xs:string, xs:string)">
        <xsl:map>
          <xsl:for-each select="$chapter-kinds, 'index'">
            <xsl:map-entry key="." select="t:title-style(map:merge((t:style(.), $first)), true())"/>
          </xsl:for-each>
        </xsl:map>
      </xsl:variable>
      <xsl:variable name="topics" as="xs:string+">
        <xsl:for-each select="$topic-styles">
          <!-- Titles at the first level often have no space before them, because they start a page in a map without
               chapters. Topics in a chapter don't. In the PDF plug-in, titles have the indentation of the text from
               the fourth level. -->
          <xsl:sequence select="t:title-style(if (position() eq 1) then t:without-zero-space-before(t:style(.)) else t:style(.),
                                              position() le 3)"/>
        </xsl:for-each>
      </xsl:variable>
      <xsl:sequence select="
        '// Styles of titles. The styles of topics are by depth in the chapter.',
        '#let heading-styles = (',
        ($chapter-kinds, 'index')[$chapters(.) ne '(:)'] ! ('  ' || . || ': ' || $chapters(.) || ','),
        '  topics: (',
        t:trim-styles($topics) ! ('    ' || . || ','),
        '  ),',
        ')',
        '',
        '#let heading-style(it) = {',
        '  let (kind, depth) = topic-fields(it)',
        '  if it.at(&quot;label&quot;, default: none) == &lt;dita:index-title&gt; { heading-styles.at(&quot;index&quot;, default: (:)) }',
        '  else if kind == &quot;topic&quot; { heading-styles.topics.at(depth - 1, default: (:)) }',
        '  else { heading-styles.at(kind, default: (:)) }',
        '}', '',
        '// Set the style of a title.',
        '#let styled-title(style, it) = block(',
        '  ..style.at(&quot;space&quot;, default: (:)),',
        '  sticky: true,',
        '  pad(left: style.at(&quot;indent&quot;, default: 0pt), {',
        '    set text(..style.at(&quot;text&quot;, default: (:)))',
        '    set align(style.at(&quot;align&quot;, default: start))',
        '    set block(width: 100%, ..style.at(&quot;block&quot;, default: (:)))',
        '    (style.at(&quot;draw&quot;, default: it => it))(it)',
        '  }),',
        ')'"/>
    </xsl:if>
  </xsl:variable>

  <xsl:variable name="numbered-levels" as="xs:boolean*"
                select="if (exists($topic-styles ! $theme('style-' || . || '-title-numbering')))
                        then $topic-styles ! boolean($theme('style-' || . || '-title-numbering'))
                        else ()"/>
  <xsl:variable name="has-mixed-numbering" select="count(distinct-values($numbered-levels)) gt 1" as="xs:boolean"/>

  <xsl:variable name="title-number" as="xs:string*">
    <xsl:if test="$has-mixed-numbering">
      <xsl:sequence select="
        '// Numbers of topics, only for the levels that have true.',
        '#let title-number(..numbers) = {',
        '  let number = topic-number(..numbers)',
        '  let levels = ' || t:array($numbered-levels ! string(.)),
        '  if number != none and levels.at(number.split(&quot;.&quot;).len() - 1, default: false) { number }',
        '}'"/>
    </xsl:if>
  </xsl:variable>

  <xsl:function name="t:title-rules" as="xs:string*">
    <xsl:sequence select="
      ('show heading: set text(font: title-font)',
       'show figure.caption: set text(font: title-font)')[exists($title-font)],
      (if ($has-mixed-numbering) then 'set heading(numbering: title-number)'
       else if ($numbered-levels[1]) then 'set heading(numbering: topic-number)'
       else ()),
      'show heading.where(outlined: true): it => styled-title(heading-style(it), it)'[$has-title-styles],
      ('section', 'example') ! t:block-rules('&lt;dita:' || . || '-title&gt;', t:style(. || '-title'), $body-size)
      "/>
  </xsl:function>

  <!-- Parameter that puts the label of a chapter before its title, if title-numbering is set. -->
  <xsl:function name="t:chapter-label" as="xs:string?">
    <xsl:param name="numbered" as="xs:string"/>
    <xsl:param name="unnumbered" as="xs:string"/>
    <xsl:param name="default" as="xs:string"/>
    <xsl:variable name="values" as="xs:string+">
      <xsl:for-each select="$chapter-kinds">
        <xsl:variable name="value" select="$theme('style-' || . || '-title-numbering')" as="item()?"/>
        <xsl:sequence select="if (empty($value)) then $default else if (boolean($value)) then $numbered else $unnumbered"/>
      </xsl:for-each>
    </xsl:variable>
    <xsl:choose>
      <xsl:when test="every $value in $values satisfies $value eq $default"/>
      <xsl:when test="count(distinct-values($values)) eq 1">
        <xsl:sequence select="'it => ' || $values[1]"/>
      </xsl:when>
      <xsl:otherwise>
        <xsl:sequence select="'it => '
          || t:dictionary(for-each-pair($chapter-kinds, $values, function($a, $b) { $a || ': ' || $b })) || '.at(it.kind)'"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:function>

  <!-- ===== Table of contents ===== -->

  <!-- Dictionary of the styles of entries, for the toc-entry function. -->
  <xsl:function name="t:toc-styles" as="xs:string*">
    <xsl:param name="prefix" as="xs:string"/>
    <xsl:variable name="levels" select="(1 to 6)[t:has-style($prefix || '-' || .)]" as="xs:integer*"/>
    <xsl:for-each select="$chapter-kinds[t:has-style($prefix || '-' || .)]">
      <xsl:sequence select="'  ' || . || ': ' || t:toc-style(t:style($prefix || '-' || .)) || ','"/>
    </xsl:for-each>
    <xsl:if test="exists($levels)">
      <xsl:sequence select="'  topics: ('"/>
      <xsl:sequence select="t:trim-styles((1 to 6) ! t:toc-style(t:style($prefix || '-' || .))) ! ('    ' || . || ',')"/>
      <xsl:sequence select="'  ),'"/>
    </xsl:if>
  </xsl:function>

  <xsl:function name="t:toc-style" as="xs:string">
    <xsl:param name="style" as="map(*)"/>
    <xsl:variable name="block" as="xs:string*"
                  select="t:spacing-arguments(if ($style ?space-before)
                                              then map:merge(($style, map{ 'space-after': '0pt' }))
                                              else $style),
                          'sticky: true'[$style ?keep-with-next = 'always']"/>
    <xsl:variable name="indent" as="map(*)?"
                  select="t:length-value($style ?start-indent) ! t:subtract(., $body-indent)"/>
    <xsl:sequence select="t:dictionary((
      t:text-arguments($style)[1] ! ('text: ' || t:dictionary(t:text-arguments($style))),
      $block[1] ! ('block: ' || t:dictionary($block)),
      $indent[not(t:is-zero(.))] ! ('indent: ' || t:format-length(.))
      ))"/>
  </xsl:function>

  <xsl:variable name="toc-styles" select="t:toc-styles('toc')" as="xs:string*"/>
  <xsl:variable name="layout-kinds" as="xs:string*"
                select="$chapter-kinds[$theme(. || '-layout') = 'MINITOC']
                                      [not($theme('style-' || . || '-toc') = false())]"/>
  <xsl:variable name="layout-styles" as="map(xs:string, xs:string*)"
                select="map:merge($layout-kinds ! map{ .: t:toc-styles(. || '-toc') })"/>
  <xsl:variable name="has-layout-styles" as="xs:boolean"
                select="exists($layout-kinds ! $layout-styles(.))"/>

  <xsl:variable name="toc-functions" as="xs:string*">
    <xsl:if test="exists($toc-styles) or $has-layout-styles">
      <xsl:sequence select="
        '// Set the style of an entry in a table of contents.',
        '#let toc-entry(styles, it) = {',
        '  let (kind, depth) = topic-fields(it.element)',
        '  let style = if kind == &quot;topic&quot; {',
        '    let topics = styles.at(&quot;topics&quot;, default: ((:),))',
        '    topics.at(calc.min(depth, topics.len()) - 1)',
        '  } else {',
        '    styles.at(kind, default: (:))',
        '  }',
        '  set text(..style.at(&quot;text&quot;, default: (:)))',
        '  set block(..style.at(&quot;block&quot;, default: (:)))',
        '  pad(left: style.at(&quot;indent&quot;, default: 0pt), it)',
        '}'"/>
    </xsl:if>
    <xsl:if test="exists($toc-styles)">
      <xsl:sequence select="'', '#let toc-styles = (', $toc-styles, ')'"/>
    </xsl:if>
  </xsl:variable>

  <xsl:function name="t:toc-rules" as="xs:string*">
    <xsl:variable name="title-style" as="xs:string"
                  select="t:title-style(t:without-zero-space-before(t:style('topic')), true())"/>
    <xsl:variable name="rules" as="xs:string*" select="
      'show outline.entry: toc-entry.with(toc-styles)'[exists($toc-styles)],
      ('show heading: styled-title.with(' || $title-style || ')')[$has-title-styles and $title-style ne '(:)']"/>
    <xsl:sequence select="
      t:set((), 'outline', (
        $theme ?style-toc-maximum-level ! ('depth: ' || .),
        'indent: 0pt'[exists($toc-styles) or $has-layout-styles]
      )),
      (if (exists($rules))
       then ('show outline: it => {',
             '  // Lists of topics in a chapter have no title, and their own style',
             '  if it.title == none { return it }',
             t:indent($rules),
             '  it',
             '}')
       else ())
      "/>
  </xsl:function>

  <xsl:variable name="chapter-introduction" as="xs:string*">
    <xsl:if test="exists($layout-kinds)">
      <xsl:variable name="depths" as="xs:integer*"
                    select="$layout-kinds ! min((($theme('style-' || . || '-toc-maximum-level') ! xs:integer(.), 5)[1] + 1, 6))"/>
      <xsl:if test="$has-layout-styles">
        <xsl:sequence select="'#let chapter-toc-styles = ('"/>
        <xsl:for-each select="$layout-kinds">
          <xsl:sequence select="'  ' || . || ': (', t:indent($layout-styles(.)), '  ),'"/>
        </xsl:for-each>
        <xsl:sequence select="')', ''"/>
      </xsl:if>
      <xsl:sequence select="
        '#let chapter-introduction(kind: &quot;chapter&quot;, body) = {',
        '  body',
        '  let depths = ' || t:dictionary(for-each-pair($layout-kinds, $depths, function($a, $b) { $a || ': ' || $b })),
        '  if kind in depths {',
        '    show outline.entry: toc-entry.with(chapter-toc-styles.at(kind))'[$has-layout-styles],
        '    block(above: 1em + leading, below: 1em + leading, topics-in-chapter(title: none, depth: depths.at(kind)))',
        '  }',
        '}'"/>
    </xsl:if>
  </xsl:variable>

  <!-- ===== Elements ===== -->

  <xsl:variable name="monospace" select="map{ 'font-family': 'monospace' }" as="map(*)"/>
  <xsl:variable name="italic" select="map{ 'font-style': 'italic' }" as="map(*)"/>
  <xsl:variable name="bold" select="map{ 'font-weight': 'bold' }" as="map(*)"/>
  <xsl:variable name="underline" select="map{ 'text-decoration': 'underline' }" as="map(*)"/>

  <!-- Elements that are code in the Typst document. -->
  <xsl:variable name="code-elements" as="xs:string+"
                select="'codeph', 'option', 'parmname', 'apiname', 'synph', 'kwd', 'oper', 'delim', 'sep', 'repsep',
                        'filepath', 'cmdname', 'msgnum', 'msgph', 'systemoutput', 'userinput', 'markupname', 'tt',
                        'xmlelement', 'xmlatt', 'textentity', 'parameterentity', 'numcharref', 'xmlnsname', 'xmlpi'"/>

  <!-- Other elements that have a label, with the look that they have without a theme. -->
  <xsl:variable name="inline-elements" as="map(xs:string, map(*))" select="map{
    'uicontrol': $bold,
    'wintitle': $bold,
    'shortcut': $underline,
    'varname': $italic,
    'var': $italic,
    'term': $italic,
    'cite': $italic,
    'u': $underline,
    'line-through': map{ 'text-decoration': 'line-through' },
    'overline': map{ 'text-decoration': 'overline' }
    }"/>

  <xsl:function name="t:code-element-rules" as="xs:string*">
    <xsl:param name="name" as="xs:string"/>
    <xsl:variable name="selector" select="'&lt;dita:' || $name || '&gt;'" as="xs:string"/>
    <xsl:variable name="style" select="t:style($name)" as="map(*)"/>
    <xsl:variable name="font" as="xs:string?"
                  select="t:font($style ?font-family)[not(t:is-generic-monospace($style ?font-family))]
                                                     [not(. = $code-font)]"/>
    <xsl:variable name="code-arguments" as="xs:string*"
                  select="$font ! ('font: ' || .),
                          t:font-size($style ?font-size, $code-parent-size) ! ('size: ' || .)"/>
    <xsl:sequence select="
      t:inline-rules($selector, map:remove($style, ('font-family', 'font-size'))),
      (if (exists($code-arguments))
       then 'show ' || $selector || ': it => { show raw: set text(' || string-join($code-arguments, ', ') || '); it }'
       else ())
      "/>
  </xsl:function>

  <!-- Typst makes code smaller than the text around it, 0.8em, so relative sizes must be larger. -->
  <xsl:variable name="code-parent-size" select="map{ 'em': 1.25 }" as="map(*)"/>

  <xsl:variable name="code-font" as="xs:string?"
                select="t:style('codeph') ?font-family[not(t:is-generic-monospace(.))] ! t:font(.)"/>
  <xsl:variable name="code-block-font" as="xs:string?"
                select="t:style('codeblock') ?font-family[not(t:is-generic-monospace(.))] ! t:font(.)"/>

  <xsl:function name="t:inline-element-rules" as="xs:string*">
    <xsl:for-each select="'uicontrol', 'wintitle', 'shortcut', 'varname', 'var', 'term', 'cite', 'u', 'line-through', 'overline'">
      <xsl:sequence select="t:inline-rules('&lt;dita:' || . || '&gt;', t:without-defaults(t:style(.), $inline-elements(.)))"/>
    </xsl:for-each>
    <xsl:sequence select="
      $code-elements ! t:code-element-rules(.),
      t:inline-rules('strong', t:without-defaults(t:style('b'), $bold)),
      t:inline-rules('emph', t:without-defaults(t:style('i'), $italic)),
      t:inline-rules('super', map:remove(t:style('sup'), 'font-size')),
      t:inline-rules('sub', map:remove(t:style('sub'), 'font-size'))
      "/>
  </xsl:function>

  <xsl:function name="t:code-block-rules" as="xs:string*">
    <xsl:for-each select="'codeblock', 'pre', 'screen', 'msgblock'">
      <xsl:variable name="style" select="t:style(.)" as="map(*)"/>
      <xsl:variable name="font" select="$style ?font-family[not(t:is-generic-monospace(.))]" as="item()?"/>
      <xsl:variable name="has-code-font" select="empty($font) or t:font($font) = ($code-block-font, $code-font)[1]"
                    as="xs:boolean"/>
      <xsl:sequence select="t:block-rules('&lt;dita:' || . || '&gt;',
                              if ($has-code-font) then map:remove($style, 'font-family') else $style,
                              $code-parent-size)"/>
    </xsl:for-each>
    <xsl:sequence select="t:inline-rules('&lt;dita:line-number&gt;',
                                         map:remove(t:style('codeblock.line-number'), 'font-size'))"/>
  </xsl:function>

  <xsl:function name="t:link-rules" as="xs:string*">
    <xsl:variable name="external" select="t:style('link-external')" as="map(*)"/>
    <xsl:variable name="link" select="t:style('link')" as="map(*)"/>
    <xsl:variable name="functions" select="t:text-functions($link)" as="xs:string*"/>
    <xsl:variable name="plain" as="map(*)"
                  select="map:remove($link, ('text-decoration', 'text-transform', 'font-variant'))"/>
    <xsl:sequence select="
      t:inline-rules('link', $plain),
      (: Links in the table of contents have a location :)
      ('show link: it => if type(it.dest) == location { it } else { ' || t:drawn($link, 'it') || ' }')[exists($functions)],
      t:inline-rules('ref', $link),
      ('show link: it => if type(it.dest) == str { ' || t:styled($external, 'it') || ' } else { it }')
        [map:size($external) gt 0],
      'show link: it => if type(it.dest) == str and it.body != [#it.dest] { [#it (#it.dest)] } else { it }'
        [$theme ?style-link-link-url = true()]
      "/>
  </xsl:function>

  <!-- Rules for the captions and the numbers of figures or tables. -->
  <xsl:function name="t:caption-rules" as="xs:string*">
    <xsl:param name="name" as="xs:string"/>
    <xsl:param name="kind" as="xs:string"/>
    <xsl:variable name="figure" select="'figure.where(kind: ' || $kind || ')'" as="xs:string"/>
    <xsl:variable name="caption" select="'figure.caption.where(kind: ' || $kind || ')'" as="xs:string"/>
    <xsl:variable name="position" select="$theme('style-' || $name || '-caption-position')" as="xs:string?"/>
    <xsl:variable name="number" select="$theme('style-' || $name || '-caption-number')" as="xs:string?"/>
    <xsl:sequence select="
      t:block-rules($caption, t:style($name || '-caption')),
      $position ! ('show ' || $figure || ': set figure.caption(position: '
                   || (if (. = ('before', 'top')) then 'top' else 'bottom') || ')'),
      (if ($number = 'chapter') then 'show ' || $figure || ': set figure(numbering: chapter-figure-number)'
       else if ($number = 'none') then 'show ' || $caption || ': it => it.body'
       else ())
      "/>
  </xsl:function>

  <!-- Rules for figures. A figure can contain other blocks, so its background and borders are not in a set rule. -->
  <xsl:function name="t:figure-rules" as="xs:string*">
    <xsl:variable name="figure" select="'figure.where(kind: image)'" as="xs:string"/>
    <xsl:variable name="style" select="t:style('fig')" as="map(*)"/>
    <xsl:variable name="box" select="t:box-arguments($style)[. ne 'stroke: none']" as="xs:string*"/>
    <xsl:sequence select="
      t:set($figure, 'text', t:text-arguments($style)),
      t:alignment($style) ! t:set($figure, 'align', .),
      t:set($figure, 'block', t:spacing-arguments($style)),
      (if (exists($box)) then 'show ' || $figure || ': it => ' || t:call('block', ('width: 100%', $box, 'it')) else ()),
      t:caption-rules('fig', 'image')
      "/>
  </xsl:function>

  <xsl:function name="t:table-rules" as="xs:string*">
    <xsl:variable name="figure" select="'figure.where(kind: table)'" as="xs:string"/>
    <xsl:variable name="style" select="t:style('table')" as="map(*)"/>
    <xsl:variable name="entry" select="t:style('table-entry')" as="map(*)"/>
    <xsl:sequence select="
      t:set('table', 'text', t:text-arguments($style)),
      t:leading($style) ! t:set('table', 'par', 'leading: ' || .),
      t:set($figure, 'block', t:spacing-arguments($style)),
      t:inset($entry) ! ('set table(inset: ' || . || ')'),
      t:set('table.cell', 'text', t:text-arguments($entry)),
      t:set('&lt;dita:table-header&gt;', 'text',
            t:text-arguments(t:without-defaults(t:style('table-header'), $bold))),
      t:caption-rules('table', 'table')
      "/>
  </xsl:function>

  <xsl:variable name="table-function" as="xs:string*">
    <xsl:variable name="arguments" as="xs:string*"
                  select="t:color(t:style('table-header') ?background-color) ! ('header-fill: ' || .),
                          t:stroke(t:style('table'))[not(starts-with(., '(top')) and . ne 'none'] ! ('border: ' || .)"/>
    <xsl:if test="exists($arguments)">
      <xsl:sequence select="'#let dita-table = ' || t:call('dita-table.with', $arguments)"/>
    </xsl:if>
  </xsl:variable>

  <!-- ===== Lists ===== -->

  <xsl:variable name="list-label" select="t:style('li-label')" as="map(*)"/>

  <xsl:function name="t:list-rules" as="xs:string*">
    <xsl:variable name="label-arguments" select="t:text-arguments($list-label)" as="xs:string*"/>
    <xsl:variable name="spacing" as="xs:string?"
                  select="(t:style('li') ! (.?space-before, .?space-after))[1] ! t:space(.)"/>
    <!-- Bullets and formats of the levels that the theme doesn't set are from base.typ. -->
    <xsl:variable name="bullets" as="xs:string+"
                  select="for-each-pair(1 to 4, ('•', '‣', '–', '•'),
                                        function($level, $default) { string(($theme('style-ul-ul-' || $level), $default)[1]) })"/>
    <xsl:variable name="formats" as="array(xs:string)+"
                  select="for-each-pair(1 to 4, ('1', 'a', 'i', '1'), function($level, $default) {
                            [ string($theme('style-ol-ol-before-' || $level)),
                              string(($theme('style-ol-ol-' || $level), $default)[1]),
                              replace(string(($theme('style-ol-ol-after-' || $level), '.')[1]), '\s+$', '') ]
                          })"/>
    <xsl:variable name="has-bullets" as="xs:boolean"
                  select="exists((1 to 4) ! $theme('style-ul-ul-' || .))"/>
    <xsl:variable name="has-formats" as="xs:boolean"
                  select="some $key in map:keys($theme) satisfies matches($key, '^style-ol-ol-')"/>
    <!-- In a pattern, a letter before or after the number would be another number. -->
    <xsl:variable name="is-pattern" as="xs:boolean"
                  select="every $format in $formats satisfies not(matches($format(1) || $format(3), '[1aAiI*]'))"/>
    <xsl:sequence select="$spacing ! ('set list(spacing: ' || . || ')', 'set enum(spacing: ' || . || ')')"/>
    <xsl:if test="$has-bullets or exists($label-arguments)">
      <xsl:sequence select="'set list(marker: ' || t:array($bullets ! ('[' || replace(., '([\[\]\\#*_`$&lt;>@=~\-+/])', '\\$1') || ']'))
                            || (if (exists($label-arguments))
                                then '.map(text.with(' || string-join($label-arguments, ', ') || '))' else '') || ')'"/>
    </xsl:if>
    <xsl:choose>
      <xsl:when test="$has-formats and $is-pattern and empty($label-arguments)">
        <xsl:sequence select="'set enum(numbering: ' || t:string(string-join($formats ! string-join(.?*))) || ')'"/>
      </xsl:when>
      <xsl:when test="$has-formats or exists($label-arguments)">
        <xsl:sequence select="
          'set enum(full: true, numbering: (..numbers) => {',
          '  let formats = ' || t:array($formats ! t:array(.?* ! t:string(.))),
          '  let (before, format, after) = formats.at(calc.rem(numbers.pos().len() - 1, 4))',
          '  ' || t:styled($list-label, 'before + numbering(format, numbers.pos().last()) + after'),
          '})'"/>
      </xsl:when>
    </xsl:choose>
  </xsl:function>

  <!-- ===== Notes ===== -->

  <xsl:variable name="note-types" as="xs:string+"
                select="'note', 'notice', 'tip', 'fastpath', 'restriction', 'important', 'remember', 'attention', 'caution',
                        'danger', 'warning', 'trouble', 'other'"/>

  <!-- Function that gets a note type, and returns a value. The result is empty if no type has one. -->
  <xsl:function name="t:by-note-type" as="xs:string?">
    <xsl:param name="values" as="map(xs:string, xs:string)"/>
    <xsl:param name="common" as="xs:string?"/>
    <xsl:param name="default" as="xs:string"/>
    <xsl:variable name="distinct" as="xs:string*"
                  select="$note-types[map:contains($values, .)][not($values(.) = $common)]"/>
    <xsl:sequence select="if (exists($distinct))
                          then 'type => ' || t:dictionary($distinct ! (. || ': ' || $values(.)))
                               || '.at(type, default: ' || ($common, $default)[1] || ')'
                          else $common ! ('type => ' || .)"/>
  </xsl:function>

  <xsl:function name="t:note-values" as="map(xs:string, xs:string)">
    <xsl:param name="suffix" as="xs:string"/>
    <xsl:param name="get" as="function(map(*)) as xs:string?"/>
    <xsl:map>
      <xsl:for-each select="$note-types">
        <xsl:variable name="value" select="$get(t:properties('style-note-' || . || $suffix))" as="xs:string?"/>
        <xsl:if test="exists($value)">
          <xsl:map-entry key="." select="$value"/>
        </xsl:if>
      </xsl:for-each>
    </xsl:map>
  </xsl:function>

  <xsl:variable name="note-function" as="xs:string*">
    <xsl:variable name="note" select="t:style('note')" as="map(*)"/>
    <xsl:variable name="get-color" select="function($style) { t:color($style ?color) }"/>
    <xsl:variable name="get-fill" select="function($style) { t:color($style ?background-color) }"/>
    <xsl:variable name="arguments" as="xs:string*" select="
      t:by-note-type(t:note-values('-label', $get-color), $get-color(t:style('note-label')), 'note-color(type)')
        ! ('color: ' || .),
      t:by-note-type(t:note-values('', $get-fill), $get-fill($note), 'none') ! ('fill: ' || .),
      t:by-note-type(t:note-values('', t:stroke#1), t:stroke($note), '(left: 2pt + note-color(type))')
        ! ('stroke: ' || .)"/>
    <xsl:if test="exists($arguments)">
      <xsl:sequence select="t:long-call('#let note = note.with', $arguments),
                            '#let hazard-statement = hazard-statement.with(note: note)'"/>
    </xsl:if>
  </xsl:variable>

  <xsl:function name="t:note-rules" as="xs:string*">
    <!-- The note function draws the background and the borders. -->
    <xsl:variable name="note" as="map(*)"
                  select="map:remove(t:style('note'),
                                     ('background-color', map:keys(t:style('note'))[starts-with(., 'border-')]))"/>
    <xsl:sequence select="
      t:block-rules('&lt;dita:note&gt;', $note),
      t:inline-rules('&lt;dita:note-label&gt;',
                     map:remove(t:without-defaults(t:style('note-label'), $bold), ('color', 'background-color'))),
      ('typeofhazard', 'consequence', 'howtoavoid') ! t:block-rules('&lt;dita:' || . || '&gt;', t:style(.))
      "/>
  </xsl:function>

  <!-- ===== Cover ===== -->

  <!-- Path of an image. The generator copies the images, and changes the references to relative paths. -->
  <xsl:function name="t:image-path" as="xs:string?">
    <xsl:param name="value" as="item()?"/>
    <xsl:sequence select="string($value)[. and . ne 'none'] ! replace(., '^url\([''&quot;]?(.*?)[''&quot;]?\)$', '$1')"/>
  </xsl:function>

  <xsl:variable name="title-page" as="xs:string*">
    <xsl:variable name="cover" select="t:style('cover')" as="map(*)"/>
    <xsl:variable name="title" select="t:style('cover-title')" as="map(*)"/>
    <xsl:variable name="subtitle" select="t:style('cover-titlealt')" as="map(*)"/>
    <xsl:variable name="content" select="$theme ?style-cover-title-content" as="array(*)?"/>
    <xsl:if test="map:size(map:merge(($cover, $title, $subtitle))) gt 0 or exists($content)">
      <xsl:variable name="image" select="t:image-path($cover ?background-image)" as="xs:string?"/>
      <xsl:variable name="image-arguments" as="xs:string*"
                    select="t:string($image),
                            t:length($cover ?background-size-width[. ne 'auto']) ! ('width: ' || .),
                            t:length($cover ?background-size-height[. ne 'auto']) ! ('height: ' || .)"/>
      <xsl:variable name="horizontal" select="string($cover ?background-position-horizontal)" as="xs:string"/>
      <xsl:variable name="vertical" select="string($cover ?background-position-vertical)" as="xs:string"/>
      <!-- Margins of the page, for a background that starts at the top left corner of the text area. -->
      <xsl:variable name="placement" as="xs:string*" select="
        (if ($vertical eq 'center') then 'horizon' else if ($vertical eq 'bottom') then 'bottom' else 'top')
        || ' + ' ||
        (if ($horizontal eq 'center') then 'center' else if ($horizontal eq 'right') then 'right' else 'left'),
        ('dx: ' || t:format-length($margins ?inside))[$horizontal = ('', 'left')],
        ('dy: ' || t:format-length($margins ?top))[$vertical = ('', 'top')]"/>
      <xsl:variable name="title-expression" as="xs:string"
                    select="if (exists($content)) then t:content($content, map{ 'title': 'title' }) else 'title'"/>
      <xsl:sequence select="
        '#let title-page(title: [], subtitle: none, authors: ()) = page(',
        t:indent((
          'header: none,',
          'footer: none,',
          'numbering: none,',
          ('margin: ' || t:page-margin(false()) || ',')[$has-indent],
          (if (exists($image))
           then 'background: ' || t:call('place', ($placement, t:call('image', $image-arguments))) || ','
           else ()),
          t:color($cover ?background-color) ! ('fill: ' || . || ','),
          '{',
          t:indent((
            'set text(font: title-font)'[exists($title-font)],
            t:set((), 'text', t:text-arguments($cover)),
            'set align(' || (t:alignment($title), t:alignment($cover), 'center')[1] || ')',
            'set text(hyphenate: false)',
            'v(' || (t:length($title ?space-before), '30%')[1] || ')',
            (if (exists(t:leading($title)))
             then ('{',
                   '  set par(leading: ' || t:styled-leading($title) || ')',
                   '  std.title(' || t:styled($title, $title-expression) || ')',
                   '}')
             else 'std.title(' || t:styled($title, $title-expression) || ')'),
            t:length($title ?space-after) ! ('v(' || . || ')'),
            'if subtitle != none {',
            t:length($subtitle ?space-before) ! ('  v(' || . || ')'),
            '  ' || t:styled(map:merge(($subtitle, map{ 'font-size': '16pt' })), 'subtitle'),
            '}',
            'if authors.len() > 0 {',
            '  v(2em)',
            '  text(size: 13pt, authors.join(&quot;, &quot;))',
            '}'
          )),
          '},'
        )),
        ')'
        "/>
    </xsl:if>
  </xsl:variable>

  <!-- Default title page with the font of titles, for a theme that has no styles for the cover. -->
  <xsl:variable name="styled-title-page" as="xs:string*" select="
    if (exists($title-page)) then $title-page
    else ('#let title-page = (..fields) => {',
          '  set text(font: title-font)',
          '  title-page(..fields)',
          '}')[exists($title-font)]"/>

  <!-- Leading in the size of the text that a style sets, for use outside of that text. -->
  <xsl:function name="t:styled-leading" as="xs:string">
    <xsl:param name="style" as="map(*)"/>
    <xsl:variable name="leading" select="t:parse-length(t:leading($style))" as="map(*)"/>
    <xsl:variable name="size" as="map(*)"
                  select="(t:length-value($style ?font-size)[empty(.('em')) and empty(.('%'))], map{ 'em': 1 })[1]"/>
    <xsl:sequence select="t:format-length(t:add(map:remove($leading, 'em'),
                                                t:scale($size, ($leading('em'), 0)[1])))"/>
  </xsl:function>

  <!-- ===== Variables ===== -->

  <!-- Colors and lists of fonts that the theme has in its own variables, such as brand-color-primary. -->
  <xsl:variable name="theme-variables" as="map(xs:string, xs:string)*">
    <xsl:for-each select="map:keys($theme)[not(matches(., $reserved-keys))][$theme(.) instance of xs:string]">
      <xsl:sort select="."/>
      <xsl:variable name="value" select="$theme(.)" as="xs:string"/>
      <xsl:variable name="code" as="xs:string?"
                    select="if (contains($value, ',') and not(contains($value, '('))) then t:font($value)
                            else if (matches($value, '^(#|rgb\(|cmyk\()') or map:contains($t:color-names, lower-case($value)))
                            then t:color($value)
                            else ()"/>
      <xsl:if test="matches($code, '^(\(|rgb|cmyk)') and matches(., '^[a-zA-Z][\w\-]*$')">
        <xsl:sequence select="map{ 'name': ., 'code': $code }"/>
      </xsl:if>
    </xsl:for-each>
  </xsl:variable>

  <!-- Keys that are theme configuration, and not variables. -->
  <xsl:variable name="reserved-keys" as="xs:string"
                select="'^(style|page|header|footer|cover|body|index|blank|force|chapter|part|appendix|table|extends)(-|$)'"/>

  <!-- Replace values that are the same as the value of a variable with its name. -->
  <xsl:function name="t:use-variables" as="xs:string*">
    <xsl:param name="code" as="xs:string*"/>
    <xsl:sequence select="$code ! fold-left($theme-variables, ., function($line, $variable) {
                            replace($line, $variable ?code, $variable ?name, 'q')
                          })"/>
  </xsl:function>

  <xsl:function name="t:variable-definitions" as="xs:string*">
    <xsl:param name="code" as="xs:string*"/>
    <xsl:variable name="names" select="distinct-values($code ! tokenize(., '[^\w\-]+'))" as="xs:string*"/>
    <xsl:sequence select="$theme-variables[.?name = $names] ! ('#let ' || .?name || ' = ' || .?code)"/>
  </xsl:function>

  <!-- ===== Template ===== -->

  <xsl:variable name="starts-on-odd-page" as="xs:boolean"
                select="$theme ?force-page-count = 'even' or $has-mirrored-margins"/>

  <xsl:variable name="template-arguments" as="xs:string*" select="
    'theme: theme',
    'title-page: title-page'[exists($styled-title-page)],
    t:chapter-label('[#it.label #it.title]', 'it.title', 'chapter-title(it)') ! ('chapter-title: ' || .),
    t:chapter-label('[#it.label ]', 'none', 'chapter-prefix(it)') ! ('chapter-prefix: ' || .),
    'chapter-start: &quot;odd&quot;'[$starts-on-odd-page],
    'separate-pages: true'[$theme ?force-page-count = 'even'],
    'restart-figures: true'[($theme ?style-fig-caption-number, $theme ?style-table-caption-number) = 'chapter'],
    $code-font ! ('code-font: ' || .),
    $code-block-font ! ('code-block-font: ' || .)
    "/>

  <xsl:variable name="other-functions" as="xs:string*" select="
    '#let menu-separator() = '[exists($theme ?style-menucascade-separator-content)]
      ! (. || t:content($theme ?style-menucascade-separator-content, map{})),
    '#let page-reference(..args) = none'[$theme ?style-link-link-page-number = false()],
    $theme ?index-column-count ! ('#let index-list = index-list.with(columns: ' || . || ')')
    "/>

  <xsl:variable name="theme-rules" as="xs:string*">
    <xsl:variable name="groups" as="array(xs:string*)*" select="
      [ t:page-rules() ], [ t:body-rules() ], [ t:title-rules() ], [ t:toc-rules() ],
      [ t:block-rules('&lt;dita:shortdesc&gt;', t:style('shortdesc')) ],
      [ t:list-rules() ],
      [ (('dl', 'parml') ! t:block-rules('&lt;dita:' || . || '&gt;', t:style(.)),
        t:block-rules('quote.where(block: true)', t:style('lq')),
        t:set('footnote.entry', 'text', t:text-arguments(t:style('fn')))) ],
      [ t:note-rules() ], [ t:code-block-rules() ], [ (t:figure-rules(), t:table-rules()) ],
      [ t:inline-element-rules() ], [ t:link-rules() ]"/>
    <xsl:for-each select="$groups[exists(.(1))]">
      <xsl:sequence select=".(1), ''"/>
    </xsl:for-each>
  </xsl:variable>

  <xsl:variable name="definitions" as="xs:string*" select="t:use-variables((
    '// Space between lines of text.',
    '#let leading = ' || ($leading, '0.65em')[1],
    (if ($has-indent)
     then ('// Distance of the text from the left page margin. Titles start at the margin.',
           '#let body-indent = ' || t:format-length($body-indent))
     else ()),
    $title-font ! ('// Font of titles, captions, and the title page, if they have no font of their own.',
                   '#let title-font = ' || .),
    t:section($indented[some $line in $theme-rules satisfies contains($line, 'indented.with(')]),
    t:section($margin-block[some $line in $theme-rules satisfies contains($line, 'margin-block(')]),
    t:section($title-number),
    t:section($title-styles),
    t:section($toc-functions),
    '',
    '#let theme(body) = {',
    t:indent($theme-rules),
    '  body',
    '}',
    t:section($styled-title-page),
    t:section($chapter-introduction),
    t:section($note-function),
    t:section($table-function),
    t:section($other-functions),
    '',
    t:long-call('#let document-template = document-template.with', $template-arguments)
    ))"/>

  <xsl:variable name="lines" as="xs:string*" select="
    '// Generated from a theme file by the com.elovirta.pdf plug-in.',
    '#import &quot;base.typ&quot;: *',
    t:section(t:variable-definitions($definitions)),
    '',
    $definitions
    "/>

</xsl:stylesheet>
