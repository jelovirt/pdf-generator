<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:t="http://com.elovirta.pdf/typst"
                xmlns:op="http://com.elovirta.pdf/typst/operator"
                xmlns:std="http://com.elovirta.pdf/typst/std"
                xmlns:tpl="http://com.elovirta.pdf/typst/template"
                exclude-result-prefixes="xs t op std tpl"
                expand-text="yes">

  <!--
    Converts an XML syntax tree of Typst code to Typst code.

    Syntax, in the namespace http://com.elovirta.pdf/typst (t). Other elements in this namespace are an error.

    - document, group: Groups of statements, with an empty line between groups.
    - import, comment, let, set, show, if, code-block, verbatim: Statements. The content of verbatim is Typst code.
    - params, param: Parameters of a let or a function. With @spread, a parameter collects the other arguments.
    - selector: Selector of a show rule.
    - string, length, color, literal, content: Values.
    - variable: Reference to a variable or to a function, without a call. The name can have fields, such as "it.dest".
    - array, dictionary: Collections. The children of a dictionary are entry elements.
    - entry: Value of the key @key in a dictionary.
    - function, context: Function without a name, and context expression.
    - method: Call of the method @name of the first child.
    - arg: Named argument of a call.
    - label: Label, such as <dita:note>.

    Operators, in the namespace http://com.elovirta.pdf/typst/operator (op):

    - add: Values joined with the + operator.

    Function calls. The name of the element is the name of the function, and the children are the arguments. With
    @method, it is a call of a method of the function, such as "with".

    - http://com.elovirta.pdf/typst/std (std): Functions of the Typst standard library.
    - http://com.elovirta.pdf/typst/template (tpl): Functions that base.typ or the generated template defines.

    With @break, each argument or item is on its own line. With @inline, a code block is on one line.
  -->

  <xsl:mode name="typst" on-no-match="fail"/>

  <!-- Statements -->

  <xsl:template match="t:document | t:group" mode="typst">
    <xsl:call-template name="t:statements"/>
  </xsl:template>

  <xsl:template match="t:import" mode="typst">
    <xsl:text>#import "{@src}": *</xsl:text>
  </xsl:template>

  <xsl:template match="t:comment" mode="typst">
    <xsl:text>// {.}</xsl:text>
  </xsl:template>

  <xsl:template match="t:verbatim" mode="typst">
    <xsl:param name="indent" select="''" as="xs:string" tunnel="yes"/>
    <xsl:for-each select="tokenize(replace(., '^\n|\n\s*$', ''), '\n')">
      <xsl:if test="position() ne 1">
        <xsl:text>&#xA;{$indent[current()]}</xsl:text>
      </xsl:if>
      <xsl:value-of select="."/>
    </xsl:for-each>
  </xsl:template>

  <xsl:template match="t:let" mode="typst">
    <xsl:text>let {@name}</xsl:text>
    <xsl:apply-templates select="t:params" mode="#current"/>
    <xsl:text> = </xsl:text>
    <xsl:apply-templates select="* except t:params" mode="#current"/>
  </xsl:template>

  <!-- Definitions at the top level are in markup, not in code. -->
  <xsl:template match="t:document/t:group/t:let" mode="typst" priority="1">
    <xsl:text>#</xsl:text>
    <xsl:next-match/>
  </xsl:template>

  <xsl:template match="t:params" mode="typst">
    <xsl:call-template name="t:list"/>
  </xsl:template>

  <xsl:template match="t:param" mode="typst">
    <xsl:if test="@spread">..</xsl:if>
    <xsl:value-of select="@name"/>
    <xsl:if test="*">
      <xsl:text>: </xsl:text>
      <xsl:apply-templates mode="#current"/>
    </xsl:if>
  </xsl:template>

  <xsl:template match="t:set" mode="typst">
    <xsl:text>set </xsl:text>
    <xsl:apply-templates select="*" mode="#current"/>
  </xsl:template>

  <xsl:template match="t:show" mode="typst">
    <xsl:text>show </xsl:text>
    <xsl:apply-templates select="t:selector" mode="#current"/>
    <xsl:text>: </xsl:text>
    <xsl:apply-templates select="* except t:selector" mode="#current"/>
  </xsl:template>

  <xsl:template match="t:selector" mode="typst">
    <xsl:apply-templates select="*" mode="#current"/>
  </xsl:template>

  <xsl:template match="t:if" mode="typst">
    <xsl:text>if {@test} </xsl:text>
    <xsl:apply-templates select="t:then" mode="#current"/>
    <xsl:if test="t:else">
      <xsl:text> else </xsl:text>
      <xsl:apply-templates select="t:else" mode="#current"/>
    </xsl:if>
  </xsl:template>

  <xsl:template match="t:code-block | t:then | t:else" mode="typst">
    <xsl:param name="indent" select="''" as="xs:string" tunnel="yes"/>
    <xsl:variable name="inner-indent" select="$indent || '  '" as="xs:string"/>
    <xsl:text>{{&#xA;{$inner-indent}</xsl:text>
    <xsl:call-template name="t:statements">
      <xsl:with-param name="indent" select="$inner-indent" tunnel="yes"/>
    </xsl:call-template>
    <xsl:text>&#xA;{$indent}}}</xsl:text>
  </xsl:template>

  <xsl:template match="t:code-block[@inline] | t:if[@inline]/t:then | t:if[@inline]/t:else" mode="typst" priority="1">
    <xsl:text>{{ </xsl:text>
    <xsl:for-each select="*">
      <xsl:if test="position() ne 1">; </xsl:if>
      <xsl:apply-templates select="." mode="#current"/>
    </xsl:for-each>
    <xsl:text> }}</xsl:text>
  </xsl:template>

  <!-- Statements on their own lines, with an empty line between groups. -->
  <xsl:template name="t:statements">
    <xsl:param name="indent" select="''" as="xs:string" tunnel="yes"/>
    <xsl:for-each select="*">
      <xsl:if test="position() ne 1">
        <xsl:if test="self::t:group">
          <xsl:text>&#xA;</xsl:text>
        </xsl:if>
        <xsl:text>&#xA;{$indent}</xsl:text>
      </xsl:if>
      <xsl:apply-templates select="." mode="#current"/>
    </xsl:for-each>
  </xsl:template>

  <!-- Expressions -->

  <xsl:template match="t:string" mode="typst">
    <xsl:text>"{. => replace('\\', '\\\\') => replace('"', '\\"') => replace('\n', '\\n')}"</xsl:text>
  </xsl:template>

  <xsl:template match="t:length | t:literal | t:color" mode="typst">
    <xsl:value-of select="."/>
  </xsl:template>

  <xsl:template match="t:color[starts-with(., '#')]" mode="typst">
    <xsl:text>rgb("{.}")</xsl:text>
  </xsl:template>

  <xsl:template match="t:variable" mode="typst">
    <xsl:value-of select="@name"/>
  </xsl:template>

  <xsl:template match="t:label" mode="typst">
    <xsl:text>&lt;{@name}></xsl:text>
  </xsl:template>

  <xsl:template match="t:content" mode="typst">
    <xsl:text>[{.}]</xsl:text>
  </xsl:template>

  <xsl:template match="t:array | t:dictionary" mode="typst">
    <xsl:call-template name="t:list"/>
  </xsl:template>

  <!-- An array with one item needs a comma, because parentheses alone only group. -->
  <xsl:template match="t:array[count(*) eq 1][not(@break)]" mode="typst">
    <xsl:text>(</xsl:text>
    <xsl:apply-templates select="*" mode="#current"/>
    <xsl:text>,)</xsl:text>
  </xsl:template>

  <xsl:template match="t:dictionary[not(*)]" mode="typst">
    <xsl:text>(:)</xsl:text>
  </xsl:template>

  <xsl:template match="t:dictionary/t:entry" mode="typst">
    <xsl:text>{@key}: </xsl:text>
    <xsl:apply-templates select="*" mode="#current"/>
  </xsl:template>

  <xsl:template match="t:arg[not(parent::t:dictionary)]" mode="typst">
    <xsl:text>{@name}: </xsl:text>
    <xsl:apply-templates select="*" mode="#current"/>
  </xsl:template>

  <xsl:template match="t:function" mode="typst">
    <xsl:apply-templates select="t:params" mode="#current"/>
    <xsl:text> => </xsl:text>
    <xsl:apply-templates select="* except t:params" mode="#current"/>
  </xsl:template>

  <xsl:template match="t:function/t:params[count(*) eq 1][t:param[not(@spread or *)]]" mode="typst">
    <xsl:apply-templates select="t:param" mode="#current"/>
  </xsl:template>

  <xsl:template match="t:context" mode="typst">
    <xsl:text>context </xsl:text>
    <xsl:apply-templates select="*" mode="#current"/>
  </xsl:template>

  <xsl:template match="t:method" mode="typst">
    <xsl:apply-templates select="*[1]" mode="#current"/>
    <xsl:text>.{@name}</xsl:text>
    <xsl:call-template name="t:list">
      <xsl:with-param name="items" select="tail(*)"/>
    </xsl:call-template>
  </xsl:template>

  <!-- Operators -->

  <xsl:template match="op:add" mode="typst">
    <xsl:for-each select="*">
      <xsl:if test="position() ne 1"> + </xsl:if>
      <xsl:apply-templates select="." mode="#current"/>
    </xsl:for-each>
  </xsl:template>

  <!-- Calls -->

  <xsl:template match="std:* | tpl:*" mode="typst">
    <xsl:apply-templates select="." mode="function-name"/>
    <xsl:if test="@method">.{@method}</xsl:if>
    <xsl:call-template name="t:list"/>
  </xsl:template>

  <xsl:template match="std:* | tpl:*" mode="function-name">
    <xsl:value-of select="local-name()"/>
  </xsl:template>

  <!-- Elements that have a shorter name than their function, as in the document model of com.elovirta.typst. -->

  <xsl:template match="std:caption" mode="function-name">figure.caption</xsl:template>

  <xsl:template match="std:cell" mode="function-name">table.cell</xsl:template>

  <!-- The title page has a parameter with the same name. -->
  <xsl:template match="std:title" mode="function-name">std.title</xsl:template>

  <!-- Arguments or items in parentheses. -->
  <xsl:template name="t:list">
    <xsl:param name="items" select="*" as="element()*"/>
    <xsl:param name="indent" select="''" as="xs:string" tunnel="yes"/>
    <xsl:variable name="inner-indent" select="$indent || '  '" as="xs:string"/>
    <xsl:text>(</xsl:text>
    <xsl:choose>
      <xsl:when test="@break">
        <xsl:for-each select="$items">
          <xsl:text>&#xA;{$inner-indent}</xsl:text>
          <xsl:apply-templates select="." mode="#current">
            <xsl:with-param name="indent" select="$inner-indent" tunnel="yes"/>
          </xsl:apply-templates>
          <xsl:text>,</xsl:text>
        </xsl:for-each>
        <xsl:text>&#xA;{$indent}</xsl:text>
      </xsl:when>
      <xsl:otherwise>
        <xsl:for-each select="$items">
          <xsl:if test="position() ne 1">, </xsl:if>
          <xsl:apply-templates select="." mode="#current"/>
        </xsl:for-each>
      </xsl:otherwise>
    </xsl:choose>
    <xsl:text>)</xsl:text>
  </xsl:template>

</xsl:stylesheet>
