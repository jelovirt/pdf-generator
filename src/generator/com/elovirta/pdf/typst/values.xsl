<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:map="http://www.w3.org/2005/xpath-functions/map"
                xmlns:t="http://com.elovirta.pdf/typst"
                xmlns:code="com.elovirta.typst.code"
                xmlns:type="com.elovirta.typst.type"
                xmlns:op="com.elovirta.typst.operator"
                xmlns:visualize="com.elovirta.typst.visualize"
                exclude-result-prefixes="xs map"
                expand-text="yes">

  <!--
    Conversion of property values to the syntax tree of Typst code. For the elements, see ast2typ.xsl.

    A length is a map from units to numbers, such as map{'mm': 20, 'pt': 50} for "20mm + 50pt", because the size of
    relative units is not known here. The unit of plain numbers is ''. A style is a style element that has the properties
    as attributes.
  -->

  <xsl:import href="colors.xsl"/>

  <!-- Units that Typst doesn't have, in points. -->
  <xsl:variable name="t:converted-units" as="map(*)" select="map{ 'px': 0.75, 'pc': 12.0 }"/>
  <xsl:variable name="t:units" as="xs:string+" select="'mm', 'cm', 'in', 'pt', 'em', '%', ''"/>

  <xsl:variable name="t:zero" as="map(*)" select="map{}"/>

  <!-- Lengths -->

  <!-- Parses a length or an expression, such as "2 * 1em". The result is empty if it isn't a length. -->
  <xsl:function name="t:parse-length" as="map(*)?">
    <xsl:param name="value" as="item()?"/>
    <xsl:variable name="tokens" as="xs:string*">
      <xsl:analyze-string select="string($value)" regex="\d*\.?\d+(%|[a-z]+)?|from-parent\([a-z-]+\)|div|[\-+*/()]">
        <xsl:matching-substring>
          <xsl:sequence select="."/>
        </xsl:matching-substring>
        <xsl:non-matching-substring>
          <xsl:sequence select=".[normalize-space()]"/>
        </xsl:non-matching-substring>
      </xsl:analyze-string>
    </xsl:variable>
    <xsl:variable name="result" select="t:parse-sum($tokens)" as="map(*)?"/>
    <xsl:sequence select="$result[empty(?rest)] ?value"/>
  </xsl:function>

  <!-- The parse functions return a map of the value, and the rest of the tokens. -->
  <xsl:function name="t:parse-sum" as="map(*)?">
    <xsl:param name="tokens" as="xs:string*"/>
    <xsl:variable name="first" select="t:parse-product($tokens)" as="map(*)?"/>
    <xsl:sequence select="$first ! t:continue-sum(.)"/>
  </xsl:function>

  <xsl:function name="t:continue-sum" as="map(*)?">
    <xsl:param name="left" as="map(*)"/>
    <xsl:variable name="operator" select="$left ?rest[1]" as="xs:string?"/>
    <xsl:choose>
      <xsl:when test="$operator = ('+', '-')">
        <xsl:variable name="right" select="t:parse-product(tail($left ?rest))" as="map(*)?"/>
        <xsl:sequence select="$right ! t:continue-sum(map{
                                'value': t:add($left ?value, t:scale(.?value, if ($operator eq '-') then -1 else 1)),
                                'rest': .?rest
                              })"/>
      </xsl:when>
      <xsl:otherwise>
        <xsl:sequence select="$left"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:function>

  <xsl:function name="t:parse-product" as="map(*)?">
    <xsl:param name="tokens" as="xs:string*"/>
    <xsl:variable name="first" select="t:parse-value($tokens)" as="map(*)?"/>
    <xsl:sequence select="$first ! t:continue-product(.)"/>
  </xsl:function>

  <xsl:function name="t:continue-product" as="map(*)?">
    <xsl:param name="left" as="map(*)"/>
    <xsl:variable name="operator" select="$left ?rest[1]" as="xs:string?"/>
    <xsl:choose>
      <xsl:when test="$operator = ('*', '/', 'div')">
        <xsl:variable name="right" select="t:parse-value(tail($left ?rest))" as="map(*)?"/>
        <xsl:variable name="left-number" select="t:number($left ?value)" as="xs:decimal?"/>
        <xsl:variable name="right-number" select="$right ! t:number(.?value)" as="xs:decimal?"/>
        <xsl:variable name="value" as="map(*)?">
          <xsl:choose>
            <xsl:when test="$operator eq '*' and exists($right-number)">
              <xsl:sequence select="t:scale($left ?value, $right-number)"/>
            </xsl:when>
            <xsl:when test="$operator eq '*' and exists($left-number) and exists($right)">
              <xsl:sequence select="t:scale($right ?value, $left-number)"/>
            </xsl:when>
            <xsl:when test="$operator ne '*' and exists($right-number[. ne 0])">
              <xsl:sequence select="t:scale($left ?value, 1 div $right-number)"/>
            </xsl:when>
          </xsl:choose>
        </xsl:variable>
        <xsl:sequence select="$value ! t:continue-product(map{ 'value': ., 'rest': $right ?rest })"/>
      </xsl:when>
      <xsl:otherwise>
        <xsl:sequence select="$left"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:function>

  <xsl:function name="t:parse-value" as="map(*)?">
    <xsl:param name="tokens" as="xs:string*"/>
    <xsl:variable name="token" select="head($tokens)" as="xs:string?"/>
    <xsl:variable name="rest" select="tail($tokens)" as="xs:string*"/>
    <xsl:choose>
      <xsl:when test="$token = ('-', '+')">
        <xsl:sequence select="t:parse-value($rest)
                              ! map{ 'value': t:scale(.?value, if ($token eq '-') then -1 else 1), 'rest': .?rest }"/>
      </xsl:when>
      <xsl:when test="$token eq '('">
        <xsl:sequence select="t:parse-sum($rest)[.?rest[1] = ')'] ! map{ 'value': .?value, 'rest': tail(.?rest) }"/>
      </xsl:when>
      <!-- The containing block already has the indentation of the parent. -->
      <xsl:when test="starts-with($token, 'from-parent(')">
        <xsl:sequence select="map{ 'value': $t:zero, 'rest': $rest }"/>
      </xsl:when>
      <xsl:when test="matches($token, '^[\d.]+')">
        <xsl:variable name="number" select="xs:decimal(replace($token, '[^\d.]', ''))" as="xs:decimal"/>
        <xsl:variable name="unit" select="replace($token, '[\d.]', '')" as="xs:string"/>
        <xsl:choose>
          <xsl:when test="map:contains($t:converted-units, $unit)">
            <xsl:sequence select="map{ 'value': map{ 'pt': $number * $t:converted-units($unit) }, 'rest': $rest }"/>
          </xsl:when>
          <xsl:when test="$unit = $t:units">
            <xsl:sequence select="map{ 'value': map{ $unit: $number }, 'rest': $rest }"/>
          </xsl:when>
        </xsl:choose>
      </xsl:when>
    </xsl:choose>
  </xsl:function>

  <!-- Get the value of a length that has no unit. -->
  <xsl:function name="t:number" as="xs:decimal?">
    <xsl:param name="length" as="map(*)"/>
    <xsl:sequence select="if (deep-equal(map:keys($length), '')) then $length('') else ()"/>
  </xsl:function>

  <xsl:function name="t:add" as="map(*)">
    <xsl:param name="a" as="map(*)"/>
    <xsl:param name="b" as="map(*)"/>
    <xsl:map>
      <xsl:for-each select="distinct-values((map:keys($a), map:keys($b)))">
        <xsl:map-entry key="." select="sum(($a(.), $b(.)))"/>
      </xsl:for-each>
    </xsl:map>
  </xsl:function>

  <xsl:function name="t:scale" as="map(*)">
    <xsl:param name="length" as="map(*)"/>
    <xsl:param name="factor" as="xs:decimal"/>
    <xsl:map>
      <xsl:for-each select="map:keys($length)">
        <xsl:map-entry key="." select="$length(.) * $factor"/>
      </xsl:for-each>
    </xsl:map>
  </xsl:function>

  <xsl:function name="t:subtract" as="map(*)">
    <xsl:param name="a" as="map(*)"/>
    <xsl:param name="b" as="map(*)"/>
    <xsl:sequence select="t:add($a, t:scale($b, -1))"/>
  </xsl:function>

  <xsl:function name="t:is-zero" as="xs:boolean">
    <xsl:param name="length" as="map(*)"/>
    <xsl:sequence select="every $unit in map:keys($length) satisfies $length($unit) eq 0"/>
  </xsl:function>

  <xsl:function name="t:format-length" as="xs:string">
    <xsl:param name="length" as="map(*)"/>
    <xsl:variable name="terms" as="xs:string*">
      <xsl:for-each select="$t:units[. ne ''][map:contains($length, .)][$length(.) ne 0]">
        <xsl:variable name="number" select="round($length(.), 3)" as="xs:decimal"/>
        <xsl:sequence select="if (position() eq 1) then () else if ($number lt 0) then '-' else '+',
                              (if (position() eq 1) then $number else abs($number)) || ."/>
      </xsl:for-each>
    </xsl:variable>
    <xsl:sequence select="if (exists($terms)) then string-join($terms, ' ') else '0pt'"/>
  </xsl:function>

  <!-- Parses a length, with a warning if it isn't one. -->
  <xsl:function name="t:length-value" as="map(*)?">
    <xsl:param name="value" as="item()?"/>
    <xsl:if test="exists($value) and not($value = ('auto', 'inherit'))">
      <xsl:variable name="length" select="t:parse-length($value)" as="map(*)?"/>
      <xsl:choose>
        <xsl:when test="exists($length) and (empty($length('')) or $length('') eq 0)">
          <xsl:sequence select="$length"/>
        </xsl:when>
        <xsl:otherwise>
          <xsl:message>Length '{$value}' is not supported</xsl:message>
        </xsl:otherwise>
      </xsl:choose>
    </xsl:if>
  </xsl:function>

  <xsl:function name="t:percent-to-em" as="map(*)">
    <xsl:param name="length" as="map(*)"/>
    <xsl:sequence select="if (map:contains($length, '%'))
                          then t:add(map:remove($length, '%'), map{ 'em': $length('%') div 100 })
                          else $length"/>
  </xsl:function>

  <!-- Space between lines, which is the line height without the height of capital letters. -->
  <xsl:function name="t:leading" as="map(*)?">
    <xsl:param name="style" as="element(style)"/>
    <xsl:variable name="length" as="map(*)?"
                  select="$style/@line-height ! (if (. = 'normal') then map{ 'em': 1.2 } else t:parse-length(.))"/>
    <xsl:variable name="line-height" as="map(*)?"
                  select="$length ! (if (exists(t:number(.))) then map{ 'em': t:number(.) } else t:percent-to-em(.))"/>
    <xsl:sequence select="$line-height ! t:subtract(., map{ 'em': 0.66 })"/>
  </xsl:function>

  <xsl:function name="t:padding" as="map(*)?">
    <xsl:param name="style" as="element(style)"/>
    <xsl:param name="side" as="xs:string"/>
    <xsl:sequence select="t:length-value(($style/@*[name() = 'padding-' || $side], $style/@padding)[1])"/>
  </xsl:function>

  <!-- Values -->

  <xsl:template match="." mode="length" as="element()?">
    <xsl:apply-templates select="t:length-value(.)" mode="#current"/>
  </xsl:template>

  <!-- Parsed length. A sum of a length and a percentage has the Typst type relative. -->
  <xsl:template match=".[. instance of map(*)]" mode="length" as="element()">
    <xsl:variable name="units" select="map:keys(.)[current()(.) ne 0]" as="xs:string*"/>
    <xsl:choose>
      <xsl:when test="not($units = '%')">
        <type:length>{t:format-length(.)}</type:length>
      </xsl:when>
      <xsl:when test="count($units) eq 1">
        <type:ratio>{t:format-length(.)}</type:ratio>
      </xsl:when>
      <xsl:otherwise>
        <type:relative>{t:format-length(.)}</type:relative>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <!-- Space before or after a block. XSL-FO measures it from the line, and Typst from the letters. -->
  <xsl:template match="." mode="space" as="element(op:add)?">
    <xsl:for-each select="t:length-value(.)">
      <op:add>
        <xsl:if test="not(t:is-zero(.))">
          <xsl:apply-templates select="." mode="length"/>
        </xsl:if>
        <code:variable name="leading"/>
      </op:add>
    </xsl:for-each>
  </xsl:template>

  <xsl:template match="." mode="color" as="element()?">
    <xsl:variable name="color" select="lower-case(normalize-space(.))" as="xs:string"/>
    <xsl:choose>
      <xsl:when test="$color = ('', 'inherit', 'currentcolor', 'transparent')"/>
      <xsl:when test="$color = ('black', '#000', '#000000')">
        <code:variable name="black"/>
      </xsl:when>
      <xsl:when test="$color = ('white', '#fff', '#ffffff')">
        <code:variable name="white"/>
      </xsl:when>
      <xsl:when test="map:contains($t:color-names, $color) or
                      matches($color, '^#([0-9a-f]{3,4}|[0-9a-f]{6}|[0-9a-f]{8})$')">
        <visualize:rgb>
          <code:argument>
            <type:str>{($t:color-names($color), $color)[1]}</type:str>
          </code:argument>
        </visualize:rgb>
      </xsl:when>
      <xsl:when test="matches($color, '^(rgb|cmyk)\([\d.,%\s]+\)$')">
        <xsl:element name="visualize:{substring-before($color, '(')}">
          <xsl:for-each select="tokenize(substring-before(substring-after($color, '('), ')'), '[,\s]+')[.]">
            <code:argument>
              <xsl:element name="type:{if (ends-with(., '%')) then 'ratio'
                                       else if (contains(., '.')) then 'float'
                                       else 'int'}">
                <xsl:sequence select="."/>
              </xsl:element>
            </code:argument>
          </xsl:for-each>
        </xsl:element>
      </xsl:when>
      <xsl:otherwise>
        <xsl:message>Color '{.}' is not supported</xsl:message>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <!-- Fonts for generic names. The Typst compiler includes Libertinus Serif and DejaVu Sans Mono. -->
  <xsl:variable name="t:generic-fonts" as="map(*)" select="map{
    'serif': 'Libertinus Serif',
    'sans-serif': ('Helvetica', 'Arial', 'Liberation Sans'),
    'sans': ('Helvetica', 'Arial', 'Liberation Sans'),
    'monospace': 'DejaVu Sans Mono',
    'monospaced': 'DejaVu Sans Mono'
    }"/>

  <xsl:function name="t:is-generic-monospace" as="xs:boolean">
    <xsl:param name="value" as="item()?"/>
    <xsl:sequence select="lower-case(normalize-space($value)) = ('monospace', 'monospaced')"/>
  </xsl:function>

  <!-- String, or an array if there are many fonts. -->
  <xsl:template match="." mode="font" as="element()?">
    <xsl:variable name="names" as="xs:string*"
                  select="tokenize(., ',') ! replace(normalize-space(.), '^[''&quot;]|[''&quot;]$', '')"/>
    <xsl:variable name="fonts" as="element(type:str)*">
      <xsl:for-each select="distinct-values($names[. and . ne 'inherit']
                                            ! (if (map:contains($t:generic-fonts, lower-case(.)))
                                               then $t:generic-fonts(lower-case(.))
                                               else .))">
        <type:str>{.}</type:str>
      </xsl:for-each>
    </xsl:variable>
    <xsl:choose>
      <xsl:when test="count($fonts) gt 1">
        <type:array>
          <xsl:sequence select="$fonts"/>
        </type:array>
      </xsl:when>
      <xsl:otherwise>
        <xsl:sequence select="$fonts"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <xsl:variable name="t:alignments" as="map(*)" select="map{
    'start': 'start', 'left': 'left', 'inside': 'start', 'center': 'center', 'end': 'end', 'right': 'right',
    'outside': 'end'
    }"/>

  <xsl:template match="." mode="alignment" as="element(code:variable)?">
    <xsl:for-each select="$t:alignments(string())">
      <code:variable name="{.}"/>
    </xsl:for-each>
  </xsl:template>

  <!-- Arguments of the text function -->

  <xsl:mode name="text" on-no-match="deep-skip"/>

  <xsl:template match="style" mode="text" as="element(code:argument)*">
    <xsl:apply-templates select="@font-family, @font-size, @font-weight, @font-style, @color, @letter-spacing, @hyphenate"
                         mode="#current"/>
  </xsl:template>

  <xsl:template match="@font-family" mode="text">
    <xsl:where-populated>
      <code:argument name="font">
        <xsl:apply-templates select="." mode="font"/>
      </code:argument>
    </xsl:where-populated>
  </xsl:template>

  <xsl:variable name="t:named-sizes" as="map(*)" select="map{
    'xx-small': '0.6em', 'x-small': '0.75em', 'small': '0.89em', 'medium': '1em', 'large': '1.2em', 'x-large': '1.5em',
    'xx-large': '2em', 'smaller': '0.83em', 'larger': '1.2em'
    }"/>

  <!--
    - $parent-size: Size of the text around the element, if relative sizes must be converted to it, because Typst has
      another default size for the element.
  -->
  <xsl:template match="@font-size" mode="text">
    <xsl:param name="parent-size" as="map(*)?" tunnel="yes"/>
    <xsl:for-each select="t:length-value(($t:named-sizes(string()), .)[1]) ! t:percent-to-em(.)">
      <xsl:variable name="size" as="map(*)"
                    select="if (exists(?em) and exists($parent-size))
                            then t:add(map:remove(., 'em'), t:scale($parent-size, ?em))
                            else ."/>
      <code:argument name="size">
        <xsl:apply-templates select="$size" mode="length"/>
      </code:argument>
    </xsl:for-each>
  </xsl:template>

  <xsl:template match="@font-weight[. = ('bold', 'bolder')]" mode="text">
    <code:argument name="weight">
      <type:str>bold</type:str>
    </code:argument>
  </xsl:template>

  <xsl:template match="@font-weight[. = ('normal', 'lighter')]" mode="text">
    <code:argument name="weight">
      <type:str>regular</type:str>
    </code:argument>
  </xsl:template>

  <xsl:template match="@font-weight[. castable as xs:integer]" mode="text">
    <code:argument name="weight">
      <type:int>{.}</type:int>
    </code:argument>
  </xsl:template>

  <xsl:template match="@font-style[. = ('italic', 'oblique')]" mode="text">
    <code:argument name="style">
      <type:str>{.}</type:str>
    </code:argument>
  </xsl:template>

  <xsl:template match="@font-style[. = ('normal', 'backslant')]" mode="text">
    <code:argument name="style">
      <type:str>normal</type:str>
    </code:argument>
  </xsl:template>

  <xsl:template match="@color" mode="text">
    <xsl:where-populated>
      <code:argument name="fill">
        <xsl:apply-templates select="." mode="color"/>
      </code:argument>
    </xsl:where-populated>
  </xsl:template>

  <xsl:template match="@letter-spacing[. ne 'normal']" mode="text">
    <xsl:where-populated>
      <code:argument name="tracking">
        <xsl:apply-templates select="." mode="length"/>
      </code:argument>
    </xsl:where-populated>
  </xsl:template>

  <xsl:template match="@hyphenate" mode="text">
    <code:argument name="hyphenate">
      <type:bool>{. = 'true'}</type:bool>
    </code:argument>
  </xsl:template>

  <!-- Names of functions that draw or change text, such as underline. -->
  <xsl:function name="t:text-functions" as="xs:string*">
    <xsl:param name="style" as="element(style)"/>
    <xsl:sequence select="
      map{ 'underline': 'underline', 'line-through': 'strike', 'overline': 'overline' }(string($style/@text-decoration)),
      map{ 'uppercase': 'upper', 'lowercase': 'lower' }(string($style/@text-transform)),
      'smallcaps'[$style/@font-variant = 'small-caps']
      "/>
  </xsl:function>

  <!-- Arguments of the block function -->

  <xsl:variable name="t:sides" as="map(*)"
                select="map{ 'before': 'top', 'after': 'bottom', 'start': 'left', 'end': 'right' }"/>

  <xsl:template match="style" mode="block" as="element(code:argument)*">
    <xsl:apply-templates select="." mode="spacing"/>
    <xsl:apply-templates select="." mode="box"/>
    <xsl:if test="@keep-together = 'always'">
      <code:argument name="breakable">
        <type:bool>false</type:bool>
      </code:argument>
    </xsl:if>
    <xsl:if test="@keep-with-next = 'always'">
      <code:argument name="sticky">
        <type:bool>true</type:bool>
      </code:argument>
    </xsl:if>
  </xsl:template>

  <xsl:template match="style" mode="spacing" as="element(code:argument)*">
    <xsl:where-populated>
      <code:argument name="above">
        <xsl:apply-templates select="@space-before" mode="space"/>
      </code:argument>
      <code:argument name="below">
        <xsl:apply-templates select="@space-after" mode="space"/>
      </code:argument>
    </xsl:where-populated>
  </xsl:template>

  <!-- Background and borders. -->
  <xsl:template match="style" mode="box" as="element(code:argument)*">
    <xsl:where-populated>
      <code:argument name="fill">
        <xsl:choose>
          <xsl:when test="@background-color = 'transparent'">
            <type:none/>
          </xsl:when>
          <xsl:otherwise>
            <xsl:apply-templates select="@background-color" mode="color"/>
          </xsl:otherwise>
        </xsl:choose>
      </code:argument>
      <code:argument name="stroke">
        <xsl:apply-templates select="." mode="stroke"/>
      </code:argument>
      <code:argument name="inset">
        <xsl:apply-templates select="." mode="inset"/>
      </code:argument>
    </xsl:where-populated>
  </xsl:template>

  <!-- Stroke of the borders. The result is none if the style removes them, and empty if it doesn't set them. -->
  <xsl:template match="style" mode="stroke" as="element()?">
    <xsl:variable name="style" select="." as="element(style)"/>
    <xsl:variable name="strokes" as="element(type:pair)*">
      <xsl:for-each select="'before', 'after', 'start', 'end'">
        <xsl:variable name="border" select="'border-' || ." as="xs:string"/>
        <xsl:variable name="line" select="$style/@*[name() = $border || '-style'][not(. = ('', 'none', 'hidden'))]"
                      as="attribute()?"/>
        <xsl:variable name="width" as="element()">
          <xsl:apply-templates select="$style/@*[name() = $border || '-width'][$line]" mode="length"/>
          <xsl:on-empty>
            <type:length>1pt</type:length>
          </xsl:on-empty>
        </xsl:variable>
        <xsl:variable name="paint" as="element()">
          <xsl:apply-templates select="$style/@*[name() = $border || '-color'][$line]" mode="color"/>
          <xsl:on-empty>
            <code:variable name="black"/>
          </xsl:on-empty>
        </xsl:variable>
        <xsl:if test="$line">
          <type:pair key="{$t:sides(.)}">
            <xsl:choose>
              <xsl:when test="$line = ('dotted', 'dashed')">
                <type:dictionary>
                  <type:pair key="paint">
                    <xsl:sequence select="$paint"/>
                  </type:pair>
                  <type:pair key="thickness">
                    <xsl:sequence select="$width"/>
                  </type:pair>
                  <type:pair key="dash">
                    <type:str>{$line}</type:str>
                  </type:pair>
                </type:dictionary>
              </xsl:when>
              <xsl:otherwise>
                <op:add>
                  <xsl:sequence select="$width, $paint"/>
                </op:add>
              </xsl:otherwise>
            </xsl:choose>
          </type:pair>
        </xsl:if>
      </xsl:for-each>
    </xsl:variable>
    <xsl:call-template name="t:merge-sides">
      <xsl:with-param name="sides" select="$strokes"/>
    </xsl:call-template>
    <xsl:if test="empty($strokes) and exists(@*[matches(name(), '^border-(before|after|start|end)-style$')])">
      <type:none/>
    </xsl:if>
  </xsl:template>

  <xsl:template match="style" mode="inset" as="element()?">
    <xsl:variable name="style" select="." as="element(style)"/>
    <xsl:call-template name="t:merge-sides">
      <xsl:with-param name="sides" as="element(type:pair)*">
        <xsl:for-each select="'before', 'after', 'start', 'end'">
          <xsl:variable name="side" select="$t:sides(.)" as="xs:string"/>
          <xsl:for-each select="t:padding($style, .)">
            <type:pair key="{$side}">
              <xsl:apply-templates select="." mode="length"/>
            </type:pair>
          </xsl:for-each>
        </xsl:for-each>
      </xsl:with-param>
    </xsl:call-template>
  </xsl:template>

  <!-- Merge values of the four sides: a value if all sides have the same, or else a dictionary. -->
  <xsl:template name="t:merge-sides" as="element()?">
    <xsl:param name="sides" as="element(type:pair)*"/>
    <xsl:choose>
      <xsl:when test="count($sides) eq 4 and (every $side in $sides satisfies deep-equal($side/*, $sides[1]/*))">
        <xsl:sequence select="$sides[1]/*"/>
      </xsl:when>
      <xsl:otherwise>
        <xsl:where-populated>
          <type:dictionary>
            <xsl:sequence select="$sides"/>
          </type:dictionary>
        </xsl:where-populated>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>

</xsl:stylesheet>
