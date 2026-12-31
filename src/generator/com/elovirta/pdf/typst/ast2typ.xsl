<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:typ="com.elovirta.typst"
                exclude-result-prefixes="xs typ"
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

  <xsl:function name="typ:serialize" as="xs:string">
    <xsl:param name="node" as="element()"/>
    <xsl:apply-templates select="$node" mode="typst"/>
  </xsl:function>

  <xsl:function name="typ:indent" as="xs:string">
    <xsl:param name="code" as="xs:string"/>
    <xsl:sequence select="string-join(tokenize($code, '\n') ! (if (.) then '  ' || . else .), '&#xA;')"/>
  </xsl:function>

  <!-- Arguments or items in parentheses. -->
  <xsl:function name="typ:parenthesize" as="xs:string">
    <xsl:param name="items" as="element()*"/>
    <xsl:param name="break" as="xs:boolean"/>
    <xsl:sequence select="if ($break)
                          then string-join(('(', $items ! typ:indent(typ:serialize(.) || ','), ')'), '&#xA;')
                          else '(' || string-join($items ! typ:serialize(.), ', ') || ')'"/>
  </xsl:function>

  <xsl:function name="typ:statements" as="xs:string">
    <xsl:param name="statements" as="element()*"/>
    <xsl:sequence select="string-join($statements ! typ:serialize(.),
                                      if ($statements/self::typ:group) then '&#xA;&#xA;' else '&#xA;')"/>
  </xsl:function>

  <xsl:function name="typ:block" as="xs:string">
    <xsl:param name="statements" as="element()*"/>
    <xsl:param name="inline" as="xs:boolean"/>
    <xsl:sequence select="if ($inline)
                          then '{ ' || string-join($statements ! typ:serialize(.), '; ') || ' }'
                          else '{&#xA;' || typ:indent(typ:statements($statements)) || '&#xA;}'"/>
  </xsl:function>

  <!-- Statements -->

  <xsl:template match="typ:document | typ:group" mode="typst" as="xs:string">
    <xsl:sequence select="typ:statements(*)"/>
  </xsl:template>

  <xsl:template match="typ:import" mode="typst" as="xs:string">
    <xsl:sequence select="'#import &quot;' || @src || '&quot;: *'"/>
  </xsl:template>

  <xsl:template match="typ:comment" mode="typst" as="xs:string">
    <xsl:sequence select="'// ' || ."/>
  </xsl:template>

  <xsl:template match="typ:verbatim" mode="typst" as="xs:string">
    <xsl:sequence select="replace(., '^\n|\n\s*$', '')"/>
  </xsl:template>

  <xsl:template match="typ:let" mode="typst" as="xs:string">
    <xsl:sequence select="'let ' || @name || string-join(typ:params ! typ:serialize(.)) || ' = '
                          || typ:serialize(* except typ:params)"/>
  </xsl:template>

  <!-- Definitions at the top level are in markup, not in code. -->
  <xsl:template match="typ:document/typ:group/typ:let" mode="typst" as="xs:string" priority="1">
    <xsl:variable name="definition" as="xs:string">
      <xsl:next-match/>
    </xsl:variable>
    <xsl:sequence select="'#' || $definition"/>
  </xsl:template>

  <xsl:template match="typ:params" mode="typst" as="xs:string">
    <xsl:sequence select="typ:parenthesize(*, false())"/>
  </xsl:template>

  <xsl:template match="typ:param" mode="typst" as="xs:string">
    <xsl:sequence select="'..'[current()/@spread] || @name || string-join(* ! (': ' || typ:serialize(.)))"/>
  </xsl:template>

  <xsl:template match="typ:set" mode="typst" as="xs:string">
    <xsl:sequence select="'set ' || typ:serialize(*)"/>
  </xsl:template>

  <xsl:template match="typ:show" mode="typst" as="xs:string">
    <xsl:sequence select="'show ' || typ:serialize(typ:selector) || ': ' || typ:serialize(* except typ:selector)"/>
  </xsl:template>

  <xsl:template match="typ:selector" mode="typst" as="xs:string">
    <xsl:sequence select="typ:serialize(*)"/>
  </xsl:template>

  <xsl:template match="typ:selector/*[not(@method)]" mode="typst" as="xs:string" priority="1">
    <xsl:sequence select="typ:function-name(.)"/>
  </xsl:template>

  <xsl:template match="typ:if" mode="typst" as="xs:string">
    <xsl:variable name="inline" select="exists(@inline)" as="xs:boolean"/>
    <xsl:sequence select="'if ' || @test || ' ' || typ:block(typ:then/*, $inline)
                          || string-join(typ:else ! (' else ' || typ:block(*, $inline)))"/>
  </xsl:template>

  <xsl:template match="typ:code-block" mode="typst" as="xs:string">
    <xsl:sequence select="typ:block(*, exists(@inline))"/>
  </xsl:template>

  <!-- Expressions -->

  <xsl:template match="typ:string" mode="typst" as="xs:string">
    <xsl:sequence select="'&quot;' || (. => replace('\\', '\\\\') => replace('&quot;', '\\&quot;') => replace('\n', '\\n'))
                          || '&quot;'"/>
  </xsl:template>

  <xsl:template match="typ:length | typ:literal" mode="typst" as="xs:string">
    <xsl:sequence select="string(.)"/>
  </xsl:template>

  <xsl:template match="typ:variable" mode="typst" as="xs:string">
    <xsl:sequence select="string(@name)"/>
  </xsl:template>

  <xsl:template match="typ:color" mode="typst" as="xs:string">
    <xsl:sequence select="if (starts-with(., '#')) then 'rgb(&quot;' || . || '&quot;)' else string(.)"/>
  </xsl:template>

  <xsl:template match="typ:content" mode="typst" as="xs:string">
    <xsl:sequence select="'[' || . || ']'"/>
  </xsl:template>

  <!-- An array with one item needs a comma, because parentheses alone only group. -->
  <xsl:template match="typ:array" mode="typst" as="xs:string">
    <xsl:sequence select="if (count(*) eq 1 and not(@break))
                          then '(' || typ:serialize(*) || ',)'
                          else typ:parenthesize(*, exists(@break))"/>
  </xsl:template>

  <xsl:template match="typ:dictionary" mode="typst" as="xs:string">
    <xsl:sequence select="if (empty(*)) then '(:)' else typ:parenthesize(*, exists(@break))"/>
  </xsl:template>

  <xsl:template match="typ:arg" mode="typst" as="xs:string">
    <xsl:sequence select="@name || ': ' || typ:serialize(*)"/>
  </xsl:template>

  <xsl:template match="typ:add" mode="typst" as="xs:string">
    <xsl:sequence select="string-join(* ! typ:serialize(.), ' + ')"/>
  </xsl:template>

  <xsl:template match="typ:function" mode="typst" as="xs:string">
    <xsl:variable name="params" as="xs:string"
                  select="if (typ:params[count(*) eq 1]/typ:param[not(@spread | *)])
                          then typ:params/typ:param/@name
                          else typ:serialize(typ:params)"/>
    <xsl:sequence select="$params || ' => ' || typ:serialize(* except typ:params)"/>
  </xsl:template>

  <xsl:template match="typ:context" mode="typst" as="xs:string">
    <xsl:sequence select="'context ' || typ:serialize(*)"/>
  </xsl:template>

  <xsl:template match="typ:method" mode="typst" as="xs:string">
    <xsl:sequence select="typ:serialize(*[1]) || '.' || @name || typ:parenthesize(tail(*), false())"/>
  </xsl:template>

  <xsl:template match="typ:label | typ:selector/typ:label" mode="typst" as="xs:string" priority="2">
    <xsl:sequence select="'&lt;' || @name || '&gt;'"/>
  </xsl:template>

  <!-- Elements that have a shorter name than their function, as in the document model of com.elovirta.typst. -->
  <xsl:function name="typ:function-name" as="xs:string">
    <xsl:param name="call" as="element()"/>
    <xsl:variable name="name" select="local-name($call)" as="xs:string"/>
    <xsl:sequence select="(map{
                            'caption': 'figure.caption',
                            'cell': 'table.cell'
                          }($name), $name)[1]"/>
  </xsl:function>

  <xsl:template match="typ:*" mode="typst" as="xs:string" priority="-1">
    <xsl:sequence select="typ:function-name(.) || string-join(@method ! ('.' || .)) || typ:parenthesize(*, exists(@break))"/>
  </xsl:template>

</xsl:stylesheet>
