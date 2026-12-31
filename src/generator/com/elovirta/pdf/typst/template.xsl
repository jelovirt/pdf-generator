<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:map="http://www.w3.org/2005/xpath-functions/map"
                xmlns:array="http://www.w3.org/2005/xpath-functions/array"
                xmlns:typ="com.elovirta.typst"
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
  <xsl:function name="typ:properties" as="map(*)">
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
  <xsl:function name="typ:style" as="map(*)">
    <xsl:param name="name" as="xs:string"/>
    <xsl:variable name="extends" select="$theme('style-' || $name || '-extends')" as="xs:string?"/>
    <xsl:sequence select="map:merge((typ:properties('style-' || $name), $extends[. ne $name] ! typ:style(.)))"/>
  </xsl:function>

  <xsl:function name="typ:has-style" as="xs:boolean">
    <xsl:param name="names" as="xs:string*"/>
    <xsl:sequence select="some $name in $names satisfies map:size(typ:style($name)) gt 0"/>
  </xsl:function>

  <!-- Convert the content of a header, a label, or a separator to an expression. -->
  <xsl:function name="typ:content" as="element()">
    <xsl:param name="content" as="array(*)"/>
    <xsl:param name="fields" as="map(xs:string, xs:string)"/>
    <xsl:variable name="terms" as="element()*">
      <xsl:for-each select="$content?*">
        <xsl:choose>
          <xsl:when test=".?kind eq 'text'">
            <xsl:sequence select="typ:string(.?value)"/>
          </xsl:when>
          <xsl:when test=".?kind eq 'field' and map:contains($fields, .?value)">
            <xsl:sequence select="typ:variable($fields(.?value))"/>
          </xsl:when>
          <xsl:otherwise>
            <xsl:message>Content {.?kind} '{.?value}' is not supported</xsl:message>
          </xsl:otherwise>
        </xsl:choose>
      </xsl:for-each>
    </xsl:variable>
    <xsl:sequence select="(typ:add-values($terms), $typ:none)[1]"/>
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

  <xsl:variable name="body" select="typ:style('body')" as="map(*)"/>
  <!-- In the PDF plug-in, the font of the body text doesn't apply to titles, captions, and the cover. -->
  <xsl:variable name="title-font" select="$body ?font-family ! typ:font('sans-serif')" as="element()?"/>
  <xsl:variable name="body-size" as="map(*)"
                select="(typ:parse-length($body ?font-size)[empty(.('em')) and empty(.('%'))], map{ 'pt': 11 })[1]"/>
  <!-- Distance of the body text from the page margin. Titles are not indented. -->
  <xsl:variable name="body-indent" select="(typ:length-value($body ?start-indent), $typ:zero)[1]" as="map(*)"/>
  <xsl:variable name="has-indent" select="not(typ:is-zero($body-indent))" as="xs:boolean"/>

  <!-- ===== Syntax tree ===== -->

  <!-- Call of a function. -->
  <xsl:function name="typ:call" as="element()">
    <xsl:param name="name" as="xs:string"/>
    <xsl:param name="arguments" as="element()*"/>
    <xsl:element name="typ:{$name}">
      <xsl:sequence select="$arguments"/>
    </xsl:element>
  </xsl:function>

  <!-- Method of a function, such as text.with(fill: red). -->
  <xsl:function name="typ:call-method" as="element()">
    <xsl:param name="name" as="xs:string"/>
    <xsl:param name="method" as="xs:string"/>
    <xsl:param name="arguments" as="element()*"/>
    <xsl:element name="typ:{$name}">
      <xsl:attribute name="method" select="$method"/>
      <xsl:sequence select="$arguments"/>
    </xsl:element>
  </xsl:function>

  <xsl:function name="typ:let" as="element(typ:let)">
    <xsl:param name="name" as="xs:string"/>
    <xsl:param name="value" as="element()"/>
    <typ:let name="{$name}">
      <xsl:sequence select="$value"/>
    </typ:let>
  </xsl:function>

  <!-- Function that has one parameter. -->
  <xsl:function name="typ:function" as="element(typ:function)">
    <xsl:param name="param" as="xs:string"/>
    <xsl:param name="value" as="element()"/>
    <typ:function>
      <typ:params>
        <typ:param name="{$param}"/>
      </typ:params>
      <xsl:sequence select="$value"/>
    </typ:function>
  </xsl:function>

  <!-- Set rule, if it has arguments. -->
  <xsl:function name="typ:set" as="element(typ:set)?">
    <xsl:param name="element" as="xs:string"/>
    <xsl:param name="arguments" as="element()*"/>
    <xsl:if test="exists($arguments)">
      <typ:set>
        <xsl:sequence select="typ:call($element, $arguments)"/>
      </typ:set>
    </xsl:if>
  </xsl:function>

  <!-- Show rule, if it has a transformation. -->
  <xsl:function name="typ:show" as="element(typ:show)?">
    <xsl:param name="selector" as="element()"/>
    <xsl:param name="transformation" as="element()?"/>
    <xsl:if test="exists($transformation)">
      <typ:show>
        <typ:selector>
          <xsl:sequence select="$selector"/>
        </typ:selector>
        <xsl:sequence select="$transformation"/>
      </typ:show>
    </xsl:if>
  </xsl:function>

  <!-- Label of a DITA element, for a selector. -->
  <xsl:function name="typ:label" as="element(typ:label)">
    <xsl:param name="name" as="xs:string"/>
    <typ:label name="dita:{$name}"/>
  </xsl:function>

  <!-- Apply text properties to an expression. -->
  <xsl:function name="typ:styled" as="element()">
    <xsl:param name="style" as="map(*)"/>
    <xsl:param name="expression" as="element()"/>
    <xsl:variable name="arguments" select="typ:text-arguments($style)" as="element(typ:arg)*"/>
    <xsl:sequence select="typ:drawn($style, if (exists($arguments)) then typ:call('text', ($arguments, $expression))
                                            else $expression)"/>
  </xsl:function>

  <!-- Apply the functions that change text, such as underline, to an expression. -->
  <xsl:function name="typ:drawn" as="element()">
    <xsl:param name="style" as="map(*)"/>
    <xsl:param name="expression" as="element()"/>
    <xsl:sequence select="fold-left(typ:text-functions($style), $expression, function($a, $b) { typ:call($b, $a) })"/>
  </xsl:function>

  <!-- ===== Rules for elements ===== -->

  <!-- Rules for text in a line. -->
  <xsl:function name="typ:inline-rules" as="element(typ:show)*">
    <xsl:param name="selector" as="element()"/>
    <xsl:param name="style" as="map(*)"/>
    <xsl:sequence select="
      typ:show($selector, typ:set('text', typ:text-arguments($style))),
      typ:text-functions($style) ! typ:show($selector, typ:variable(.)),
      typ:color($style ?background-color)
        ! typ:show($selector, typ:call-method('highlight', 'with', typ:arg('fill', .)))
      "/>
  </xsl:function>

  <!-- Rules for blocks. For $parent-size, see typ:font-size. -->
  <xsl:function name="typ:block-rules" as="element(typ:show)*">
    <xsl:param name="selector" as="element()"/>
    <xsl:param name="style" as="map(*)"/>
    <xsl:param name="parent-size" as="map(*)?"/>
    <xsl:sequence select="
      typ:show($selector, typ:set('text', typ:text-arguments($style, $parent-size))),
      typ:text-functions($style) ! typ:show($selector, typ:variable(.)),
      typ:show($selector, typ:set('par', typ:leading-argument($style))),
      typ:show($selector, typ:set('align', typ:alignment($style))),
      $style ?text-align[. = 'justify'] ! typ:show($selector, typ:set('par', typ:arg('justify', typ:literal(true())))),
      typ:show($selector, typ:set('block', typ:block-arguments($style))),
      typ:show($selector, typ:indentation($style)[1] ! typ:call-method('indented', 'with', typ:indentation($style)))
      "/>
  </xsl:function>

  <xsl:function name="typ:block-rules" as="element(typ:show)*">
    <xsl:param name="selector" as="element()"/>
    <xsl:param name="style" as="map(*)"/>
    <xsl:sequence select="typ:block-rules($selector, $style, ())"/>
  </xsl:function>

  <xsl:function name="typ:leading-argument" as="element(typ:arg)?">
    <xsl:param name="style" as="map(*)"/>
    <xsl:sequence select="typ:leading($style) ! typ:arg('leading', typ:to-length(.))"/>
  </xsl:function>

  <!--
    Arguments of the pad function for the indentation of a block. In XSL-FO, the indentation is the distance to the
    content, and padding is outside of it. An absolute start-indent includes the indentation of the body text.
  -->
  <xsl:function name="typ:indentation" as="element(typ:arg)*">
    <xsl:param name="style" as="map(*)"/>
    <xsl:for-each select="('start', 'end')">
      <xsl:variable name="value" select="$style(. || '-indent')" as="item()?"/>
      <xsl:variable name="indent" select="typ:length-value($value)" as="map(*)?"/>
      <xsl:if test="exists($indent)">
        <xsl:variable name="parent" as="map(*)"
                      select="if (. eq 'start' and not(contains(string($value), 'from-parent')))
                              then $body-indent
                              else $typ:zero"/>
        <xsl:variable name="pad" as="map(*)"
                      select="typ:subtract(typ:subtract($indent, $parent), (typ:padding($style, .), $typ:zero)[1])"/>
        <xsl:if test="not(typ:is-zero($pad))">
          <xsl:sequence select="typ:arg($typ:sides(.), typ:to-length($pad))"/>
        </xsl:if>
      </xsl:if>
    </xsl:for-each>
  </xsl:function>

  <!-- Remove properties that have the same effect as the default of the element. -->
  <xsl:function name="typ:without-defaults" as="map(*)">
    <xsl:param name="style" as="map(*)"/>
    <xsl:param name="defaults" as="map(*)"/>
    <xsl:sequence select="map:remove($style, map:keys($defaults)[$style(.) = $defaults(.)])"/>
  </xsl:function>

  <!-- ===== Page ===== -->

  <xsl:variable name="default-margin" select="map{ 'cm': 2.5 }" as="map(*)"/>
  <xsl:variable name="margins" as="map(xs:string, map(*))">
    <xsl:map>
      <xsl:for-each select="'top', 'bottom', 'inside', 'outside'">
        <xsl:map-entry key="." select="(typ:length-value($theme('page-' || .)), $default-margin)[1]"/>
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

  <xsl:function name="typ:page-size" as="element(typ:arg)*">
    <xsl:variable name="width" select="typ:length($theme ?page-width)" as="element(typ:length)?"/>
    <xsl:variable name="height" select="typ:length($theme ?page-height)" as="element(typ:length)?"/>
    <xsl:variable name="portrait" select="$paper-names($width || ' ' || $height)" as="xs:string?"/>
    <xsl:variable name="landscape" select="$paper-names($height || ' ' || $width)" as="xs:string?"/>
    <xsl:sequence select="if (exists($portrait)) then typ:arg('paper', typ:string($portrait))
                          else if (exists($landscape))
                          then (typ:arg('paper', typ:string($landscape)), typ:arg('flipped', typ:literal(true())))
                          else (typ:arg('width', $width), typ:arg('height', $height))"/>
  </xsl:function>

  <xsl:function name="typ:page-margin" as="element()">
    <xsl:param name="with-indent" as="xs:boolean"/>
    <xsl:variable name="m" select="map:for-each($margins, function($side, $margin) {
                                     map{ $side: typ:to-length($margin) }
                                   }) => map:merge()" as="map(xs:string, element(typ:length))"/>
    <xsl:variable name="left" as="element()"
                  select="if ($with-indent)
                          then typ:add-values(($m ?inside[not(typ:is-zero($margins ?inside))], typ:variable('body-indent')))
                          else $m ?inside"/>
    <xsl:sequence select="if ($has-mirrored-margins)
                          then typ:dictionary(('top', 'bottom', 'inside', 'outside') ! typ:arg(., $m(.)))
                          else if (every $margin in $m?* satisfies deep-equal($margin, $left))
                          then $left
                          else typ:dictionary((typ:arg('top', $m ?top), typ:arg('bottom', $m ?bottom),
                                               typ:arg('left', $left), typ:arg('right', $m ?outside)))"/>
  </xsl:function>

  <!-- Properties that need the exact position of a header or a footer in the page margin. -->
  <xsl:variable name="position-properties" as="xs:string+"
                select="'start-indent', 'end-indent', 'padding-before', 'padding-after', 'padding-start', 'padding-end',
                        'padding', 'display-align'"/>

  <!-- Header or footer of odd or even pages. -->
  <xsl:function name="typ:running-content" as="element()">
    <xsl:param name="area" as="xs:string"/>
    <xsl:param name="side" as="xs:string"/>
    <xsl:variable name="style" select="typ:properties($area || '-' || $side)" as="map(*)"/>
    <xsl:variable name="content" select="$theme($area || '-' || $side || '-content')" as="array(*)?"/>
    <xsl:variable name="expression" as="element()"
                  select="if (exists($content)) then typ:content($content, $running-fields)
                          else typ:variable(if ($area eq 'header') then 'fields.title' else 'fields.folio')"/>
    <xsl:variable name="text" select="typ:styled($style, $expression)" as="element()"/>
    <xsl:variable name="horizontal" as="element(typ:variable)"
                  select="(typ:alignment($style), typ:variable(if ($area eq 'header') then 'end' else 'center'))[1]"/>
    <xsl:variable name="has-box" as="xs:boolean"
                  select="exists((typ:stroke($style)[not(typ:is-none(.))], typ:color($style ?background-color)))"/>
    <xsl:choose>
      <xsl:when test="$position-properties = map:keys($style) or $has-box">
        <xsl:variable name="vertical" as="xs:string"
                      select="(map{ 'before': 'top', 'center': 'horizon', 'after': 'bottom' }(string($style ?display-align)),
                               if (empty(($style('padding-before'), $style('padding-after'), $style ?padding))) then 'horizon'
                               else if ($area eq 'header') then 'top'
                               else 'bottom')[1]"/>
        <xsl:variable name="left-margin" as="map(*)"
                      select="typ:add($margins(if ($has-mirrored-margins and $side eq 'even') then 'outside' else 'inside'),
                                      $body-indent)"/>
        <xsl:variable name="right-margin" as="map(*)"
                      select="$margins(if ($has-mirrored-margins and $side eq 'even') then 'inside' else 'outside')"/>
        <typ:margin-block>
          <xsl:sequence select="
            typ:add-values((typ:variable($vertical), $horizontal)),
            typ:length-value($style ?start-indent) ! typ:arg('left', typ:to-length(typ:subtract(., $left-margin))),
            typ:length-value($style ?end-indent) ! typ:arg('right', typ:to-length(typ:subtract(., $right-margin)))"/>
          <xsl:choose>
            <xsl:when test="$has-box">
              <typ:block>
                <xsl:sequence select="typ:arg('width', typ:length('100%')),
                                      typ:box-arguments(typ:with-descender($style)),
                                      typ:call('align', ($horizontal, $text))"/>
              </typ:block>
            </xsl:when>
            <xsl:otherwise>
              <xsl:for-each select="'before', 'after'">
                <xsl:variable name="padding" select="typ:padding($style, .)" as="map(*)?"/>
                <xsl:sequence select="typ:arg($typ:sides(.), $padding[not(typ:is-zero(.))] ! typ:to-length(.))"/>
              </xsl:for-each>
              <xsl:sequence select="$text"/>
            </xsl:otherwise>
          </xsl:choose>
        </typ:margin-block>
      </xsl:when>
      <xsl:otherwise>
        <xsl:sequence select="typ:call('align', ($horizontal, $text))"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:function>

  <!-- Arguments of the page function for a header or a footer. -->
  <xsl:function name="typ:running-area" as="element(typ:arg)*">
    <xsl:param name="area" as="xs:string"/>
    <xsl:if test="some $key in map:keys($theme) satisfies matches($key, '^' || $area || '-(odd|even)-')">
      <xsl:variable name="odd" select="typ:running-content($area, 'odd')" as="element()"/>
      <xsl:variable name="even" select="if ($is-two-sided) then typ:running-content($area, 'even') else $odd"
                    as="element()"/>
      <xsl:if test="($odd, $even)/self::typ:margin-block">
        <xsl:sequence select="typ:arg(if ($area eq 'header') then 'header-ascent' else 'footer-descent', typ:length('0pt'))"/>
      </xsl:if>
      <typ:arg name="{$area}">
        <typ:context>
          <typ:code-block>
            <xsl:if test="($odd, $even)/descendant-or-self::typ:variable[starts-with(@name, 'fields.')]">
              <typ:let name="fields">
                <typ:running-fields/>
              </typ:let>
            </xsl:if>
            <xsl:choose>
              <xsl:when test="deep-equal($odd, $even)">
                <xsl:sequence select="$odd"/>
              </xsl:when>
              <xsl:otherwise>
                <typ:if test="calc.odd(counter(page).get().first())">
                  <typ:then>
                    <xsl:sequence select="$odd"/>
                  </typ:then>
                  <typ:else>
                    <xsl:sequence select="$even"/>
                  </typ:else>
                </typ:if>
              </xsl:otherwise>
            </xsl:choose>
          </typ:code-block>
        </typ:context>
      </typ:arg>
    </xsl:if>
  </xsl:function>

  <xsl:function name="typ:page-rules" as="element(typ:set)*">
    <xsl:if test="$is-two-sided and $has-indent and not(deep-equal($margins ?inside, $margins ?outside))">
      <xsl:message>Mirrored page margins are not supported when the body text has a start-indent</xsl:message>
    </xsl:if>
    <xsl:variable name="arguments" as="element(typ:arg)*"
                  select="typ:page-size(),
                          typ:arg('margin', typ:page-margin($has-indent))[$has-margins],
                          $theme ?body-column-count ! typ:arg('columns', typ:literal(.)),
                          typ:running-area('header'),
                          typ:running-area('footer')"/>
    <xsl:if test="exists($arguments)">
      <typ:set>
        <typ:page break="true">
          <xsl:sequence select="$arguments"/>
        </typ:page>
      </typ:set>
    </xsl:if>
    <xsl:sequence select="typ:set('columns', typ:arg('gutter', typ:length($theme ?column-gap)))"/>
  </xsl:function>

  <!-- ===== Body text ===== -->

  <xsl:variable name="leading" select="typ:leading($body)" as="map(*)?"/>

  <xsl:function name="typ:body-rules" as="element(typ:set)*">
    <!-- Paragraphs have the same space before and after. -->
    <xsl:variable name="spaces" as="map(*)*"
                  select="($body ?space-after, $body ?space-before) ! typ:length-value(.)"/>
    <xsl:variable name="spacing" select="($spaces[not(typ:is-zero(.))], $spaces)[1]" as="map(*)?"/>
    <xsl:variable name="text-align" select="string($body ?text-align)" as="xs:string"/>
    <xsl:variable name="first-line" as="map(*)?"
                  select="typ:length-value($body ?text-indent)[not(typ:is-zero(.))]"/>
    <xsl:sequence select="
      typ:set('text', typ:text-arguments($body)),
      typ:set('par', (
        typ:arg('leading', typ:variable('leading'))[exists($leading)],
        typ:arg('spacing', $spacing ! typ:space(typ:format-length(.))),
        typ:arg('justify', $text-align[.] ! typ:literal(. eq 'justify')),
        typ:arg('first-line-indent',
                $first-line ! typ:dictionary((typ:arg('amount', typ:to-length(.)), typ:arg('all', typ:literal(true())))))
      )),
      typ:set('align', typ:alignment($body)[@name = ('center', 'end', 'right')])
      "/>
  </xsl:function>

  <!-- ===== Titles ===== -->

  <xsl:variable name="topic-styles" as="xs:string+"
                select="(1 to 6) ! string-join((1 to .) ! 'topic', '-')"/>
  <xsl:variable name="chapter-kinds" select="'part', 'chapter', 'appendix'" as="xs:string+"/>
  <xsl:variable name="has-title-styles" as="xs:boolean"
                select="$has-indent or typ:has-style(($topic-styles, $chapter-kinds, 'index'))"/>

  <!-- Entry of heading-styles: arguments for text, for the space around the title, and for the block. -->
  <xsl:function name="typ:title-style" as="element(typ:dictionary)">
    <xsl:param name="style" as="map(*)"/>
    <xsl:param name="is-outdented" as="xs:boolean"/>
    <xsl:variable name="indent" as="map(*)?"
                  select="(typ:length-value($style ?start-indent), $typ:zero[$is-outdented])[1]"/>
    <xsl:variable name="pad" select="$indent ! typ:subtract(., $body-indent)" as="map(*)?"/>
    <xsl:variable name="box" as="element(typ:arg)*"
                  select="typ:box-arguments(typ:with-descender(typ:without-zero-padding($style)))[not(@name = 'stroke' and typ:is-none(*))]"/>
    <xsl:sequence select="typ:dictionary((
      typ:group-arguments('text', typ:text-arguments($style, $body-size)),
      typ:text-functions($style)[1] ! typ:arg('draw', typ:function('it', typ:drawn($style, typ:variable('it')))),
      typ:arg('align', typ:alignment($style)),
      typ:group-arguments('space', typ:spacing-arguments($style)),
      typ:group-arguments('block', $box),
      typ:arg('indent', $pad[not(typ:is-zero(.))] ! typ:to-length(.))
      ))"/>
  </xsl:function>

  <!-- Dictionary of arguments as a named argument, if there are any. -->
  <xsl:function name="typ:group-arguments" as="element(typ:arg)?">
    <xsl:param name="name" as="xs:string"/>
    <xsl:param name="arguments" as="element(typ:arg)*"/>
    <xsl:sequence select="typ:arg($name, typ:dictionary($arguments)[*])"/>
  </xsl:function>

  <xsl:function name="typ:without-zero-padding" as="map(*)">
    <xsl:param name="style" as="map(*)"/>
    <xsl:sequence select="map:remove($style, map:keys($style)[starts-with(., 'padding')]
                                                             [typ:parse-length($style(.)) ! typ:is-zero(.)])"/>
  </xsl:function>

  <!-- Add the space for letters below the baseline, which Typst doesn't have, before a border below the title. -->
  <xsl:function name="typ:with-descender" as="map(*)">
    <xsl:param name="style" as="map(*)"/>
    <xsl:variable name="line" select="string($style ?border-after-style)" as="xs:string"/>
    <xsl:sequence select="if ($line and not($line = ('none', 'hidden')))
                          then map:put($style, 'padding-after',
                                       typ:format-length(typ:add((typ:padding($style, 'after'), $typ:zero)[1], map{ 'em': 0.3 })))
                          else $style"/>
  </xsl:function>

  <xsl:function name="typ:without-zero-space-before" as="map(*)">
    <xsl:param name="style" as="map(*)"/>
    <xsl:sequence select="if (typ:parse-length($style ?space-before) ! typ:is-zero(.))
                          then map:remove($style, 'space-before')
                          else $style"/>
  </xsl:function>

  <!-- Array of styles by level, without the empty styles at the end. -->
  <xsl:function name="typ:level-styles" as="element(typ:array)">
    <xsl:param name="styles" as="element(typ:dictionary)*"/>
    <typ:array break="true">
      <xsl:sequence select="$styles[position() le max((0, index-of($styles ! exists(*), true())))]"/>
    </typ:array>
  </xsl:function>

  <xsl:variable name="title-styles" as="element(typ:group)*">
    <xsl:if test="$has-title-styles">
      <typ:group>
        <typ:comment>Styles of titles. The styles of topics are by depth in the chapter.</typ:comment>
        <typ:let name="heading-styles">
          <typ:dictionary break="true">
            <xsl:for-each select="$chapter-kinds, 'index'">
              <xsl:sequence select="typ:arg(., typ:title-style(map:merge((typ:style(.), typ:style('topic'))), true())[*])"/>
            </xsl:for-each>
            <xsl:variable name="topics" as="element(typ:dictionary)+">
              <xsl:for-each select="$topic-styles">
                <!-- Titles at the first level often have no space before them, because they start a page in a map without
                     chapters. Topics in a chapter don't. In the PDF plug-in, titles have the indentation of the text from
                     the fourth level. -->
                <xsl:sequence select="typ:title-style(if (position() eq 1)
                                                      then typ:without-zero-space-before(typ:style(.))
                                                      else typ:style(.),
                                                      position() le 3)"/>
              </xsl:for-each>
            </xsl:variable>
            <xsl:sequence select="typ:arg('topics', typ:level-styles($topics))"/>
          </typ:dictionary>
        </typ:let>
      </typ:group>
      <xsl:sequence select="$title-functions"/>
    </xsl:if>
  </xsl:variable>

  <xsl:variable name="numbered-levels" as="xs:boolean*"
                select="if (exists($topic-styles ! $theme('style-' || . || '-title-numbering')))
                        then $topic-styles ! boolean($theme('style-' || . || '-title-numbering'))
                        else ()"/>
  <xsl:variable name="has-mixed-numbering" select="count(distinct-values($numbered-levels)) gt 1" as="xs:boolean"/>

  <xsl:variable name="title-number" as="element(typ:group)?">
    <xsl:if test="$has-mixed-numbering">
      <typ:group>
        <typ:comment>Numbers of topics, only for the levels that have true.</typ:comment>
        <typ:let name="title-number">
          <typ:params>
            <typ:param name="numbers" spread="true"/>
          </typ:params>
          <typ:code-block>
            <typ:verbatim>let number = topic-number(..numbers)</typ:verbatim>
            <typ:let name="levels">
              <typ:array>
                <xsl:sequence select="$numbered-levels ! typ:literal(.)"/>
              </typ:array>
            </typ:let>
            <typ:verbatim>if number != none and levels.at(number.split(".").len() - 1, default: false) {{ number }}</typ:verbatim>
          </typ:code-block>
        </typ:let>
      </typ:group>
    </xsl:if>
  </xsl:variable>

  <xsl:function name="typ:title-rules" as="element()*">
    <xsl:sequence select="
      if (exists($title-font))
      then ('heading', 'caption') ! typ:show(typ:call(., ()), typ:set('text', typ:arg('font', typ:variable('title-font'))))
      else (),
      typ:set('heading', typ:arg('numbering', if ($has-mixed-numbering) then typ:variable('title-number')
                                              else if ($numbered-levels[1]) then typ:variable('topic-number')
                                              else ()))"/>
    <xsl:if test="$has-title-styles">
      <typ:show>
        <typ:selector>
          <typ:heading method="where">
            <typ:arg name="outlined">
              <typ:literal>true</typ:literal>
            </typ:arg>
          </typ:heading>
        </typ:selector>
        <xsl:sequence select="typ:function('it', typ:call('styled-title', (typ:call('heading-style', typ:variable('it')),
                                                                           typ:variable('it'))))"/>
      </typ:show>
    </xsl:if>
    <xsl:sequence select="
      ('section', 'example') ! typ:block-rules(typ:label(. || '-title'), typ:style(. || '-title'), $body-size)"/>
  </xsl:function>

  <!-- Dictionary with a value for each kind of chapter, and the value for the kind of the variable "it". -->
  <xsl:function name="typ:by-chapter-kind" as="element(typ:method)">
    <xsl:param name="values" as="element()+"/>
    <typ:method name="at">
      <xsl:sequence select="typ:dictionary(for-each-pair($chapter-kinds, $values, typ:arg#2)), typ:variable('it.kind')"/>
    </typ:method>
  </xsl:function>

  <!-- Function that puts the label of a chapter before its title, if title-numbering is set. -->
  <xsl:function name="typ:chapter-label" as="element(typ:function)?">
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
      <xsl:sequence select="typ:function('it', if (every $value in $values satisfies deep-equal($value, $values[1]))
                                               then $values[1]
                                               else typ:by-chapter-kind($values))"/>
    </xsl:if>
  </xsl:function>

  <!-- ===== Table of contents ===== -->

  <!-- Dictionary of the styles of entries, for the toc-entry function. -->
  <xsl:function name="typ:toc-styles" as="element(typ:dictionary)">
    <xsl:param name="prefix" as="xs:string"/>
    <xsl:variable name="topics" as="element(typ:array)"
                  select="typ:level-styles((1 to 6) ! typ:toc-style(typ:style($prefix || '-' || .)))"/>
    <typ:dictionary break="true">
      <xsl:for-each select="$chapter-kinds[typ:has-style($prefix || '-' || .)]">
        <xsl:sequence select="typ:arg(., typ:toc-style(typ:style($prefix || '-' || .)))"/>
      </xsl:for-each>
      <xsl:sequence select="typ:arg('topics', $topics[*])"/>
    </typ:dictionary>
  </xsl:function>

  <xsl:function name="typ:toc-style" as="element(typ:dictionary)">
    <xsl:param name="style" as="map(*)"/>
    <xsl:variable name="block" as="element(typ:arg)*"
                  select="typ:spacing-arguments(if ($style ?space-before)
                                                then map:merge(($style, map{ 'space-after': '0pt' }))
                                                else $style),
                          $style ?keep-with-next[. = 'always'] ! typ:arg('sticky', typ:literal(true()))"/>
    <xsl:variable name="indent" as="map(*)?"
                  select="typ:length-value($style ?start-indent) ! typ:subtract(., $body-indent)"/>
    <xsl:sequence select="typ:dictionary((
      typ:group-arguments('text', typ:text-arguments($style)),
      typ:group-arguments('block', $block),
      typ:arg('indent', $indent[not(typ:is-zero(.))] ! typ:to-length(.))
      ))"/>
  </xsl:function>

  <xsl:variable name="toc-styles" select="typ:toc-styles('toc')[*]" as="element(typ:dictionary)?"/>
  <xsl:variable name="layout-kinds" as="xs:string*"
                select="$chapter-kinds[$theme(. || '-layout') = 'MINITOC']
                                      [not($theme('style-' || . || '-toc') = false())]"/>
  <xsl:variable name="layout-styles" as="element(typ:arg)*"
                select="$layout-kinds ! typ:arg(., typ:toc-styles(. || '-toc'))"/>
  <xsl:variable name="has-layout-styles" select="exists($layout-styles/typ:dictionary/*)" as="xs:boolean"/>

  <xsl:variable name="toc-functions" as="element(typ:group)*">
    <xsl:if test="exists($toc-styles) or $has-layout-styles">
      <xsl:sequence select="$toc-entry-function"/>
    </xsl:if>
    <xsl:if test="exists($toc-styles)">
      <typ:group>
        <xsl:sequence select="typ:let('toc-styles', $toc-styles)"/>
      </typ:group>
    </xsl:if>
  </xsl:variable>

  <xsl:function name="typ:toc-rules" as="element()*">
    <xsl:variable name="title-style" as="element(typ:dictionary)"
                  select="typ:title-style(typ:without-zero-space-before(typ:style('topic')), true())"/>
    <xsl:variable name="rules" as="element(typ:show)*" select="
      typ:show(typ:call('outline.entry', ()),
               $toc-styles[1] ! typ:call-method('toc-entry', 'with', typ:variable('toc-styles'))),
      typ:show(typ:call('heading', ()),
               $title-style[*][$has-title-styles] ! typ:call-method('styled-title', 'with', .))"/>
    <xsl:sequence select="
      typ:set('outline', (
        $theme ?style-toc-maximum-level ! typ:arg('depth', typ:literal(.)),
        typ:arg('indent', typ:length('0pt'))[exists($toc-styles) or $has-layout-styles]
      ))"/>
    <xsl:if test="exists($rules)">
      <xsl:variable name="body" as="element(typ:code-block)">
        <typ:code-block>
          <typ:comment>Lists of topics in a chapter have no title, and their own style</typ:comment>
          <typ:verbatim>if it.title == none {{ return it }}</typ:verbatim>
          <xsl:sequence select="$rules, typ:variable('it')"/>
        </typ:code-block>
      </xsl:variable>
      <xsl:sequence select="typ:show(typ:call('outline', ()), typ:function('it', $body))"/>
    </xsl:if>
  </xsl:function>

  <xsl:variable name="chapter-introduction" as="element(typ:group)*">
    <xsl:if test="$has-layout-styles">
      <typ:group>
        <typ:let name="chapter-toc-styles">
          <typ:dictionary break="true">
            <xsl:sequence select="$layout-styles"/>
          </typ:dictionary>
        </typ:let>
      </typ:group>
    </xsl:if>
    <xsl:if test="exists($layout-kinds)">
      <typ:group>
        <typ:let name="chapter-introduction">
          <typ:params>
            <typ:param name="kind">
              <typ:string>chapter</typ:string>
            </typ:param>
            <typ:param name="body"/>
          </typ:params>
          <typ:code-block>
            <typ:variable name="body"/>
            <typ:let name="depths">
              <typ:dictionary>
                <xsl:for-each select="$layout-kinds">
                  <xsl:variable name="maximum" select="($theme('style-' || . || '-toc-maximum-level') ! xs:integer(.), 5)[1]"
                                as="xs:integer"/>
                  <xsl:sequence select="typ:arg(., typ:literal(min(($maximum + 1, 6))))"/>
                </xsl:for-each>
              </typ:dictionary>
            </typ:let>
            <typ:if test="kind in depths">
              <typ:then>
                <xsl:if test="$has-layout-styles">
                  <typ:verbatim>show outline.entry: toc-entry.with(chapter-toc-styles.at(kind))</typ:verbatim>
                </xsl:if>
                <typ:verbatim>block(above: 1em + leading, below: 1em + leading, topics-in-chapter(title: none, depth: depths.at(kind)))</typ:verbatim>
              </typ:then>
            </typ:if>
          </typ:code-block>
        </typ:let>
      </typ:group>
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

  <xsl:function name="typ:code-element-rules" as="element(typ:show)*">
    <xsl:param name="name" as="xs:string"/>
    <xsl:variable name="style" select="typ:style($name)" as="map(*)"/>
    <xsl:variable name="font" as="element()?"
                  select="typ:font($style ?font-family)[not(typ:is-generic-monospace($style ?font-family))]
                                                       [not(deep-equal(., $code-font))]"/>
    <xsl:variable name="rule" as="element(typ:show)?"
                  select="typ:show(typ:call('raw', ()),
                                   typ:set('text', (typ:arg('font', $font),
                                                    typ:arg('size', typ:font-size($style ?font-size, $code-parent-size)))))"/>
    <xsl:sequence select="typ:inline-rules(typ:label($name), map:remove($style, ('font-family', 'font-size')))"/>
    <xsl:if test="exists($rule)">
      <xsl:variable name="body" as="element(typ:code-block)">
        <typ:code-block inline="true">
          <xsl:sequence select="$rule, typ:variable('it')"/>
        </typ:code-block>
      </xsl:variable>
      <xsl:sequence select="typ:show(typ:label($name), typ:function('it', $body))"/>
    </xsl:if>
  </xsl:function>

  <!-- Typst makes code smaller than the text around it, 0.8em, so relative sizes must be larger. -->
  <xsl:variable name="code-parent-size" select="map{ 'em': 1.25 }" as="map(*)"/>

  <xsl:variable name="code-font" as="element()?"
                select="typ:style('codeph') ?font-family[not(typ:is-generic-monospace(.))] ! typ:font(.)"/>
  <xsl:variable name="code-block-font" as="element()?"
                select="typ:style('codeblock') ?font-family[not(typ:is-generic-monospace(.))] ! typ:font(.)"/>

  <xsl:function name="typ:inline-element-rules" as="element(typ:show)*">
    <xsl:for-each select="'uicontrol', 'wintitle', 'shortcut', 'varname', 'var', 'term', 'cite', 'u', 'line-through', 'overline'">
      <xsl:sequence select="typ:inline-rules(typ:label(.), typ:without-defaults(typ:style(.), $inline-elements(.)))"/>
    </xsl:for-each>
    <xsl:sequence select="
      $code-elements ! typ:code-element-rules(.),
      typ:inline-rules(typ:call('strong', ()), typ:without-defaults(typ:style('b'), $bold)),
      typ:inline-rules(typ:call('emph', ()), typ:without-defaults(typ:style('i'), $italic)),
      typ:inline-rules(typ:call('super', ()), map:remove(typ:style('sup'), 'font-size')),
      typ:inline-rules(typ:call('sub', ()), map:remove(typ:style('sub'), 'font-size'))
      "/>
  </xsl:function>

  <xsl:function name="typ:code-block-rules" as="element(typ:show)*">
    <xsl:for-each select="'codeblock', 'pre', 'screen', 'msgblock'">
      <xsl:variable name="style" select="typ:style(.)" as="map(*)"/>
      <xsl:variable name="font" select="$style ?font-family[not(typ:is-generic-monospace(.))]" as="item()?"/>
      <xsl:variable name="has-code-font" as="xs:boolean"
                    select="empty($font) or deep-equal(typ:font($font), ($code-block-font, $code-font)[1])"/>
      <xsl:sequence select="typ:block-rules(typ:label(.),
                              if ($has-code-font) then map:remove($style, 'font-family') else $style,
                              $code-parent-size)"/>
    </xsl:for-each>
    <xsl:sequence select="typ:inline-rules(typ:label('line-number'),
                                           map:remove(typ:style('codeblock.line-number'), 'font-size'))"/>
  </xsl:function>

  <!-- Show rule for links that changes only some of them. -->
  <xsl:function name="typ:link-rule" as="element(typ:show)">
    <xsl:param name="test" as="xs:string"/>
    <xsl:param name="then" as="element()"/>
    <xsl:param name="else" as="element()"/>
    <xsl:variable name="condition" as="element(typ:if)">
      <typ:if test="{$test}" inline="true">
        <typ:then>
          <xsl:sequence select="$then"/>
        </typ:then>
        <typ:else>
          <xsl:sequence select="$else"/>
        </typ:else>
      </typ:if>
    </xsl:variable>
    <xsl:sequence select="typ:show(typ:call('link', ()), typ:function('it', $condition))"/>
  </xsl:function>

  <xsl:function name="typ:link-rules" as="element(typ:show)*">
    <xsl:variable name="external" select="typ:style('link-external')" as="map(*)"/>
    <xsl:variable name="link" select="typ:style('link')" as="map(*)"/>
    <xsl:variable name="plain" as="map(*)"
                  select="map:remove($link, ('text-decoration', 'text-transform', 'font-variant'))"/>
    <xsl:variable name="it" select="typ:variable('it')" as="element(typ:variable)"/>
    <xsl:sequence select="typ:inline-rules(typ:call('link', ()), $plain)"/>
    <xsl:if test="exists(typ:text-functions($link))">
      <!-- Links in the table of contents have a location. -->
      <xsl:sequence select="typ:link-rule('type(it.dest) == location', $it, typ:drawn($link, $it))"/>
    </xsl:if>
    <xsl:sequence select="typ:inline-rules(typ:call('ref', ()), $link)"/>
    <xsl:if test="map:size($external) gt 0">
      <xsl:sequence select="typ:link-rule('type(it.dest) == str', typ:styled($external, $it), $it)"/>
    </xsl:if>
    <xsl:if test="$theme ?style-link-link-url = true()">
      <xsl:variable name="link-and-url" as="element(typ:content)">
        <typ:content>#it (#it.dest)</typ:content>
      </xsl:variable>
      <xsl:sequence select="typ:link-rule('type(it.dest) == str and it.body != [#it.dest]', $link-and-url, $it)"/>
    </xsl:if>
  </xsl:function>

  <!-- Selector for figures or captions of a kind. -->
  <xsl:function name="typ:of-kind" as="element()">
    <xsl:param name="element" as="xs:string"/>
    <xsl:param name="kind" as="xs:string"/>
    <xsl:sequence select="typ:call-method($element, 'where', typ:arg('kind', typ:variable($kind)))"/>
  </xsl:function>

  <!-- Rules for the captions and the numbers of figures or tables. -->
  <xsl:function name="typ:caption-rules" as="element(typ:show)*">
    <xsl:param name="name" as="xs:string"/>
    <xsl:param name="kind" as="xs:string"/>
    <xsl:variable name="figure" select="typ:of-kind('figure', $kind)" as="element()"/>
    <xsl:variable name="caption" select="typ:of-kind('caption', $kind)" as="element()"/>
    <xsl:variable name="position" select="$theme('style-' || $name || '-caption-position')" as="xs:string?"/>
    <xsl:variable name="number" select="$theme('style-' || $name || '-caption-number')" as="xs:string?"/>
    <xsl:sequence select="
      typ:block-rules($caption, typ:style($name || '-caption')),
      $position ! typ:show($figure, typ:set('caption', typ:arg('position',
                                            typ:variable(if (. = ('before', 'top')) then 'top' else 'bottom')))),
      if ($number = 'chapter')
      then typ:show($figure, typ:set('figure', typ:arg('numbering', typ:variable('chapter-figure-number'))))
      else if ($number = 'none') then typ:show($caption, typ:function('it', typ:variable('it.body')))
      else ()
      "/>
  </xsl:function>

  <!-- Rules for figures. A figure can contain other blocks, so its background and borders are not in a set rule. -->
  <xsl:function name="typ:figure-rules" as="element(typ:show)*">
    <xsl:variable name="figure" select="typ:of-kind('figure', 'image')" as="element()"/>
    <xsl:variable name="style" select="typ:style('fig')" as="map(*)"/>
    <xsl:variable name="box" select="typ:box-arguments($style)[not(@name = 'stroke' and typ:is-none(*))]" as="element(typ:arg)*"/>
    <xsl:sequence select="
      typ:show($figure, typ:set('text', typ:text-arguments($style))),
      typ:show($figure, typ:set('align', typ:alignment($style))),
      typ:show($figure, typ:set('block', typ:spacing-arguments($style))),
      typ:show($figure, $box[1] ! typ:function('it', typ:call('block', (typ:arg('width', typ:length('100%')), $box,
                                                                        typ:variable('it'))))),
      typ:caption-rules('fig', 'image')
      "/>
  </xsl:function>

  <xsl:function name="typ:table-rules" as="element()*">
    <xsl:variable name="table" select="typ:call('table', ())" as="element()"/>
    <xsl:variable name="style" select="typ:style('table')" as="map(*)"/>
    <xsl:variable name="entry" select="typ:style('table-entry')" as="map(*)"/>
    <xsl:sequence select="
      typ:show($table, typ:set('text', typ:text-arguments($style))),
      typ:show($table, typ:set('par', typ:leading-argument($style))),
      typ:show(typ:of-kind('figure', 'table'), typ:set('block', typ:spacing-arguments($style))),
      typ:set('table', typ:arg('inset', typ:inset($entry))),
      typ:show(typ:call('cell', ()), typ:set('text', typ:text-arguments($entry))),
      typ:show(typ:label('table-header'),
               typ:set('text', typ:text-arguments(typ:without-defaults(typ:style('table-header'), $bold)))),
      typ:caption-rules('table', 'table')
      "/>
  </xsl:function>

  <xsl:variable name="table-function" as="element(typ:let)?">
    <xsl:variable name="border" as="element()?"
                  select="typ:stroke(typ:style('table'))[not(typ:is-none(.) or typ:arg[1]/@name = 'top')]"/>
    <xsl:variable name="arguments" as="element(typ:arg)*"
                  select="typ:arg('header-fill', typ:color(typ:style('table-header') ?background-color)),
                          typ:arg('border', $border)"/>
    <xsl:if test="exists($arguments)">
      <xsl:sequence select="typ:let('dita-table', typ:call-method('dita-table', 'with', $arguments))"/>
    </xsl:if>
  </xsl:variable>

  <!-- ===== Lists ===== -->

  <xsl:variable name="list-label" select="typ:style('li-label')" as="map(*)"/>

  <xsl:function name="typ:list-rules" as="element(typ:set)*">
    <xsl:variable name="label-arguments" select="typ:text-arguments($list-label)" as="element(typ:arg)*"/>
    <xsl:variable name="spacing" as="element()?"
                  select="(typ:style('li') ! (.?space-before, .?space-after))[1] ! typ:space(.)"/>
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
    <xsl:sequence select="('list', 'enum') ! typ:set(., typ:arg('spacing', $spacing))"/>
    <xsl:if test="$has-bullets or exists($label-arguments)">
      <xsl:variable name="markers" as="element(typ:array)">
        <typ:array>
          <xsl:for-each select="$bullets">
            <typ:content>{replace(., '([\[\]\\#*_`$&lt;&gt;@=~\-+/])', '\\$1')}</typ:content>
          </xsl:for-each>
        </typ:array>
      </xsl:variable>
      <xsl:variable name="styled-markers" as="element(typ:method)">
        <typ:method name="map">
          <xsl:sequence select="$markers, typ:call-method('text', 'with', $label-arguments)"/>
        </typ:method>
      </xsl:variable>
      <xsl:sequence select="typ:set('list', typ:arg('marker', if (exists($label-arguments)) then $styled-markers else $markers))"/>
    </xsl:if>
    <xsl:choose>
      <xsl:when test="$has-formats and $is-pattern and empty($label-arguments)">
        <xsl:sequence select="typ:set('enum', typ:arg('numbering', typ:string(string-join($formats ! string-join(.?*)))))"/>
      </xsl:when>
      <xsl:when test="$has-formats or exists($label-arguments)">
        <typ:set>
          <typ:enum>
            <typ:arg name="full">
              <typ:literal>true</typ:literal>
            </typ:arg>
            <typ:arg name="numbering">
              <typ:function>
                <typ:params>
                  <typ:param name="numbers" spread="true"/>
                </typ:params>
                <typ:code-block>
                  <typ:let name="formats">
                    <typ:array>
                      <xsl:for-each select="$formats">
                        <typ:array>
                          <xsl:sequence select=".?* ! typ:string(.)"/>
                        </typ:array>
                      </xsl:for-each>
                    </typ:array>
                  </typ:let>
                  <typ:verbatim>let (before, format, after) = formats.at(calc.rem(numbers.pos().len() - 1, 4))</typ:verbatim>
                  <xsl:variable name="number" as="element(typ:verbatim)">
                    <typ:verbatim>before + numbering(format, numbers.pos().last()) + after</typ:verbatim>
                  </xsl:variable>
                  <xsl:sequence select="typ:styled($list-label, $number)"/>
                </typ:code-block>
              </typ:function>
            </typ:arg>
          </typ:enum>
        </typ:set>
      </xsl:when>
    </xsl:choose>
  </xsl:function>

  <!-- ===== Notes ===== -->

  <xsl:variable name="note-types" as="xs:string+"
                select="'note', 'notice', 'tip', 'fastpath', 'restriction', 'important', 'remember', 'attention', 'caution',
                        'danger', 'warning', 'trouble', 'other'"/>

  <!-- Function that gets a note type, and returns a value. The result is empty if no type has one. -->
  <xsl:function name="typ:by-note-type" as="element(typ:function)?">
    <xsl:param name="values" as="map(xs:string, element())"/>
    <xsl:param name="common" as="element()?"/>
    <xsl:param name="default" as="element()"/>
    <xsl:variable name="distinct" as="xs:string*"
                  select="$note-types[map:contains($values, .)][not(deep-equal($values(.), $common))]"/>
    <xsl:choose>
      <xsl:when test="exists($distinct)">
        <xsl:variable name="value" as="element(typ:method)">
          <typ:method name="at">
            <xsl:sequence select="typ:dictionary($distinct ! typ:arg(., $values(.))),
                                  typ:variable('type'),
                                  typ:arg('default', ($common, $default)[1])"/>
          </typ:method>
        </xsl:variable>
        <xsl:sequence select="typ:function('type', $value)"/>
      </xsl:when>
      <xsl:otherwise>
        <xsl:sequence select="$common ! typ:function('type', .)"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:function>

  <xsl:function name="typ:note-values" as="map(xs:string, element())">
    <xsl:param name="suffix" as="xs:string"/>
    <xsl:param name="get" as="function(map(*)) as element()?"/>
    <xsl:map>
      <xsl:for-each select="$note-types">
        <xsl:variable name="value" select="$get(typ:properties('style-note-' || . || $suffix))" as="element()?"/>
        <xsl:if test="exists($value)">
          <xsl:map-entry key="." select="$value"/>
        </xsl:if>
      </xsl:for-each>
    </xsl:map>
  </xsl:function>

  <xsl:variable name="note-function" as="element(typ:group)?">
    <xsl:variable name="note" select="typ:style('note')" as="map(*)"/>
    <xsl:variable name="get-color" select="function($style) { typ:color($style ?color) }"/>
    <xsl:variable name="get-fill" select="function($style) { typ:color($style ?background-color) }"/>
    <xsl:variable name="default-color" select="typ:call('note-color', typ:variable('type'))" as="element()"/>
    <xsl:variable name="default-stroke" as="element()"
                  select="typ:dictionary(typ:arg('left', typ:add-values((typ:length('2pt'), $default-color))))"/>
    <xsl:variable name="arguments" as="element(typ:arg)*" select="
      typ:arg('color', typ:by-note-type(typ:note-values('-label', $get-color), $get-color(typ:style('note-label')),
                                        $default-color)),
      typ:arg('fill', typ:by-note-type(typ:note-values('', $get-fill), $get-fill($note), $typ:none)),
      typ:arg('stroke', typ:by-note-type(typ:note-values('', typ:stroke#1), typ:stroke($note), $default-stroke))"/>
    <xsl:if test="exists($arguments)">
      <typ:group>
        <typ:let name="note">
          <typ:note method="with" break="true">
            <xsl:sequence select="$arguments"/>
          </typ:note>
        </typ:let>
        <xsl:sequence select="typ:let('hazard-statement',
                                      typ:call-method('hazard-statement', 'with', typ:arg('note', typ:variable('note'))))"/>
      </typ:group>
    </xsl:if>
  </xsl:variable>

  <xsl:function name="typ:note-rules" as="element(typ:show)*">
    <!-- The note function draws the background and the borders. -->
    <xsl:variable name="note" as="map(*)"
                  select="map:remove(typ:style('note'),
                                     ('background-color', map:keys(typ:style('note'))[starts-with(., 'border-')]))"/>
    <xsl:sequence select="
      typ:block-rules(typ:label('note'), $note),
      typ:inline-rules(typ:label('note-label'),
                       map:remove(typ:without-defaults(typ:style('note-label'), $bold), ('color', 'background-color'))),
      ('typeofhazard', 'consequence', 'howtoavoid') ! typ:block-rules(typ:label(.), typ:style(.))
      "/>
  </xsl:function>

  <!-- ===== Cover ===== -->

  <!-- Path of an image. The generator copies the images, and changes the references to relative paths. -->
  <xsl:function name="typ:image-path" as="xs:string?">
    <xsl:param name="value" as="item()?"/>
    <xsl:sequence select="string($value)[. and . ne 'none'] ! replace(., '^url\([''&quot;]?(.*?)[''&quot;]?\)$', '$1')"/>
  </xsl:function>

  <!-- Call that places the background image on the cover. -->
  <xsl:function name="typ:cover-image" as="element(typ:place)?">
    <xsl:param name="cover" as="map(*)"/>
    <xsl:variable name="image" select="typ:image-path($cover ?background-image)" as="xs:string?"/>
    <xsl:if test="exists($image)">
      <xsl:variable name="horizontal" select="string($cover ?background-position-horizontal)" as="xs:string"/>
      <xsl:variable name="vertical" select="string($cover ?background-position-vertical)" as="xs:string"/>
      <typ:place>
        <!-- By default, the background starts at the top left corner of the text area. -->
        <xsl:sequence select="
          typ:add-values((
            typ:variable((map{ 'center': 'horizon', 'bottom': 'bottom' }($vertical), 'top')[1]),
            typ:variable((map{ 'center': 'center', 'right': 'right' }($horizontal), 'left')[1])
          )),
          typ:arg('dx', typ:to-length($margins ?inside))[$horizontal = ('', 'left')],
          typ:arg('dy', typ:to-length($margins ?top))[$vertical = ('', 'top')]"/>
        <typ:image>
          <xsl:sequence select="typ:string($image),
                                typ:arg('width', typ:length($cover ?background-size-width[. ne 'auto'])),
                                typ:arg('height', typ:length($cover ?background-size-height[. ne 'auto']))"/>
        </typ:image>
      </typ:place>
    </xsl:if>
  </xsl:function>

  <xsl:variable name="title-page" as="element(typ:group)?">
    <xsl:variable name="cover" select="typ:style('cover')" as="map(*)"/>
    <xsl:variable name="title" select="typ:style('cover-title')" as="map(*)"/>
    <xsl:variable name="subtitle" select="typ:style('cover-titlealt')" as="map(*)"/>
    <xsl:variable name="content" select="$theme ?style-cover-title-content" as="array(*)?"/>
    <xsl:choose>
      <xsl:when test="map:size(map:merge(($cover, $title, $subtitle))) gt 0 or exists($content)">
        <xsl:variable name="title-text" as="element()"
                      select="if (exists($content)) then typ:content($content, map{ 'title': 'title' })
                              else typ:variable('title')"/>
        <xsl:variable name="title-call" select="typ:call('std.title', typ:styled($title, $title-text))" as="element()"/>
        <typ:group>
          <typ:let name="title-page">
            <typ:params>
              <typ:param name="title">
                <typ:content/>
              </typ:param>
              <typ:param name="subtitle">
                <typ:literal>none</typ:literal>
              </typ:param>
              <typ:param name="authors">
                <typ:array/>
              </typ:param>
            </typ:params>
            <typ:page break="true">
              <xsl:sequence select="
                ('header', 'footer', 'numbering') ! typ:arg(., $typ:none),
                typ:arg('margin', typ:page-margin(false()))[$has-indent],
                typ:arg('background', typ:cover-image($cover)),
                typ:arg('fill', typ:color($cover ?background-color))"/>
              <typ:code-block>
                <xsl:sequence select="
                  typ:set('text', typ:arg('font', $title-font ! typ:variable('title-font'))),
                  typ:set('text', typ:text-arguments($cover)),
                  typ:set('align', (typ:alignment($title), typ:alignment($cover), typ:variable('center'))[1]),
                  typ:set('text', typ:arg('hyphenate', typ:literal(false()))),
                  typ:call('v', (typ:length($title ?space-before), typ:length('30%'))[1])"/>
                <xsl:choose>
                  <xsl:when test="exists(typ:leading($title))">
                    <typ:code-block>
                      <xsl:sequence select="typ:set('par', typ:arg('leading', typ:styled-leading($title))), $title-call"/>
                    </typ:code-block>
                  </xsl:when>
                  <xsl:otherwise>
                    <xsl:sequence select="$title-call"/>
                  </xsl:otherwise>
                </xsl:choose>
                <xsl:sequence select="typ:length($title ?space-after) ! typ:call('v', .)"/>
                <typ:if test="subtitle != none">
                  <typ:then>
                    <xsl:sequence select="
                      typ:length($subtitle ?space-before) ! typ:call('v', .),
                      typ:styled(map:merge(($subtitle, map{ 'font-size': '16pt' })), typ:variable('subtitle'))"/>
                  </typ:then>
                </typ:if>
                <typ:verbatim>
if authors.len() > 0 {{
  v(2em)
  text(size: 13pt, authors.join(", "))
}}
</typ:verbatim>
              </typ:code-block>
            </typ:page>
          </typ:let>
        </typ:group>
      </xsl:when>
      <xsl:when test="exists($title-font)">
        <xsl:sequence select="$default-title-page"/>
      </xsl:when>
    </xsl:choose>
  </xsl:variable>

  <!-- Leading in the size of the text that a style sets, for use outside of that text. -->
  <xsl:function name="typ:styled-leading" as="element(typ:length)">
    <xsl:param name="style" as="map(*)"/>
    <xsl:variable name="leading" select="typ:leading($style)" as="map(*)"/>
    <xsl:variable name="size" as="map(*)"
                  select="(typ:length-value($style ?font-size)[empty(.('em')) and empty(.('%'))], map{ 'em': 1 })[1]"/>
    <xsl:sequence select="typ:to-length(typ:add(map:remove($leading, 'em'),
                                            typ:scale($size, ($leading('em'), 0)[1])))"/>
  </xsl:function>

  <!-- ===== Variables ===== -->

  <!-- Colors and lists of fonts that the theme has in its own variables, such as brand-color-primary. -->
  <xsl:variable name="theme-variables" as="element(typ:let)*">
    <xsl:for-each select="map:keys($theme)[not(matches(., $reserved-keys))][$theme(.) instance of xs:string]">
      <xsl:sort select="."/>
      <xsl:variable name="value" select="$theme(.)" as="xs:string"/>
      <xsl:variable name="node" as="element()?"
                    select="if (contains($value, ',') and not(contains($value, '('))) then typ:font($value)
                            else if (matches($value, '^(#|rgb\(|cmyk\()') or map:contains($typ:color-names, lower-case($value)))
                            then typ:color($value)
                            else ()"/>
      <xsl:if test="matches(., '^[a-zA-Z][\w\-]*$')">
        <xsl:sequence select="$node[self::typ:array or self::typ:color[not(. = ('black', 'white'))]] ! typ:let(current(), .)"/>
      </xsl:if>
    </xsl:for-each>
  </xsl:variable>

  <!-- Keys that are theme configuration, and not variables. -->
  <xsl:variable name="reserved-keys" as="xs:string"
                select="'^(style|page|header|footer|cover|body|index|blank|force|chapter|part|appendix|table|extends)(-|$)'"/>

  <!-- Replace values that are the same as the value of a variable with its name. -->
  <xsl:mode name="use-variables" on-no-match="shallow-copy"/>

  <xsl:template match="typ:color | typ:array" mode="use-variables">
    <xsl:variable name="definition" select="$theme-variables[deep-equal(*, current())][1]" as="element(typ:let)?"/>
    <xsl:choose>
      <xsl:when test="exists($definition)">
        <xsl:sequence select="typ:variable($definition/@name)"/>
      </xsl:when>
      <xsl:otherwise>
        <xsl:next-match/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <!-- ===== Template ===== -->

  <xsl:variable name="starts-on-odd-page" as="xs:boolean"
                select="$theme ?force-page-count = 'even' or $has-mirrored-margins"/>

  <xsl:variable name="label-and-title" as="element(typ:content)">
    <typ:content>#it.label #it.title</typ:content>
  </xsl:variable>
  <xsl:variable name="label-prefix" as="element(typ:content)">
    <typ:content>#it.label </typ:content>
  </xsl:variable>

  <xsl:variable name="template-arguments" as="element(typ:arg)*" select="
    typ:arg('theme', typ:variable('theme')),
    typ:arg('title-page', $title-page ! typ:variable('title-page')),
    typ:arg('chapter-title', typ:chapter-label($label-and-title, typ:variable('it.title'),
                                               typ:call('chapter-title', typ:variable('it')))),
    typ:arg('chapter-prefix', typ:chapter-label($label-prefix, $typ:none, typ:call('chapter-prefix', typ:variable('it')))),
    typ:arg('chapter-start', typ:string('odd'))[$starts-on-odd-page],
    typ:arg('separate-pages', typ:literal(true()))[$theme ?force-page-count = 'even'],
    typ:arg('restart-figures', typ:literal(true()))
      [($theme ?style-fig-caption-number, $theme ?style-table-caption-number) = 'chapter'],
    typ:arg('code-font', $code-font),
    typ:arg('code-block-font', $code-block-font)
    "/>

  <xsl:variable name="other-functions" as="element(typ:let)*">
    <xsl:for-each select="$theme ?style-menucascade-separator-content">
      <typ:let name="menu-separator">
        <typ:params/>
        <xsl:sequence select="typ:content(., map{})"/>
      </typ:let>
    </xsl:for-each>
    <xsl:if test="$theme ?style-link-link-page-number = false()">
      <typ:let name="page-reference">
        <typ:params>
          <typ:param name="args" spread="true"/>
        </typ:params>
        <typ:literal>none</typ:literal>
      </typ:let>
    </xsl:if>
    <xsl:sequence select="$theme ?index-column-count
                          ! typ:let('index-list', typ:call-method('index-list', 'with', typ:arg('columns', typ:literal(.))))"/>
  </xsl:variable>

  <!-- Statements as a group, if there are any. -->
  <xsl:function name="typ:group" as="element(typ:group)?">
    <xsl:param name="statements" as="element()*"/>
    <xsl:if test="exists($statements)">
      <typ:group>
        <xsl:sequence select="$statements"/>
      </typ:group>
    </xsl:if>
  </xsl:function>

  <xsl:variable name="theme-function" as="element(typ:let)">
    <typ:let name="theme">
      <typ:params>
        <typ:param name="body"/>
      </typ:params>
      <typ:code-block>
        <xsl:sequence select="
          typ:group(typ:page-rules()),
          typ:group(typ:body-rules()),
          typ:group(typ:title-rules()),
          typ:group(typ:toc-rules()),
          typ:group(typ:block-rules(typ:label('shortdesc'), typ:style('shortdesc'))),
          typ:group(typ:list-rules()),
          typ:group((
            ('dl', 'parml') ! typ:block-rules(typ:label(.), typ:style(.)),
            typ:block-rules($block-quote, typ:style('lq')),
            typ:show(typ:call('footnote.entry', ()), typ:set('text', typ:text-arguments(typ:style('fn'))))
          )),
          typ:group(typ:note-rules()),
          typ:group(typ:code-block-rules()),
          typ:group((typ:figure-rules(), typ:table-rules())),
          typ:group(typ:inline-element-rules()),
          typ:group(typ:link-rules()),
          typ:group(typ:variable('body'))"/>
      </typ:code-block>
    </typ:let>
  </xsl:variable>

  <xsl:variable name="block-quote" select="typ:call-method('quote', 'where', typ:arg('block', typ:literal(true())))"
                as="element()"/>

  <xsl:variable name="definitions" as="element(typ:group)*">
    <xsl:variable name="groups" as="element(typ:group)*">
      <typ:group>
        <typ:comment>Space between lines of text.</typ:comment>
        <xsl:sequence select="typ:let('leading', ($leading ! typ:to-length(.), typ:length('0.65em'))[1])"/>
        <xsl:if test="$has-indent">
          <typ:comment>Distance of the text from the left page margin. Titles start at the margin.</typ:comment>
          <xsl:sequence select="typ:let('body-indent', typ:to-length($body-indent))"/>
        </xsl:if>
        <xsl:if test="exists($title-font)">
          <typ:comment>Font of titles, captions, and the title page, if they have no font of their own.</typ:comment>
          <xsl:sequence select="typ:let('title-font', $title-font)"/>
        </xsl:if>
      </typ:group>
      <xsl:sequence select="
        $indented-function[$theme-function//typ:indented],
        $margin-block-function[$theme-function//typ:margin-block],
        $title-number,
        $title-styles,
        $toc-functions,
        typ:group($theme-function),
        $title-page,
        $chapter-introduction,
        $note-function,
        typ:group($table-function),
        typ:group($other-functions)"/>
      <typ:group>
        <typ:let name="document-template">
          <typ:document-template method="with" break="true">
            <xsl:sequence select="$template-arguments"/>
          </typ:document-template>
        </typ:let>
      </typ:group>
    </xsl:variable>
    <xsl:apply-templates select="$groups" mode="use-variables"/>
  </xsl:variable>

  <xsl:variable name="document" as="element(typ:document)">
    <typ:document>
      <typ:group>
        <typ:comment>Generated from a theme file by the com.elovirta.pdf plug-in.</typ:comment>
        <typ:import src="base.typ"/>
      </typ:group>
      <xsl:sequence select="typ:group($theme-variables[@name = $definitions//typ:variable/@name]), $definitions"/>
    </typ:document>
  </xsl:variable>

</xsl:stylesheet>
