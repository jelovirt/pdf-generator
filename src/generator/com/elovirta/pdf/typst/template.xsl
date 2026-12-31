<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:map="http://www.w3.org/2005/xpath-functions/map"
                xmlns:array="http://www.w3.org/2005/xpath-functions/array"
                xmlns:t="http://com.elovirta.pdf/typst"
                exclude-result-prefixes="xs map array"
                expand-text="yes">

  <!--
    Generates a template for the com.elovirta.typst plug-in.

    The template extends base.typ, which the plug-in puts in the same directory, and has only the rules for values that
    the theme sets. The stylesheet generates a syntax tree of the template, and ast2typ.xsl converts it to Typst code.
  -->

  <xsl:import href="../common/properties.xsl"/>
  <xsl:import href="values.xsl"/>
  <xsl:import href="functions.xsl"/>
  <xsl:import href="ast2typ.xsl"/>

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
    <xsl:apply-templates select="$document" mode="typst"/>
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
  <xsl:function name="t:content" as="element()">
    <xsl:param name="content" as="array(*)"/>
    <xsl:param name="fields" as="map(xs:string, xs:string)"/>
    <xsl:variable name="terms" as="element()*">
      <xsl:for-each select="$content?*">
        <xsl:choose>
          <xsl:when test=".?kind eq 'text'">
            <xsl:sequence select="t:string(.?value)"/>
          </xsl:when>
          <xsl:when test=".?kind eq 'field' and map:contains($fields, .?value)">
            <xsl:sequence select="t:variable($fields(.?value))"/>
          </xsl:when>
          <xsl:otherwise>
            <xsl:message>Content {.?kind} '{.?value}' is not supported</xsl:message>
          </xsl:otherwise>
        </xsl:choose>
      </xsl:for-each>
    </xsl:variable>
    <xsl:sequence select="(t:add-values($terms), $t:none)[1]"/>
  </xsl:function>

  <!-- Names of the fields in a theme, and the variables in a header or a footer that have the values. -->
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
  <xsl:variable name="title-font" select="$body ?font-family ! t:font('sans-serif')" as="element()?"/>
  <xsl:variable name="body-size" as="map(*)"
                select="(t:parse-length($body ?font-size)[empty(.('em')) and empty(.('%'))], map{ 'pt': 11 })[1]"/>
  <!-- Distance of the body text from the page margin. Titles are not indented. -->
  <xsl:variable name="body-indent" select="(t:length-value($body ?start-indent), $t:zero)[1]" as="map(*)"/>
  <xsl:variable name="has-indent" select="not(t:is-zero($body-indent))" as="xs:boolean"/>

  <!-- ===== Syntax tree ===== -->

  <!-- Call of a function. -->
  <xsl:function name="t:call" as="element()">
    <xsl:param name="name" as="xs:string"/>
    <xsl:param name="arguments" as="element()*"/>
    <xsl:element name="t:{$name}">
      <xsl:sequence select="$arguments"/>
    </xsl:element>
  </xsl:function>

  <!-- Method of a function, such as text.with(fill: red). -->
  <xsl:function name="t:call-method" as="element()">
    <xsl:param name="name" as="xs:string"/>
    <xsl:param name="method" as="xs:string"/>
    <xsl:param name="arguments" as="element()*"/>
    <xsl:element name="t:{$name}">
      <xsl:attribute name="method" select="$method"/>
      <xsl:sequence select="$arguments"/>
    </xsl:element>
  </xsl:function>

  <xsl:function name="t:let" as="element(t:let)">
    <xsl:param name="name" as="xs:string"/>
    <xsl:param name="value" as="element()"/>
    <t:let name="{$name}">
      <xsl:sequence select="$value"/>
    </t:let>
  </xsl:function>

  <!-- Function that has one parameter. -->
  <xsl:function name="t:function" as="element(t:function)">
    <xsl:param name="param" as="xs:string"/>
    <xsl:param name="value" as="element()"/>
    <t:function>
      <t:params>
        <t:param name="{$param}"/>
      </t:params>
      <xsl:sequence select="$value"/>
    </t:function>
  </xsl:function>

  <!-- Set rule, if it has arguments. -->
  <xsl:function name="t:set" as="element(t:set)?">
    <xsl:param name="element" as="xs:string"/>
    <xsl:param name="arguments" as="element()*"/>
    <xsl:if test="exists($arguments)">
      <t:set>
        <xsl:sequence select="t:call($element, $arguments)"/>
      </t:set>
    </xsl:if>
  </xsl:function>

  <!-- Show rule, if it has a transformation. -->
  <xsl:function name="t:show" as="element(t:show)?">
    <xsl:param name="selector" as="element()"/>
    <xsl:param name="transformation" as="element()?"/>
    <xsl:if test="exists($transformation)">
      <t:show>
        <t:selector>
          <xsl:sequence select="$selector"/>
        </t:selector>
        <xsl:sequence select="$transformation"/>
      </t:show>
    </xsl:if>
  </xsl:function>

  <!-- Label of a DITA element, for a selector. -->
  <xsl:function name="t:label" as="element(t:label)">
    <xsl:param name="name" as="xs:string"/>
    <t:label name="dita:{$name}"/>
  </xsl:function>

  <!-- Apply text properties to an expression. -->
  <xsl:function name="t:styled" as="element()">
    <xsl:param name="style" as="map(*)"/>
    <xsl:param name="expression" as="element()"/>
    <xsl:variable name="arguments" select="t:text-arguments($style)" as="element(t:arg)*"/>
    <xsl:sequence select="t:drawn($style, if (exists($arguments)) then t:call('text', ($arguments, $expression))
                                          else $expression)"/>
  </xsl:function>

  <!-- Apply the functions that change text, such as underline, to an expression. -->
  <xsl:function name="t:drawn" as="element()">
    <xsl:param name="style" as="map(*)"/>
    <xsl:param name="expression" as="element()"/>
    <xsl:sequence select="fold-left(t:text-functions($style), $expression, function($a, $b) { t:call($b, $a) })"/>
  </xsl:function>

  <!-- ===== Rules for elements ===== -->

  <!-- Rules for text in a line. -->
  <xsl:function name="t:inline-rules" as="element(t:show)*">
    <xsl:param name="selector" as="element()"/>
    <xsl:param name="style" as="map(*)"/>
    <xsl:sequence select="
      t:show($selector, t:set('text', t:text-arguments($style))),
      t:text-functions($style) ! t:show($selector, t:variable(.)),
      t:color($style ?background-color)
        ! t:show($selector, t:call-method('highlight', 'with', t:arg('fill', .)))
      "/>
  </xsl:function>

  <!-- Rules for blocks. For $parent-size, see t:font-size. -->
  <xsl:function name="t:block-rules" as="element(t:show)*">
    <xsl:param name="selector" as="element()"/>
    <xsl:param name="style" as="map(*)"/>
    <xsl:param name="parent-size" as="map(*)?"/>
    <xsl:sequence select="
      t:show($selector, t:set('text', t:text-arguments($style, $parent-size))),
      t:text-functions($style) ! t:show($selector, t:variable(.)),
      t:show($selector, t:set('par', t:leading-argument($style))),
      t:show($selector, t:set('align', t:alignment($style))),
      $style ?text-align[. = 'justify'] ! t:show($selector, t:set('par', t:arg('justify', t:literal(true())))),
      t:show($selector, t:set('block', t:block-arguments($style))),
      t:show($selector, t:indentation($style)[1] ! t:call-method('indented', 'with', t:indentation($style)))
      "/>
  </xsl:function>

  <xsl:function name="t:block-rules" as="element(t:show)*">
    <xsl:param name="selector" as="element()"/>
    <xsl:param name="style" as="map(*)"/>
    <xsl:sequence select="t:block-rules($selector, $style, ())"/>
  </xsl:function>

  <xsl:function name="t:leading-argument" as="element(t:arg)?">
    <xsl:param name="style" as="map(*)"/>
    <xsl:sequence select="t:leading($style) ! t:arg('leading', t:to-length(.))"/>
  </xsl:function>

  <!--
    Arguments of the pad function for the indentation of a block. In XSL-FO, the indentation is the distance to the
    content, and padding is outside of it. An absolute start-indent includes the indentation of the body text.
  -->
  <xsl:function name="t:indentation" as="element(t:arg)*">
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
          <xsl:sequence select="t:arg($t:sides(.), t:to-length($pad))"/>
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

  <xsl:function name="t:page-size" as="element(t:arg)*">
    <xsl:variable name="width" select="t:length($theme ?page-width)" as="element(t:length)?"/>
    <xsl:variable name="height" select="t:length($theme ?page-height)" as="element(t:length)?"/>
    <xsl:variable name="portrait" select="$paper-names($width || ' ' || $height)" as="xs:string?"/>
    <xsl:variable name="landscape" select="$paper-names($height || ' ' || $width)" as="xs:string?"/>
    <xsl:sequence select="if (exists($portrait)) then t:arg('paper', t:string($portrait))
                          else if (exists($landscape))
                          then (t:arg('paper', t:string($landscape)), t:arg('flipped', t:literal(true())))
                          else (t:arg('width', $width), t:arg('height', $height))"/>
  </xsl:function>

  <xsl:function name="t:page-margin" as="element()">
    <xsl:param name="with-indent" as="xs:boolean"/>
    <xsl:variable name="m" select="map:for-each($margins, function($side, $margin) {
                                     map{ $side: t:to-length($margin) }
                                   }) => map:merge()" as="map(xs:string, element(t:length))"/>
    <xsl:variable name="left" as="element()"
                  select="if ($with-indent)
                          then t:add-values(($m ?inside[not(t:is-zero($margins ?inside))], t:variable('body-indent')))
                          else $m ?inside"/>
    <xsl:sequence select="if ($has-mirrored-margins)
                          then t:dictionary(('top', 'bottom', 'inside', 'outside') ! t:arg(., $m(.)))
                          else if (every $margin in $m?* satisfies deep-equal($margin, $left))
                          then $left
                          else t:dictionary((t:arg('top', $m ?top), t:arg('bottom', $m ?bottom),
                                             t:arg('left', $left), t:arg('right', $m ?outside)))"/>
  </xsl:function>

  <!-- Properties that need the exact position of a header or a footer in the page margin. -->
  <xsl:variable name="position-properties" as="xs:string+"
                select="'start-indent', 'end-indent', 'padding-before', 'padding-after', 'padding-start', 'padding-end',
                        'padding', 'display-align'"/>

  <!-- Header or footer of odd or even pages. -->
  <xsl:function name="t:running-content" as="element()">
    <xsl:param name="area" as="xs:string"/>
    <xsl:param name="side" as="xs:string"/>
    <xsl:variable name="style" select="t:properties($area || '-' || $side)" as="map(*)"/>
    <xsl:variable name="content" select="$theme($area || '-' || $side || '-content')" as="array(*)?"/>
    <xsl:variable name="expression" as="element()"
                  select="if (exists($content)) then t:content($content, $running-fields)
                          else t:variable(if ($area eq 'header') then 'fields.title' else 'fields.folio')"/>
    <xsl:variable name="text" select="t:styled($style, $expression)" as="element()"/>
    <xsl:variable name="horizontal" as="element(t:variable)"
                  select="(t:alignment($style), t:variable(if ($area eq 'header') then 'end' else 'center'))[1]"/>
    <xsl:variable name="has-box" as="xs:boolean"
                  select="exists((t:stroke($style)[not(t:is-none(.))], t:color($style ?background-color)))"/>
    <xsl:choose>
      <xsl:when test="$position-properties = map:keys($style) or $has-box">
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
        <t:margin-block>
          <xsl:sequence select="
            t:add-values((t:variable($vertical), $horizontal)),
            t:length-value($style ?start-indent) ! t:arg('left', t:to-length(t:subtract(., $left-margin))),
            t:length-value($style ?end-indent) ! t:arg('right', t:to-length(t:subtract(., $right-margin)))"/>
          <xsl:choose>
            <xsl:when test="$has-box">
              <t:block>
                <xsl:sequence select="t:arg('width', t:length('100%')),
                                      t:box-arguments(t:with-descender($style)),
                                      t:call('align', ($horizontal, $text))"/>
              </t:block>
            </xsl:when>
            <xsl:otherwise>
              <xsl:for-each select="'before', 'after'">
                <xsl:variable name="padding" select="t:padding($style, .)" as="map(*)?"/>
                <xsl:sequence select="t:arg($t:sides(.), $padding[not(t:is-zero(.))] ! t:to-length(.))"/>
              </xsl:for-each>
              <xsl:sequence select="$text"/>
            </xsl:otherwise>
          </xsl:choose>
        </t:margin-block>
      </xsl:when>
      <xsl:otherwise>
        <xsl:sequence select="t:call('align', ($horizontal, $text))"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:function>

  <!-- Arguments of the page function for a header or a footer. -->
  <xsl:function name="t:running-area" as="element(t:arg)*">
    <xsl:param name="area" as="xs:string"/>
    <xsl:if test="some $key in map:keys($theme) satisfies matches($key, '^' || $area || '-(odd|even)-')">
      <xsl:variable name="odd" select="t:running-content($area, 'odd')" as="element()"/>
      <xsl:variable name="even" select="if ($is-two-sided) then t:running-content($area, 'even') else $odd"
                    as="element()"/>
      <xsl:if test="($odd, $even)/self::t:margin-block">
        <xsl:sequence select="t:arg(if ($area eq 'header') then 'header-ascent' else 'footer-descent', t:length('0pt'))"/>
      </xsl:if>
      <t:arg name="{$area}">
        <t:context>
          <t:code-block>
            <xsl:if test="($odd, $even)/descendant-or-self::t:variable[starts-with(@name, 'fields.')]">
              <t:let name="fields">
                <t:running-fields/>
              </t:let>
            </xsl:if>
            <xsl:choose>
              <xsl:when test="deep-equal($odd, $even)">
                <xsl:sequence select="$odd"/>
              </xsl:when>
              <xsl:otherwise>
                <t:if test="calc.odd(counter(page).get().first())">
                  <t:then>
                    <xsl:sequence select="$odd"/>
                  </t:then>
                  <t:else>
                    <xsl:sequence select="$even"/>
                  </t:else>
                </t:if>
              </xsl:otherwise>
            </xsl:choose>
          </t:code-block>
        </t:context>
      </t:arg>
    </xsl:if>
  </xsl:function>

  <xsl:function name="t:page-rules" as="element(t:set)*">
    <xsl:if test="$is-two-sided and $has-indent and not(deep-equal($margins ?inside, $margins ?outside))">
      <xsl:message>Mirrored page margins are not supported when the body text has a start-indent</xsl:message>
    </xsl:if>
    <xsl:variable name="arguments" as="element(t:arg)*"
                  select="t:page-size(),
                          t:arg('margin', t:page-margin($has-indent))[$has-margins],
                          $theme ?body-column-count ! t:arg('columns', t:literal(.)),
                          t:running-area('header'),
                          t:running-area('footer')"/>
    <xsl:if test="exists($arguments)">
      <t:set>
        <t:page break="true">
          <xsl:sequence select="$arguments"/>
        </t:page>
      </t:set>
    </xsl:if>
    <xsl:sequence select="t:set('columns', t:arg('gutter', t:length($theme ?column-gap)))"/>
  </xsl:function>

  <!-- ===== Body text ===== -->

  <xsl:variable name="leading" select="t:leading($body)" as="map(*)?"/>

  <xsl:function name="t:body-rules" as="element(t:set)*">
    <!-- Paragraphs have the same space before and after. -->
    <xsl:variable name="spaces" as="map(*)*"
                  select="($body ?space-after, $body ?space-before) ! t:length-value(.)"/>
    <xsl:variable name="spacing" select="($spaces[not(t:is-zero(.))], $spaces)[1]" as="map(*)?"/>
    <xsl:variable name="text-align" select="string($body ?text-align)" as="xs:string"/>
    <xsl:variable name="first-line" as="map(*)?"
                  select="t:length-value($body ?text-indent)[not(t:is-zero(.))]"/>
    <xsl:sequence select="
      t:set('text', t:text-arguments($body)),
      t:set('par', (
        t:arg('leading', t:variable('leading'))[exists($leading)],
        t:arg('spacing', $spacing ! t:space(t:format-length(.))),
        t:arg('justify', $text-align[.] ! t:literal(. eq 'justify')),
        t:arg('first-line-indent',
              $first-line ! t:dictionary((t:arg('amount', t:to-length(.)), t:arg('all', t:literal(true())))))
      )),
      t:set('align', t:alignment($body)[@name = ('center', 'end', 'right')])
      "/>
  </xsl:function>

  <!-- ===== Titles ===== -->

  <xsl:variable name="topic-styles" as="xs:string+"
                select="(1 to 6) ! string-join((1 to .) ! 'topic', '-')"/>
  <xsl:variable name="chapter-kinds" select="'part', 'chapter', 'appendix'" as="xs:string+"/>
  <xsl:variable name="has-title-styles" as="xs:boolean"
                select="$has-indent or t:has-style(($topic-styles, $chapter-kinds, 'index'))"/>

  <!-- Entry of heading-styles: arguments for text, for the space around the title, and for the block. -->
  <xsl:function name="t:title-style" as="element(t:dictionary)">
    <xsl:param name="style" as="map(*)"/>
    <xsl:param name="is-outdented" as="xs:boolean"/>
    <xsl:variable name="indent" as="map(*)?"
                  select="(t:length-value($style ?start-indent), $t:zero[$is-outdented])[1]"/>
    <xsl:variable name="pad" select="$indent ! t:subtract(., $body-indent)" as="map(*)?"/>
    <xsl:variable name="box" as="element(t:arg)*"
                  select="t:box-arguments(t:with-descender(t:without-zero-padding($style)))[not(@name = 'stroke' and t:is-none(*))]"/>
    <xsl:sequence select="t:dictionary((
      t:group-arguments('text', t:text-arguments($style, $body-size)),
      t:text-functions($style)[1] ! t:arg('draw', t:function('it', t:drawn($style, t:variable('it')))),
      t:arg('align', t:alignment($style)),
      t:group-arguments('space', t:spacing-arguments($style)),
      t:group-arguments('block', $box),
      t:arg('indent', $pad[not(t:is-zero(.))] ! t:to-length(.))
      ))"/>
  </xsl:function>

  <!-- Dictionary of arguments as a named argument, if there are any. -->
  <xsl:function name="t:group-arguments" as="element(t:arg)?">
    <xsl:param name="name" as="xs:string"/>
    <xsl:param name="arguments" as="element(t:arg)*"/>
    <xsl:sequence select="t:arg($name, t:dictionary($arguments)[*])"/>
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

  <!-- Array of styles by level, without the empty styles at the end. -->
  <xsl:function name="t:level-styles" as="element(t:array)">
    <xsl:param name="styles" as="element(t:dictionary)*"/>
    <t:array break="true">
      <xsl:sequence select="$styles[position() le max((0, index-of($styles ! exists(*), true())))]"/>
    </t:array>
  </xsl:function>

  <xsl:variable name="title-styles" as="element(t:group)*">
    <xsl:if test="$has-title-styles">
      <t:group>
        <t:comment>Styles of titles. The styles of topics are by depth in the chapter.</t:comment>
        <t:let name="heading-styles">
          <t:dictionary break="true">
            <xsl:for-each select="$chapter-kinds, 'index'">
              <xsl:sequence select="t:arg(., t:title-style(map:merge((t:style(.), t:style('topic'))), true())[*])"/>
            </xsl:for-each>
            <xsl:variable name="topics" as="element(t:dictionary)+">
              <xsl:for-each select="$topic-styles">
                <!-- Titles at the first level often have no space before them, because they start a page in a map without
                     chapters. Topics in a chapter don't. In the PDF plug-in, titles have the indentation of the text from
                     the fourth level. -->
                <xsl:sequence select="t:title-style(if (position() eq 1)
                                                    then t:without-zero-space-before(t:style(.))
                                                    else t:style(.),
                                                    position() le 3)"/>
              </xsl:for-each>
            </xsl:variable>
            <xsl:sequence select="t:arg('topics', t:level-styles($topics))"/>
          </t:dictionary>
        </t:let>
      </t:group>
      <xsl:sequence select="$title-functions"/>
    </xsl:if>
  </xsl:variable>

  <xsl:variable name="numbered-levels" as="xs:boolean*"
                select="if (exists($topic-styles ! $theme('style-' || . || '-title-numbering')))
                        then $topic-styles ! boolean($theme('style-' || . || '-title-numbering'))
                        else ()"/>
  <xsl:variable name="has-mixed-numbering" select="count(distinct-values($numbered-levels)) gt 1" as="xs:boolean"/>

  <xsl:variable name="title-number" as="element(t:group)?">
    <xsl:if test="$has-mixed-numbering">
      <t:group>
        <t:comment>Numbers of topics, only for the levels that have true.</t:comment>
        <t:let name="title-number">
          <t:params>
            <t:param name="numbers" spread="true"/>
          </t:params>
          <t:code-block>
            <t:verbatim>let number = topic-number(..numbers)</t:verbatim>
            <t:let name="levels">
              <t:array>
                <xsl:sequence select="$numbered-levels ! t:literal(.)"/>
              </t:array>
            </t:let>
            <t:verbatim>if number != none and levels.at(number.split(".").len() - 1, default: false) {{ number }}</t:verbatim>
          </t:code-block>
        </t:let>
      </t:group>
    </xsl:if>
  </xsl:variable>

  <xsl:function name="t:title-rules" as="element()*">
    <xsl:sequence select="
      if (exists($title-font))
      then ('heading', 'caption') ! t:show(t:call(., ()), t:set('text', t:arg('font', t:variable('title-font'))))
      else (),
      t:set('heading', t:arg('numbering', if ($has-mixed-numbering) then t:variable('title-number')
                                          else if ($numbered-levels[1]) then t:variable('topic-number')
                                          else ()))"/>
    <xsl:if test="$has-title-styles">
      <t:show>
        <t:selector>
          <t:heading method="where">
            <t:arg name="outlined">
              <t:literal>true</t:literal>
            </t:arg>
          </t:heading>
        </t:selector>
        <xsl:sequence select="t:function('it', t:call('styled-title', (t:call('heading-style', t:variable('it')),
                                                                       t:variable('it'))))"/>
      </t:show>
    </xsl:if>
    <xsl:sequence select="
      ('section', 'example') ! t:block-rules(t:label(. || '-title'), t:style(. || '-title'), $body-size)"/>
  </xsl:function>

  <!-- Dictionary with a value for each kind of chapter, and the value for the kind of the variable "it". -->
  <xsl:function name="t:by-chapter-kind" as="element(t:method)">
    <xsl:param name="values" as="element()+"/>
    <t:method name="at">
      <xsl:sequence select="t:dictionary(for-each-pair($chapter-kinds, $values, t:arg#2)), t:variable('it.kind')"/>
    </t:method>
  </xsl:function>

  <!-- Function that puts the label of a chapter before its title, if title-numbering is set. -->
  <xsl:function name="t:chapter-label" as="element(t:function)?">
    <xsl:param name="numbered" as="element()"/>
    <xsl:param name="unnumbered" as="element()"/>
    <xsl:param name="default" as="element()"/>
    <xsl:variable name="numbering" select="$chapter-kinds ! $theme('style-' || . || '-title-numbering')" as="item()*"/>
    <xsl:variable name="values" as="element()+">
      <xsl:for-each select="$chapter-kinds">
        <xsl:variable name="value" select="$theme('style-' || . || '-title-numbering')" as="item()?"/>
        <xsl:sequence select="if (empty($value)) then $default else if (boolean($value)) then $numbered else $unnumbered"/>
      </xsl:for-each>
    </xsl:variable>
    <xsl:if test="exists($numbering)">
      <xsl:sequence select="t:function('it', if (every $value in $values satisfies deep-equal($value, $values[1]))
                                             then $values[1]
                                             else t:by-chapter-kind($values))"/>
    </xsl:if>
  </xsl:function>

  <!-- ===== Table of contents ===== -->

  <!-- Dictionary of the styles of entries, for the toc-entry function. -->
  <xsl:function name="t:toc-styles" as="element(t:dictionary)">
    <xsl:param name="prefix" as="xs:string"/>
    <xsl:variable name="topics" as="element(t:array)"
                  select="t:level-styles((1 to 6) ! t:toc-style(t:style($prefix || '-' || .)))"/>
    <t:dictionary break="true">
      <xsl:for-each select="$chapter-kinds[t:has-style($prefix || '-' || .)]">
        <xsl:sequence select="t:arg(., t:toc-style(t:style($prefix || '-' || .)))"/>
      </xsl:for-each>
      <xsl:sequence select="t:arg('topics', $topics[*])"/>
    </t:dictionary>
  </xsl:function>

  <xsl:function name="t:toc-style" as="element(t:dictionary)">
    <xsl:param name="style" as="map(*)"/>
    <xsl:variable name="block" as="element(t:arg)*"
                  select="t:spacing-arguments(if ($style ?space-before)
                                              then map:merge(($style, map{ 'space-after': '0pt' }))
                                              else $style),
                          $style ?keep-with-next[. = 'always'] ! t:arg('sticky', t:literal(true()))"/>
    <xsl:variable name="indent" as="map(*)?"
                  select="t:length-value($style ?start-indent) ! t:subtract(., $body-indent)"/>
    <xsl:sequence select="t:dictionary((
      t:group-arguments('text', t:text-arguments($style)),
      t:group-arguments('block', $block),
      t:arg('indent', $indent[not(t:is-zero(.))] ! t:to-length(.))
      ))"/>
  </xsl:function>

  <xsl:variable name="toc-styles" select="t:toc-styles('toc')[*]" as="element(t:dictionary)?"/>
  <xsl:variable name="layout-kinds" as="xs:string*"
                select="$chapter-kinds[$theme(. || '-layout') = 'MINITOC']
                                      [not($theme('style-' || . || '-toc') = false())]"/>
  <xsl:variable name="layout-styles" as="element(t:arg)*"
                select="$layout-kinds ! t:arg(., t:toc-styles(. || '-toc'))"/>
  <xsl:variable name="has-layout-styles" select="exists($layout-styles/t:dictionary/*)" as="xs:boolean"/>

  <xsl:variable name="toc-functions" as="element(t:group)*">
    <xsl:if test="exists($toc-styles) or $has-layout-styles">
      <xsl:sequence select="$toc-entry-function"/>
    </xsl:if>
    <xsl:if test="exists($toc-styles)">
      <t:group>
        <xsl:sequence select="t:let('toc-styles', $toc-styles)"/>
      </t:group>
    </xsl:if>
  </xsl:variable>

  <xsl:function name="t:toc-rules" as="element()*">
    <xsl:variable name="title-style" as="element(t:dictionary)"
                  select="t:title-style(t:without-zero-space-before(t:style('topic')), true())"/>
    <xsl:variable name="rules" as="element(t:show)*" select="
      t:show(t:call('outline.entry', ()),
             $toc-styles[1] ! t:call-method('toc-entry', 'with', t:variable('toc-styles'))),
      t:show(t:call('heading', ()),
             $title-style[*][$has-title-styles] ! t:call-method('styled-title', 'with', .))"/>
    <xsl:sequence select="
      t:set('outline', (
        $theme ?style-toc-maximum-level ! t:arg('depth', t:literal(.)),
        t:arg('indent', t:length('0pt'))[exists($toc-styles) or $has-layout-styles]
      ))"/>
    <xsl:if test="exists($rules)">
      <xsl:variable name="body" as="element(t:code-block)">
        <t:code-block>
          <t:comment>Lists of topics in a chapter have no title, and their own style</t:comment>
          <t:verbatim>if it.title == none {{ return it }}</t:verbatim>
          <xsl:sequence select="$rules, t:variable('it')"/>
        </t:code-block>
      </xsl:variable>
      <xsl:sequence select="t:show(t:call('outline', ()), t:function('it', $body))"/>
    </xsl:if>
  </xsl:function>

  <xsl:variable name="chapter-introduction" as="element(t:group)*">
    <xsl:if test="$has-layout-styles">
      <t:group>
        <t:let name="chapter-toc-styles">
          <t:dictionary break="true">
            <xsl:sequence select="$layout-styles"/>
          </t:dictionary>
        </t:let>
      </t:group>
    </xsl:if>
    <xsl:if test="exists($layout-kinds)">
      <t:group>
        <t:let name="chapter-introduction">
          <t:params>
            <t:param name="kind">
              <t:string>chapter</t:string>
            </t:param>
            <t:param name="body"/>
          </t:params>
          <t:code-block>
            <t:variable name="body"/>
            <t:let name="depths">
              <t:dictionary>
                <xsl:for-each select="$layout-kinds">
                  <xsl:variable name="maximum" select="($theme('style-' || . || '-toc-maximum-level') ! xs:integer(.), 5)[1]"
                                as="xs:integer"/>
                  <xsl:sequence select="t:arg(., t:literal(min(($maximum + 1, 6))))"/>
                </xsl:for-each>
              </t:dictionary>
            </t:let>
            <t:if test="kind in depths">
              <t:then>
                <xsl:if test="$has-layout-styles">
                  <t:verbatim>show outline.entry: toc-entry.with(chapter-toc-styles.at(kind))</t:verbatim>
                </xsl:if>
                <t:verbatim>block(above: 1em + leading, below: 1em + leading, topics-in-chapter(title: none, depth: depths.at(kind)))</t:verbatim>
              </t:then>
            </t:if>
          </t:code-block>
        </t:let>
      </t:group>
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

  <xsl:function name="t:code-element-rules" as="element(t:show)*">
    <xsl:param name="name" as="xs:string"/>
    <xsl:variable name="style" select="t:style($name)" as="map(*)"/>
    <xsl:variable name="font" as="element()?"
                  select="t:font($style ?font-family)[not(t:is-generic-monospace($style ?font-family))]
                                                     [not(deep-equal(., $code-font))]"/>
    <xsl:variable name="rule" as="element(t:show)?"
                  select="t:show(t:call('raw', ()),
                                 t:set('text', (t:arg('font', $font),
                                                t:arg('size', t:font-size($style ?font-size, $code-parent-size)))))"/>
    <xsl:sequence select="t:inline-rules(t:label($name), map:remove($style, ('font-family', 'font-size')))"/>
    <xsl:if test="exists($rule)">
      <xsl:variable name="body" as="element(t:code-block)">
        <t:code-block inline="true">
          <xsl:sequence select="$rule, t:variable('it')"/>
        </t:code-block>
      </xsl:variable>
      <xsl:sequence select="t:show(t:label($name), t:function('it', $body))"/>
    </xsl:if>
  </xsl:function>

  <!-- Typst makes code smaller than the text around it, 0.8em, so relative sizes must be larger. -->
  <xsl:variable name="code-parent-size" select="map{ 'em': 1.25 }" as="map(*)"/>

  <xsl:variable name="code-font" as="element()?"
                select="t:style('codeph') ?font-family[not(t:is-generic-monospace(.))] ! t:font(.)"/>
  <xsl:variable name="code-block-font" as="element()?"
                select="t:style('codeblock') ?font-family[not(t:is-generic-monospace(.))] ! t:font(.)"/>

  <xsl:function name="t:inline-element-rules" as="element(t:show)*">
    <xsl:for-each select="'uicontrol', 'wintitle', 'shortcut', 'varname', 'var', 'term', 'cite', 'u', 'line-through', 'overline'">
      <xsl:sequence select="t:inline-rules(t:label(.), t:without-defaults(t:style(.), $inline-elements(.)))"/>
    </xsl:for-each>
    <xsl:sequence select="
      $code-elements ! t:code-element-rules(.),
      t:inline-rules(t:call('strong', ()), t:without-defaults(t:style('b'), $bold)),
      t:inline-rules(t:call('emph', ()), t:without-defaults(t:style('i'), $italic)),
      t:inline-rules(t:call('super', ()), map:remove(t:style('sup'), 'font-size')),
      t:inline-rules(t:call('sub', ()), map:remove(t:style('sub'), 'font-size'))
      "/>
  </xsl:function>

  <xsl:function name="t:code-block-rules" as="element(t:show)*">
    <xsl:for-each select="'codeblock', 'pre', 'screen', 'msgblock'">
      <xsl:variable name="style" select="t:style(.)" as="map(*)"/>
      <xsl:variable name="font" select="$style ?font-family[not(t:is-generic-monospace(.))]" as="item()?"/>
      <xsl:variable name="has-code-font" as="xs:boolean"
                    select="empty($font) or deep-equal(t:font($font), ($code-block-font, $code-font)[1])"/>
      <xsl:sequence select="t:block-rules(t:label(.),
                              if ($has-code-font) then map:remove($style, 'font-family') else $style,
                              $code-parent-size)"/>
    </xsl:for-each>
    <xsl:sequence select="t:inline-rules(t:label('line-number'),
                                         map:remove(t:style('codeblock.line-number'), 'font-size'))"/>
  </xsl:function>

  <!-- Show rule for links that changes only some of them. -->
  <xsl:function name="t:link-rule" as="element(t:show)">
    <xsl:param name="test" as="xs:string"/>
    <xsl:param name="then" as="element()"/>
    <xsl:param name="else" as="element()"/>
    <xsl:variable name="condition" as="element(t:if)">
      <t:if test="{$test}" inline="true">
        <t:then>
          <xsl:sequence select="$then"/>
        </t:then>
        <t:else>
          <xsl:sequence select="$else"/>
        </t:else>
      </t:if>
    </xsl:variable>
    <xsl:sequence select="t:show(t:call('link', ()), t:function('it', $condition))"/>
  </xsl:function>

  <xsl:function name="t:link-rules" as="element(t:show)*">
    <xsl:variable name="external" select="t:style('link-external')" as="map(*)"/>
    <xsl:variable name="link" select="t:style('link')" as="map(*)"/>
    <xsl:variable name="plain" as="map(*)"
                  select="map:remove($link, ('text-decoration', 'text-transform', 'font-variant'))"/>
    <xsl:variable name="it" select="t:variable('it')" as="element(t:variable)"/>
    <xsl:sequence select="t:inline-rules(t:call('link', ()), $plain)"/>
    <xsl:if test="exists(t:text-functions($link))">
      <!-- Links in the table of contents have a location. -->
      <xsl:sequence select="t:link-rule('type(it.dest) == location', $it, t:drawn($link, $it))"/>
    </xsl:if>
    <xsl:sequence select="t:inline-rules(t:call('ref', ()), $link)"/>
    <xsl:if test="map:size($external) gt 0">
      <xsl:sequence select="t:link-rule('type(it.dest) == str', t:styled($external, $it), $it)"/>
    </xsl:if>
    <xsl:if test="$theme ?style-link-link-url = true()">
      <xsl:variable name="link-and-url" as="element(t:content)">
        <t:content>#it (#it.dest)</t:content>
      </xsl:variable>
      <xsl:sequence select="t:link-rule('type(it.dest) == str and it.body != [#it.dest]', $link-and-url, $it)"/>
    </xsl:if>
  </xsl:function>

  <!-- Selector for figures or captions of a kind. -->
  <xsl:function name="t:of-kind" as="element()">
    <xsl:param name="element" as="xs:string"/>
    <xsl:param name="kind" as="xs:string"/>
    <xsl:sequence select="t:call-method($element, 'where', t:arg('kind', t:variable($kind)))"/>
  </xsl:function>

  <!-- Rules for the captions and the numbers of figures or tables. -->
  <xsl:function name="t:caption-rules" as="element(t:show)*">
    <xsl:param name="name" as="xs:string"/>
    <xsl:param name="kind" as="xs:string"/>
    <xsl:variable name="figure" select="t:of-kind('figure', $kind)" as="element()"/>
    <xsl:variable name="caption" select="t:of-kind('caption', $kind)" as="element()"/>
    <xsl:variable name="position" select="$theme('style-' || $name || '-caption-position')" as="xs:string?"/>
    <xsl:variable name="number" select="$theme('style-' || $name || '-caption-number')" as="xs:string?"/>
    <xsl:sequence select="
      t:block-rules($caption, t:style($name || '-caption')),
      $position ! t:show($figure, t:set('caption', t:arg('position',
                                        t:variable(if (. = ('before', 'top')) then 'top' else 'bottom')))),
      if ($number = 'chapter')
      then t:show($figure, t:set('figure', t:arg('numbering', t:variable('chapter-figure-number'))))
      else if ($number = 'none') then t:show($caption, t:function('it', t:variable('it.body')))
      else ()
      "/>
  </xsl:function>

  <!-- Rules for figures. A figure can contain other blocks, so its background and borders are not in a set rule. -->
  <xsl:function name="t:figure-rules" as="element(t:show)*">
    <xsl:variable name="figure" select="t:of-kind('figure', 'image')" as="element()"/>
    <xsl:variable name="style" select="t:style('fig')" as="map(*)"/>
    <xsl:variable name="box" select="t:box-arguments($style)[not(@name = 'stroke' and t:is-none(*))]" as="element(t:arg)*"/>
    <xsl:sequence select="
      t:show($figure, t:set('text', t:text-arguments($style))),
      t:show($figure, t:set('align', t:alignment($style))),
      t:show($figure, t:set('block', t:spacing-arguments($style))),
      t:show($figure, $box[1] ! t:function('it', t:call('block', (t:arg('width', t:length('100%')), $box,
                                                                  t:variable('it'))))),
      t:caption-rules('fig', 'image')
      "/>
  </xsl:function>

  <xsl:function name="t:table-rules" as="element()*">
    <xsl:variable name="table" select="t:call('table', ())" as="element()"/>
    <xsl:variable name="style" select="t:style('table')" as="map(*)"/>
    <xsl:variable name="entry" select="t:style('table-entry')" as="map(*)"/>
    <xsl:sequence select="
      t:show($table, t:set('text', t:text-arguments($style))),
      t:show($table, t:set('par', t:leading-argument($style))),
      t:show(t:of-kind('figure', 'table'), t:set('block', t:spacing-arguments($style))),
      t:set('table', t:arg('inset', t:inset($entry))),
      t:show(t:call('cell', ()), t:set('text', t:text-arguments($entry))),
      t:show(t:label('table-header'),
             t:set('text', t:text-arguments(t:without-defaults(t:style('table-header'), $bold)))),
      t:caption-rules('table', 'table')
      "/>
  </xsl:function>

  <xsl:variable name="table-function" as="element(t:let)?">
    <xsl:variable name="border" as="element()?"
                  select="t:stroke(t:style('table'))[not(t:is-none(.) or t:arg[1]/@name = 'top')]"/>
    <xsl:variable name="arguments" as="element(t:arg)*"
                  select="t:arg('header-fill', t:color(t:style('table-header') ?background-color)),
                          t:arg('border', $border)"/>
    <xsl:if test="exists($arguments)">
      <xsl:sequence select="t:let('dita-table', t:call-method('dita-table', 'with', $arguments))"/>
    </xsl:if>
  </xsl:variable>

  <!-- ===== Lists ===== -->

  <xsl:variable name="list-label" select="t:style('li-label')" as="map(*)"/>

  <xsl:function name="t:list-rules" as="element(t:set)*">
    <xsl:variable name="label-arguments" select="t:text-arguments($list-label)" as="element(t:arg)*"/>
    <xsl:variable name="spacing" as="element()?"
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
    <xsl:sequence select="('list', 'enum') ! t:set(., t:arg('spacing', $spacing))"/>
    <xsl:if test="$has-bullets or exists($label-arguments)">
      <xsl:variable name="markers" as="element(t:array)">
        <t:array>
          <xsl:for-each select="$bullets">
            <t:content>{replace(., '([\[\]\\#*_`$&lt;&gt;@=~\-+/])', '\\$1')}</t:content>
          </xsl:for-each>
        </t:array>
      </xsl:variable>
      <xsl:variable name="styled-markers" as="element(t:method)">
        <t:method name="map">
          <xsl:sequence select="$markers, t:call-method('text', 'with', $label-arguments)"/>
        </t:method>
      </xsl:variable>
      <xsl:sequence select="t:set('list', t:arg('marker', if (exists($label-arguments)) then $styled-markers else $markers))"/>
    </xsl:if>
    <xsl:choose>
      <xsl:when test="$has-formats and $is-pattern and empty($label-arguments)">
        <xsl:sequence select="t:set('enum', t:arg('numbering', t:string(string-join($formats ! string-join(.?*)))))"/>
      </xsl:when>
      <xsl:when test="$has-formats or exists($label-arguments)">
        <t:set>
          <t:enum>
            <t:arg name="full">
              <t:literal>true</t:literal>
            </t:arg>
            <t:arg name="numbering">
              <t:function>
                <t:params>
                  <t:param name="numbers" spread="true"/>
                </t:params>
                <t:code-block>
                  <t:let name="formats">
                    <t:array>
                      <xsl:for-each select="$formats">
                        <t:array>
                          <xsl:sequence select=".?* ! t:string(.)"/>
                        </t:array>
                      </xsl:for-each>
                    </t:array>
                  </t:let>
                  <t:verbatim>let (before, format, after) = formats.at(calc.rem(numbers.pos().len() - 1, 4))</t:verbatim>
                  <xsl:variable name="number" as="element(t:verbatim)">
                    <t:verbatim>before + numbering(format, numbers.pos().last()) + after</t:verbatim>
                  </xsl:variable>
                  <xsl:sequence select="t:styled($list-label, $number)"/>
                </t:code-block>
              </t:function>
            </t:arg>
          </t:enum>
        </t:set>
      </xsl:when>
    </xsl:choose>
  </xsl:function>

  <!-- ===== Notes ===== -->

  <xsl:variable name="note-types" as="xs:string+"
                select="'note', 'notice', 'tip', 'fastpath', 'restriction', 'important', 'remember', 'attention', 'caution',
                        'danger', 'warning', 'trouble', 'other'"/>

  <!-- Function that gets a note type, and returns a value. The result is empty if no type has one. -->
  <xsl:function name="t:by-note-type" as="element(t:function)?">
    <xsl:param name="values" as="map(xs:string, element())"/>
    <xsl:param name="common" as="element()?"/>
    <xsl:param name="default" as="element()"/>
    <xsl:variable name="distinct" as="xs:string*"
                  select="$note-types[map:contains($values, .)][not(deep-equal($values(.), $common))]"/>
    <xsl:choose>
      <xsl:when test="exists($distinct)">
        <xsl:variable name="value" as="element(t:method)">
          <t:method name="at">
            <xsl:sequence select="t:dictionary($distinct ! t:arg(., $values(.))),
                                  t:variable('type'),
                                  t:arg('default', ($common, $default)[1])"/>
          </t:method>
        </xsl:variable>
        <xsl:sequence select="t:function('type', $value)"/>
      </xsl:when>
      <xsl:otherwise>
        <xsl:sequence select="$common ! t:function('type', .)"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:function>

  <xsl:function name="t:note-values" as="map(xs:string, element())">
    <xsl:param name="suffix" as="xs:string"/>
    <xsl:param name="get" as="function(map(*)) as element()?"/>
    <xsl:map>
      <xsl:for-each select="$note-types">
        <xsl:variable name="value" select="$get(t:properties('style-note-' || . || $suffix))" as="element()?"/>
        <xsl:if test="exists($value)">
          <xsl:map-entry key="." select="$value"/>
        </xsl:if>
      </xsl:for-each>
    </xsl:map>
  </xsl:function>

  <xsl:variable name="note-function" as="element(t:group)?">
    <xsl:variable name="note" select="t:style('note')" as="map(*)"/>
    <xsl:variable name="get-color" select="function($style) { t:color($style ?color) }"/>
    <xsl:variable name="get-fill" select="function($style) { t:color($style ?background-color) }"/>
    <xsl:variable name="default-color" select="t:call('note-color', t:variable('type'))" as="element()"/>
    <xsl:variable name="default-stroke" as="element()"
                  select="t:dictionary(t:arg('left', t:add-values((t:length('2pt'), $default-color))))"/>
    <xsl:variable name="arguments" as="element(t:arg)*" select="
      t:arg('color', t:by-note-type(t:note-values('-label', $get-color), $get-color(t:style('note-label')),
                                    $default-color)),
      t:arg('fill', t:by-note-type(t:note-values('', $get-fill), $get-fill($note), $t:none)),
      t:arg('stroke', t:by-note-type(t:note-values('', t:stroke#1), t:stroke($note), $default-stroke))"/>
    <xsl:if test="exists($arguments)">
      <t:group>
        <t:let name="note">
          <t:note method="with" break="true">
            <xsl:sequence select="$arguments"/>
          </t:note>
        </t:let>
        <xsl:sequence select="t:let('hazard-statement',
                                    t:call-method('hazard-statement', 'with', t:arg('note', t:variable('note'))))"/>
      </t:group>
    </xsl:if>
  </xsl:variable>

  <xsl:function name="t:note-rules" as="element(t:show)*">
    <!-- The note function draws the background and the borders. -->
    <xsl:variable name="note" as="map(*)"
                  select="map:remove(t:style('note'),
                                     ('background-color', map:keys(t:style('note'))[starts-with(., 'border-')]))"/>
    <xsl:sequence select="
      t:block-rules(t:label('note'), $note),
      t:inline-rules(t:label('note-label'),
                     map:remove(t:without-defaults(t:style('note-label'), $bold), ('color', 'background-color'))),
      ('typeofhazard', 'consequence', 'howtoavoid') ! t:block-rules(t:label(.), t:style(.))
      "/>
  </xsl:function>

  <!-- ===== Cover ===== -->

  <!-- Path of an image. The generator copies the images, and changes the references to relative paths. -->
  <xsl:function name="t:image-path" as="xs:string?">
    <xsl:param name="value" as="item()?"/>
    <xsl:sequence select="string($value)[. and . ne 'none'] ! replace(., '^url\([''&quot;]?(.*?)[''&quot;]?\)$', '$1')"/>
  </xsl:function>

  <!-- Call that places the background image on the cover. -->
  <xsl:function name="t:cover-image" as="element(t:place)?">
    <xsl:param name="cover" as="map(*)"/>
    <xsl:variable name="image" select="t:image-path($cover ?background-image)" as="xs:string?"/>
    <xsl:if test="exists($image)">
      <xsl:variable name="horizontal" select="string($cover ?background-position-horizontal)" as="xs:string"/>
      <xsl:variable name="vertical" select="string($cover ?background-position-vertical)" as="xs:string"/>
      <t:place>
        <!-- By default, the background starts at the top left corner of the text area. -->
        <xsl:sequence select="
          t:add-values((
            t:variable((map{ 'center': 'horizon', 'bottom': 'bottom' }($vertical), 'top')[1]),
            t:variable((map{ 'center': 'center', 'right': 'right' }($horizontal), 'left')[1])
          )),
          t:arg('dx', t:to-length($margins ?inside))[$horizontal = ('', 'left')],
          t:arg('dy', t:to-length($margins ?top))[$vertical = ('', 'top')]"/>
        <t:image>
          <xsl:sequence select="t:string($image),
                                t:arg('width', t:length($cover ?background-size-width[. ne 'auto'])),
                                t:arg('height', t:length($cover ?background-size-height[. ne 'auto']))"/>
        </t:image>
      </t:place>
    </xsl:if>
  </xsl:function>

  <xsl:variable name="title-page" as="element(t:group)?">
    <xsl:variable name="cover" select="t:style('cover')" as="map(*)"/>
    <xsl:variable name="title" select="t:style('cover-title')" as="map(*)"/>
    <xsl:variable name="subtitle" select="t:style('cover-titlealt')" as="map(*)"/>
    <xsl:variable name="content" select="$theme ?style-cover-title-content" as="array(*)?"/>
    <xsl:choose>
      <xsl:when test="map:size(map:merge(($cover, $title, $subtitle))) gt 0 or exists($content)">
        <xsl:variable name="title-text" as="element()"
                      select="if (exists($content)) then t:content($content, map{ 'title': 'title' })
                              else t:variable('title')"/>
        <xsl:variable name="title-call" select="t:call('std.title', t:styled($title, $title-text))" as="element()"/>
        <t:group>
          <t:let name="title-page">
            <t:params>
              <t:param name="title">
                <t:content/>
              </t:param>
              <t:param name="subtitle">
                <t:literal>none</t:literal>
              </t:param>
              <t:param name="authors">
                <t:array/>
              </t:param>
            </t:params>
            <t:page break="true">
              <xsl:sequence select="
                ('header', 'footer', 'numbering') ! t:arg(., $t:none),
                t:arg('margin', t:page-margin(false()))[$has-indent],
                t:arg('background', t:cover-image($cover)),
                t:arg('fill', t:color($cover ?background-color))"/>
              <t:code-block>
                <xsl:sequence select="
                  t:set('text', t:arg('font', $title-font ! t:variable('title-font'))),
                  t:set('text', t:text-arguments($cover)),
                  t:set('align', (t:alignment($title), t:alignment($cover), t:variable('center'))[1]),
                  t:set('text', t:arg('hyphenate', t:literal(false()))),
                  t:call('v', (t:length($title ?space-before), t:length('30%'))[1])"/>
                <xsl:choose>
                  <xsl:when test="exists(t:leading($title))">
                    <t:code-block>
                      <xsl:sequence select="t:set('par', t:arg('leading', t:styled-leading($title))), $title-call"/>
                    </t:code-block>
                  </xsl:when>
                  <xsl:otherwise>
                    <xsl:sequence select="$title-call"/>
                  </xsl:otherwise>
                </xsl:choose>
                <xsl:sequence select="t:length($title ?space-after) ! t:call('v', .)"/>
                <t:if test="subtitle != none">
                  <t:then>
                    <xsl:sequence select="
                      t:length($subtitle ?space-before) ! t:call('v', .),
                      t:styled(map:merge(($subtitle, map{ 'font-size': '16pt' })), t:variable('subtitle'))"/>
                  </t:then>
                </t:if>
                <t:verbatim>
if authors.len() > 0 {{
  v(2em)
  text(size: 13pt, authors.join(", "))
}}
</t:verbatim>
            </t:code-block>
          </t:page>
        </t:let>
      </t:group>
    </xsl:when>
    <xsl:when test="exists($title-font)">
      <xsl:sequence select="$default-title-page"/>
    </xsl:when>
    </xsl:choose>
  </xsl:variable>

  <!-- Leading in the size of the text that a style sets, for use outside of that text. -->
  <xsl:function name="t:styled-leading" as="element(t:length)">
    <xsl:param name="style" as="map(*)"/>
    <xsl:variable name="leading" select="t:leading($style)" as="map(*)"/>
    <xsl:variable name="size" as="map(*)"
                  select="(t:length-value($style ?font-size)[empty(.('em')) and empty(.('%'))], map{ 'em': 1 })[1]"/>
    <xsl:sequence select="t:to-length(t:add(map:remove($leading, 'em'),
                                        t:scale($size, ($leading('em'), 0)[1])))"/>
  </xsl:function>

  <!-- ===== Variables ===== -->

  <!-- Colors and lists of fonts that the theme has in its own variables, such as brand-color-primary. -->
  <xsl:variable name="theme-variables" as="element(t:let)*">
    <xsl:for-each select="map:keys($theme)[not(matches(., $reserved-keys))][$theme(.) instance of xs:string]">
      <xsl:sort select="."/>
      <xsl:variable name="value" select="$theme(.)" as="xs:string"/>
      <xsl:variable name="node" as="element()?"
                    select="if (contains($value, ',') and not(contains($value, '('))) then t:font($value)
                            else if (matches($value, '^(#|rgb\(|cmyk\()') or map:contains($t:color-names, lower-case($value)))
                            then t:color($value)
                            else ()"/>
      <xsl:if test="matches(., '^[a-zA-Z][\w\-]*$')">
        <xsl:sequence select="$node[self::t:array or self::t:color[not(. = ('black', 'white'))]] ! t:let(current(), .)"/>
      </xsl:if>
    </xsl:for-each>
  </xsl:variable>

  <!-- Keys that are theme configuration, and not variables. -->
  <xsl:variable name="reserved-keys" as="xs:string"
                select="'^(style|page|header|footer|cover|body|index|blank|force|chapter|part|appendix|table|extends)(-|$)'"/>

  <!-- Replace values that are the same as the value of a variable with its name. -->
  <xsl:mode name="use-variables" on-no-match="shallow-copy"/>

  <xsl:template match="t:color | t:array" mode="use-variables">
    <xsl:variable name="definition" select="$theme-variables[deep-equal(*, current())][1]" as="element(t:let)?"/>
    <xsl:choose>
      <xsl:when test="exists($definition)">
        <xsl:sequence select="t:variable($definition/@name)"/>
      </xsl:when>
      <xsl:otherwise>
        <xsl:next-match/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <!-- ===== Template ===== -->

  <xsl:variable name="starts-on-odd-page" as="xs:boolean"
                select="$theme ?force-page-count = 'even' or $has-mirrored-margins"/>

  <xsl:variable name="label-and-title" as="element(t:content)">
    <t:content>#it.label #it.title</t:content>
  </xsl:variable>
  <xsl:variable name="label-prefix" as="element(t:content)">
    <t:content>#it.label </t:content>
  </xsl:variable>

  <xsl:variable name="template-arguments" as="element(t:arg)*" select="
    t:arg('theme', t:variable('theme')),
    t:arg('title-page', $title-page ! t:variable('title-page')),
    t:arg('chapter-title', t:chapter-label($label-and-title, t:variable('it.title'),
                                           t:call('chapter-title', t:variable('it')))),
    t:arg('chapter-prefix', t:chapter-label($label-prefix, $t:none, t:call('chapter-prefix', t:variable('it')))),
    t:arg('chapter-start', t:string('odd'))[$starts-on-odd-page],
    t:arg('separate-pages', t:literal(true()))[$theme ?force-page-count = 'even'],
    t:arg('restart-figures', t:literal(true()))
      [($theme ?style-fig-caption-number, $theme ?style-table-caption-number) = 'chapter'],
    t:arg('code-font', $code-font),
    t:arg('code-block-font', $code-block-font)
    "/>

  <xsl:variable name="other-functions" as="element(t:let)*">
    <xsl:for-each select="$theme ?style-menucascade-separator-content">
      <t:let name="menu-separator">
        <t:params/>
        <xsl:sequence select="t:content(., map{})"/>
      </t:let>
    </xsl:for-each>
    <xsl:if test="$theme ?style-link-link-page-number = false()">
      <t:let name="page-reference">
        <t:params>
          <t:param name="args" spread="true"/>
        </t:params>
        <t:literal>none</t:literal>
      </t:let>
    </xsl:if>
    <xsl:sequence select="$theme ?index-column-count
                          ! t:let('index-list', t:call-method('index-list', 'with', t:arg('columns', t:literal(.))))"/>
  </xsl:variable>

  <!-- Statements as a group, if there are any. -->
  <xsl:function name="t:group" as="element(t:group)?">
    <xsl:param name="statements" as="element()*"/>
    <xsl:if test="exists($statements)">
      <t:group>
        <xsl:sequence select="$statements"/>
      </t:group>
    </xsl:if>
  </xsl:function>

  <xsl:variable name="theme-function" as="element(t:let)">
    <t:let name="theme">
      <t:params>
        <t:param name="body"/>
      </t:params>
      <t:code-block>
        <xsl:sequence select="
          t:group(t:page-rules()),
          t:group(t:body-rules()),
          t:group(t:title-rules()),
          t:group(t:toc-rules()),
          t:group(t:block-rules(t:label('shortdesc'), t:style('shortdesc'))),
          t:group(t:list-rules()),
          t:group((
            ('dl', 'parml') ! t:block-rules(t:label(.), t:style(.)),
            t:block-rules($block-quote, t:style('lq')),
            t:show(t:call('footnote.entry', ()), t:set('text', t:text-arguments(t:style('fn'))))
          )),
          t:group(t:note-rules()),
          t:group(t:code-block-rules()),
          t:group((t:figure-rules(), t:table-rules())),
          t:group(t:inline-element-rules()),
          t:group(t:link-rules()),
          t:group(t:variable('body'))"/>
      </t:code-block>
    </t:let>
  </xsl:variable>

  <xsl:variable name="block-quote" select="t:call-method('quote', 'where', t:arg('block', t:literal(true())))"
                as="element()"/>

  <xsl:variable name="definitions" as="element(t:group)*">
    <xsl:variable name="groups" as="element(t:group)*">
      <t:group>
        <t:comment>Space between lines of text.</t:comment>
        <xsl:sequence select="t:let('leading', ($leading ! t:to-length(.), t:length('0.65em'))[1])"/>
        <xsl:if test="$has-indent">
          <t:comment>Distance of the text from the left page margin. Titles start at the margin.</t:comment>
          <xsl:sequence select="t:let('body-indent', t:to-length($body-indent))"/>
        </xsl:if>
        <xsl:if test="exists($title-font)">
          <t:comment>Font of titles, captions, and the title page, if they have no font of their own.</t:comment>
          <xsl:sequence select="t:let('title-font', $title-font)"/>
        </xsl:if>
      </t:group>
      <xsl:sequence select="
        $indented-function[$theme-function//t:indented],
        $margin-block-function[$theme-function//t:margin-block],
        $title-number,
        $title-styles,
        $toc-functions,
        t:group($theme-function),
        $title-page,
        $chapter-introduction,
        $note-function,
        t:group($table-function),
        t:group($other-functions)"/>
      <t:group>
        <t:let name="document-template">
          <t:document-template method="with" break="true">
            <xsl:sequence select="$template-arguments"/>
          </t:document-template>
        </t:let>
      </t:group>
    </xsl:variable>
    <xsl:apply-templates select="$groups" mode="use-variables"/>
  </xsl:variable>

  <xsl:variable name="document" as="element(t:document)">
    <t:document>
      <t:group>
        <t:comment>Generated from a theme file by the com.elovirta.pdf plug-in.</t:comment>
        <t:import src="base.typ"/>
      </t:group>
      <xsl:sequence select="t:group($theme-variables[@name = $definitions//t:variable/@name]), $definitions"/>
    </t:document>
  </xsl:variable>

</xsl:stylesheet>
