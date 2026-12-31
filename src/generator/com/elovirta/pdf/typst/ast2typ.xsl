<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:t="http://com.elovirta.pdf/typst"
                exclude-result-prefixes="xs t"
                expand-text="yes">

  <!--
    Converts an XML syntax tree of Typst code to Typst code.

    Structure:

    - document, group: Groups of statements, with an empty line between groups.
    - import, comment, let, set, show, if, code-block, verbatim: Statements. The content of verbatim is Typst code.
    - params, param: Parameters of a let or a function. With @spread, a parameter collects the other arguments.
    - selector: Selector of a show rule.

    Expressions:

    - string, length, color, literal, content, variable: Values. A variable can have fields, such as "it.dest".
    - array, dictionary: Collections. The entries of a dictionary are arg elements.
    - add: Values joined with the + operator.
    - function, context: Function without a name, and context expression.
    - method: Call of the method @name of the first child.
    - arg: Named argument.
    - label: Label, such as <dita:note>.
    - Any other element is a call of the function that has the same name, such as text or block. With @method, it is a
      call of a method of the function, such as "with". In a selector, an element without @method is not a call.

    With @break, each argument or item is on its own line. With @inline, a code block is on one line.
  -->

  <xsl:mode name="typst" on-no-match="fail"/>

  <xsl:function name="t:serialize" as="xs:string">
    <xsl:param name="node" as="element()"/>
    <xsl:apply-templates select="$node" mode="typst"/>
  </xsl:function>

  <xsl:function name="t:indent" as="xs:string">
    <xsl:param name="code" as="xs:string"/>
    <xsl:sequence select="string-join(tokenize($code, '\n') ! (if (.) then '  ' || . else .), '&#xA;')"/>
  </xsl:function>

  <!-- Arguments or items in parentheses. -->
  <xsl:function name="t:parenthesize" as="xs:string">
    <xsl:param name="items" as="element()*"/>
    <xsl:param name="break" as="xs:boolean"/>
    <xsl:sequence select="if ($break)
                          then string-join(('(', $items ! t:indent(t:serialize(.) || ','), ')'), '&#xA;')
                          else '(' || string-join($items ! t:serialize(.), ', ') || ')'"/>
  </xsl:function>

  <xsl:function name="t:statements" as="xs:string">
    <xsl:param name="statements" as="element()*"/>
    <xsl:sequence select="string-join($statements ! t:serialize(.),
                                      if ($statements/self::t:group) then '&#xA;&#xA;' else '&#xA;')"/>
  </xsl:function>

  <xsl:function name="t:block" as="xs:string">
    <xsl:param name="statements" as="element()*"/>
    <xsl:param name="inline" as="xs:boolean"/>
    <xsl:sequence select="if ($inline)
                          then '{ ' || string-join($statements ! t:serialize(.), '; ') || ' }'
                          else '{&#xA;' || t:indent(t:statements($statements)) || '&#xA;}'"/>
  </xsl:function>

  <!-- Statements -->

  <xsl:template match="t:document | t:group" mode="typst" as="xs:string">
    <xsl:sequence select="t:statements(*)"/>
  </xsl:template>

  <xsl:template match="t:import" mode="typst" as="xs:string">
    <xsl:sequence select="'#import &quot;' || @src || '&quot;: *'"/>
  </xsl:template>

  <xsl:template match="t:comment" mode="typst" as="xs:string">
    <xsl:sequence select="'// ' || ."/>
  </xsl:template>

  <xsl:template match="t:verbatim" mode="typst" as="xs:string">
    <xsl:sequence select="replace(., '^\n|\n\s*$', '')"/>
  </xsl:template>

  <xsl:template match="t:let" mode="typst" as="xs:string">
    <xsl:sequence select="'let ' || @name || string-join(t:params ! t:serialize(.)) || ' = '
                          || t:serialize(* except t:params)"/>
  </xsl:template>

  <!-- Definitions at the top level are in markup, not in code. -->
  <xsl:template match="t:document/t:group/t:let" mode="typst" as="xs:string" priority="1">
    <xsl:variable name="definition" as="xs:string">
      <xsl:next-match/>
    </xsl:variable>
    <xsl:sequence select="'#' || $definition"/>
  </xsl:template>

  <xsl:template match="t:params" mode="typst" as="xs:string">
    <xsl:sequence select="t:parenthesize(*, false())"/>
  </xsl:template>

  <xsl:template match="t:param" mode="typst" as="xs:string">
    <xsl:sequence select="'..'[current()/@spread] || @name || string-join(* ! (': ' || t:serialize(.)))"/>
  </xsl:template>

  <xsl:template match="t:set" mode="typst" as="xs:string">
    <xsl:sequence select="'set ' || t:serialize(*)"/>
  </xsl:template>

  <xsl:template match="t:show" mode="typst" as="xs:string">
    <xsl:sequence select="'show ' || t:serialize(t:selector) || ': ' || t:serialize(* except t:selector)"/>
  </xsl:template>

  <xsl:template match="t:selector" mode="typst" as="xs:string">
    <xsl:sequence select="t:serialize(*)"/>
  </xsl:template>

  <xsl:template match="t:selector/*[not(@method)]" mode="typst" as="xs:string" priority="1">
    <xsl:sequence select="t:function-name(.)"/>
  </xsl:template>

  <xsl:template match="t:if" mode="typst" as="xs:string">
    <xsl:variable name="inline" select="exists(@inline)" as="xs:boolean"/>
    <xsl:sequence select="'if ' || @test || ' ' || t:block(t:then/*, $inline)
                          || string-join(t:else ! (' else ' || t:block(*, $inline)))"/>
  </xsl:template>

  <xsl:template match="t:code-block" mode="typst" as="xs:string">
    <xsl:sequence select="t:block(*, exists(@inline))"/>
  </xsl:template>

  <!-- Expressions -->

  <xsl:template match="t:string" mode="typst" as="xs:string">
    <xsl:sequence select="'&quot;' || (. => replace('\\', '\\\\') => replace('&quot;', '\\&quot;') => replace('\n', '\\n'))
                          || '&quot;'"/>
  </xsl:template>

  <xsl:template match="t:length | t:literal" mode="typst" as="xs:string">
    <xsl:sequence select="string(.)"/>
  </xsl:template>

  <xsl:template match="t:variable" mode="typst" as="xs:string">
    <xsl:sequence select="string(@name)"/>
  </xsl:template>

  <xsl:template match="t:color" mode="typst" as="xs:string">
    <xsl:sequence select="if (starts-with(., '#')) then 'rgb(&quot;' || . || '&quot;)' else string(.)"/>
  </xsl:template>

  <xsl:template match="t:content" mode="typst" as="xs:string">
    <xsl:sequence select="'[' || . || ']'"/>
  </xsl:template>

  <!-- An array with one item needs a comma, because parentheses alone only group. -->
  <xsl:template match="t:array" mode="typst" as="xs:string">
    <xsl:sequence select="if (count(*) eq 1 and not(@break))
                          then '(' || t:serialize(*) || ',)'
                          else t:parenthesize(*, exists(@break))"/>
  </xsl:template>

  <xsl:template match="t:dictionary" mode="typst" as="xs:string">
    <xsl:sequence select="if (empty(*)) then '(:)' else t:parenthesize(*, exists(@break))"/>
  </xsl:template>

  <xsl:template match="t:arg" mode="typst" as="xs:string">
    <xsl:sequence select="@name || ': ' || t:serialize(*)"/>
  </xsl:template>

  <xsl:template match="t:add" mode="typst" as="xs:string">
    <xsl:sequence select="string-join(* ! t:serialize(.), ' + ')"/>
  </xsl:template>

  <xsl:template match="t:function" mode="typst" as="xs:string">
    <xsl:variable name="params" as="xs:string"
                  select="if (t:params[count(*) eq 1]/t:param[not(@spread | *)])
                          then t:params/t:param/@name
                          else t:serialize(t:params)"/>
    <xsl:sequence select="$params || ' => ' || t:serialize(* except t:params)"/>
  </xsl:template>

  <xsl:template match="t:context" mode="typst" as="xs:string">
    <xsl:sequence select="'context ' || t:serialize(*)"/>
  </xsl:template>

  <xsl:template match="t:method" mode="typst" as="xs:string">
    <xsl:sequence select="t:serialize(*[1]) || '.' || @name || t:parenthesize(tail(*), false())"/>
  </xsl:template>

  <xsl:template match="t:label | t:selector/t:label" mode="typst" as="xs:string" priority="2">
    <xsl:sequence select="'&lt;' || @name || '&gt;'"/>
  </xsl:template>

  <!-- Elements that have a shorter name than their function, as in the document model of com.elovirta.typst. -->
  <xsl:function name="t:function-name" as="xs:string">
    <xsl:param name="call" as="element()"/>
    <xsl:variable name="name" select="local-name($call)" as="xs:string"/>
    <xsl:sequence select="(map{
                            'caption': 'figure.caption',
                            'cell': 'table.cell'
                          }($name), $name)[1]"/>
  </xsl:function>

  <xsl:template match="t:*" mode="typst" as="xs:string" priority="-1">
    <xsl:sequence select="t:function-name(.) || string-join(@method ! ('.' || .)) || t:parenthesize(*, exists(@break))"/>
  </xsl:template>

</xsl:stylesheet>
